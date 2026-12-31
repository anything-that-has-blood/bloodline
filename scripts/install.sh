#!/bin/sh
# Installs the packages into an empty app, as a user does, and checks and builds it. An app compiles
# the packages under rules of its own, so a problem can show here and nowhere else in this repository.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/repo" "$tmp/app"
git ls-files -co --exclude-standard | while read -r file; do [ ! -f "$file" ] || echo "$file"; done | tar -c -T - | tar -x -C "$tmp/repo"
git -C "$tmp/repo" init -q
git -C "$tmp/repo" add -A
git -C "$tmp/repo" -c user.name=check -c user.email=check@localhost commit -q -m check
rev=$(git -C "$tmp/repo" rev-parse HEAD)
version=$(sed -n 's/^    version: "\(.*\)"$/\1/p' packages/core/package.blood)
git -C "$tmp/repo" tag "v$version"
export BLOOD_PKG_ALLOW_LOCAL=1 # the repository above has a file:// address

# What the page "Getting started" says, word for word except for that address.
mkdir "$tmp/hello"
awk '/^```text hello\/package.blood$/ { on = 1; next } /^```$/ { on = 0 } on' docs/pages/start.md |
    sed "s|https://github.com/anything-that-has-blood/bloodline.git|file://$tmp/repo|" > "$tmp/hello/package.blood"
cp examples/guide/hello.blood "$tmp/hello/hello.blood"
# The store is in the temporary folder too. Otherwise every run leaves one behind in the user's cache.
(cd "$tmp/hello" && blood pkg lock && blood test hello --db "$tmp/store-hello" && blood check --db "$tmp/store-hello" && blood build hello.main --db "$tmp/store-hello" -o hello)
echo "ok: Getting started works"

# All packages together.

from_repo() { echo "source: .Git { url: \"file://$tmp/repo\", rev: \"$rev\", path: \"packages/$1\" }"; }
cat > "$tmp/app/package.blood" <<END
Package {
    name: "app"
    entry: "app.main"
    deps: [
        Dep { name: "bl", $(from_repo core), caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.server", $(from_repo server), caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.settings", $(from_repo settings), caps: [.Env, .Fs, .Stdio] }
        Dep { name: "bl.db", $(from_repo db), caps: [.Clock, .Net, .Scheduler] }
        Dep { name: "bl.migrate", $(from_repo migrate), caps: [.Clock, .Fs, .Net, .Scheduler, .Stdio] }
        Dep { name: "bl.auth", $(from_repo auth), caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.cache", $(from_repo cache), caps: [.Clock, .Random] }
        Dep { name: "bl.bus", $(from_repo bus), caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.orm", $(from_repo orm), caps: [.Clock] }
        Dep { name: "bl.idempotency", $(from_repo idempotency), caps: [.Clock, .Fs, .Net, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.ratelimit", $(from_repo ratelimit), caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.mcp", $(from_repo mcp), caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.jobs", $(from_repo jobs), caps: [.Clock, .Fs, .Net, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.profile", $(from_repo profile), caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio], allow_ffi: true, allow_callbacks: ["bl_profile_on_signal", "bl_profile_sample"] }
        Dep { name: "bl.metrics", $(from_repo metrics), caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.otel", $(from_repo otel), caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
        Dep { name: "bl.jwt", $(from_repo jwt), caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio] }
        Dep { name: "jwt", source: .Blood }
        Dep { name: "mcp", source: .Blood }
        Dep { name: "sql", source: .Blood, caps: [.Clock] }
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Dep { name: "crypto", source: .Blood }
        Dep { name: "config", source: .Blood, caps: [.Env, .Fs] }
    ]
    grants: [
        Grant { source: .Blood, via: ["http", "schedule"], caps: [.Clock] }
        Grant { source: .Blood, via: ["http", "tls"], caps: [.Fs] }
        Grant { source: .Blood, via: ["http", "tls.io"], caps: [.Fs, .Net] }
        Grant { source: .Blood, via: ["bl.otel", "otel"], caps: [.Clock, .Env, .Random] }
        Grant { source: .Blood, via: ["bl.otel", "otel.http"], caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
        Grant { source: .Blood, via: ["bl.otel", "otel.http", "log"], caps: [.Clock, .Env, .Fs, .Stdio] }
    ]
}
END
cat > "$tmp/app/app.blood" <<'END'
namespace app

@derive(config.Config)
struct Settings {
    @config.Config(key: "PORT")
    port: u16 = 8080,
}

@derive(bl.orm.Model)
@bl.orm.Model(table: "notes")
struct Note { @bl.orm.Model(key: true) id: i64, details: bl.orm.Json<i64>, tag: Option<str> }

priv fn notes() -> Vec<Note> needs { sql.Db } fails { sql.Error } { bl.orm.from<Note>().filter(Note.c().tag.is(.None)).all()? }

pub layer App: bl.Web needs { bl.profile.Profiler } { fn respond(req: bl.Req) -> bl.Resp { bl.profile.requests(req) { _ => bl.Resp.text(200, "ok") } } }

pub fn main() needs { std.sys.Host } fails { std.sys.IoError, http.RouteConflict, config.Error } {
    let settings = bl.settings.load<Settings>()?
    provide { bl.db.Breaker.Live(bl.db.BreakerOptions {}) } { assert !bl.db.Breaker.is_open() }
    let auth = bl.auth.config("http://localhost:8080", [bl.auth.github("id", std.Redacted.new("secret"))])?
    assert auth.session_days == 30
    provide { bl.ratelimit.Off } { bl.ratelimit.require(bl.ratelimit.Rule { name: "all", burst: 1, per_minute: 1 }, "ann") ?? () }
    assert bl.jobs.migrations().owner == "bl_jobs"
    provide { http.SseHub.None, bl.bus.ToLive } { bl.bus.Listener.heard(bl.bus.Message { topic: "a" }) }
    provide { sql.Recorder(.Sqlite) } { let _ = try notes() }
    assert bl.idempotency.migrations().owner == "bl_idempotency"
    assert (try bl.migrate.folder("app", "nowhere")) is .Err(_)
    provide { bl.cache.Off } { assert bl.cache.get_or<i64>("a", 1_000) { 1 } == 1 }
    provide { bl.otel.Off } { assert bl.otel.header_of(bl.Req.get("/").span()) == "" }
    let key = jwt.VerifyingKey.ed25519_from_array([7u8; 32])
    provide { crypto.Unaudited } { assert (try bl.jwt.require(bl.Req.get("/"), key, bl.jwt.Rules { issuer: "a", audience: "b" })) is .Err(_) }
    provide { bl.metrics.Off } { assert bl.recover(try bl.metrics.show(bl.Req.get("/metrics"), "")).status == 404 }
    let tools = mcp.Catalog.new() catch { _ => return }
    let _ = try bl.mcp.respond(bl.Req.get("/"), bl.mcp.Server { name: "app", version: "1" }, move tools) { _ => .Unknown }
    provide { bl.Log.Stderr, bl.profile.System, bl.profile.Live(bl.profile.Options {}), App } { bl.server.serve(settings.port)? }
}
END
cd "$tmp/app"
blood pkg lock
blood check --db "$tmp/store-app"
blood build app.main --db "$tmp/store-app" -o app
echo "ok: the packages install into an empty app"
