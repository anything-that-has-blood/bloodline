#!/bin/bash
# Checks bl.idempotency with processes that send the same requests at the same time, on a PostgreSQL of its own and on
# an SQLite file, and while one of them is killed.
#   scripts/idempotency.sh <the built oncetrial.main> [port]
set -eu
app=$1 port=${2:-5510}
bin=$(pg_config --bindir 2>/dev/null || true)
[ -x "$bin/initdb" ] || bin=$(ls -d /usr/lib/postgresql/*/bin | sort -V | tail -1)
while (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; do port=$((port + 1)); done
tmp=$(mktemp -d)
server() { "$bin/pg_ctl" -D "$tmp/data" -l "$tmp/server.log" -w "$@" >/dev/null; }
trap 'server -m immediate stop || true; rm -rf "$tmp"' EXIT
fail() { echo "FAILED: $1"; cat "$tmp"/*.out; exit 1; }

"$bin/initdb" -D "$tmp/data" -U postgres -A trust >/dev/null
printf "port = %s\nlisten_addresses = '127.0.0.1'\nunix_socket_directories = ''\nfsync = off\n" "$port" >> "$tmp/data/postgresql.conf"
server start
for db in killed tx tx_killed; do "$bin/createdb" -h 127.0.0.1 -p "$port" -U postgres "$db"; done

# together <name> <database> <count> [kill|-] [send_tx]: four processes send the same requests, and get the same responses.
together() {
    local name=$1 db=$2 count=$3 send=${5:-send} jobs_=() victim= runs different
    "$app" "$db" migrate > "$tmp/$name.migrate.out" 2>&1 || fail "$name: migrate"
    if [ "${4:-}" = kill ]; then
        # Each request takes at least 2 ms, so it is not done when it dies.
        "$app" "$db" "$send" "$count" > "$tmp/$name.killed.out" 2>&1 & victim=$!
        sleep 0.2; kill -9 "$victim"; wait "$victim" 2>/dev/null || true
        [ ! -s "$tmp/$name.killed.out" ] || fail "$name: the process was done before it was killed"
    fi
    for i in 1 2 3 4; do "$app" "$db" "$send" "$count" > "$tmp/$name.$i.out" 2>&1 & jobs_+=($!); done
    for job in "${jobs_[@]}"; do wait "$job" || fail "$name: a process"; done
    [ "$(cat "$tmp/$name".[1-4].out | cut -d' ' -f1 | sort -u | wc -l | tr -d ' ')" = 1 ] || fail "$name: different responses"
    # In a transaction on SQLite, the others wait in the database.
    [ "$name" = "${name#sqlite_tx}" ] && { grep -q 'waited=[1-9]' "$tmp/$name".[1-4].out || fail "$name: no two requests at the same time"; }
    read -r runs different <<< "$("$app" "$db" report)"
    [ "$different" = "different=$count" ] || fail "$name: $runs $different"
    # Without a transaction, the request that was running in the killed process can run again.
    [ "$runs" = "runs=$count" ] || { [ -n "$victim" ] && [ "$send" = send ] && [ "$runs" = "runs=$((count + 1))" ]; } || fail "$name: $runs $different"
    echo "ok: $name, $runs of $count requests"
}

url="postgres://postgres@127.0.0.1:$port"
together postgres "$url/postgres?sslmode=disable" 500
together postgres_killed "$url/killed?sslmode=disable" 400 kill
together sqlite "$tmp/a.db" 200
together sqlite_killed "$tmp/b.db" 400 kill
together postgres_tx "$url/tx?sslmode=disable" 500 - send_tx
together postgres_tx_killed "$url/tx_killed?sslmode=disable" 400 kill send_tx
together sqlite_tx "$tmp/c.db" 200 - send_tx
together sqlite_tx_killed "$tmp/d.db" 400 kill send_tx
[ -z "${SHOW:-}" ] || tail -n +1 "$tmp"/*.out
