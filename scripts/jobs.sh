#!/bin/bash
# Runs jobs on SQLite and on a PostgreSQL of its own while workers are killed at random, and checks that every job ran.
# Before that, it checks that a server with workers in its process stops without losing or holding a job.
#   scripts/jobs.sh <the built jobstrial.main> [jobs] [seconds between kills] [port]
set -eu
app=$1 count=${2:-20000} pause=${3:-0.3} port=${4:-5495}
bin=$(pg_config --bindir 2>/dev/null || true)
[ -x "$bin/initdb" ] || bin=$(ls -d /usr/lib/postgresql/*/bin | sort -V | tail -1)
while (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; do port=$((port + 1)); done
tmp=$(mktemp -d)
pids=()
trap 'kill -9 ${pids[@]+"${pids[@]}"} 2>/dev/null || true; "$bin/pg_ctl" -D "$tmp/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT

"$bin/initdb" -D "$tmp/data" -U postgres -A trust >/dev/null
printf "port = %s\nlisten_addresses = '127.0.0.1'\nunix_socket_directories = ''\nfsync = off\n" "$port" >> "$tmp/data/postgresql.conf"
"$bin/pg_ctl" -D "$tmp/data" -l "$tmp/server.log" -w start >/dev/null

# Four workers. One of them is killed and replaced after every pause, until all have ended by themselves.
trial() {
    local name=$1 db=$2 start=$SECONDS kills=0 alive i
    "$app" "$db" fill "$count" || { echo "FAILED: $name: adding jobs"; exit 1; }
    pids=()
    for i in 0 1 2 3; do "$app" "$db" work & pids+=($!); done
    while :; do
        sleep "$pause"
        alive=0; for i in 0 1 2 3; do kill -0 "${pids[$i]}" 2>/dev/null && alive=$((alive + 1)); done
        [ "$alive" -gt 0 ] || break
        i=$((RANDOM % 4))
        if kill -9 "${pids[$i]}" 2>/dev/null; then
            wait "${pids[$i]}" 2>/dev/null || true
            kills=$((kills + 1))
            "$app" "$db" work & pids[$i]=$!
        fi
    done
    wait 2>/dev/null || true
    [ "$kills" -gt 0 ] || { echo "FAILED: $name: no worker was killed, so nothing was tried"; exit 1; }
    local said; said=$("$app" "$db" report)
    case "$said" in
        "different=$count runs="*" waiting=0 failed=0 held=0") ;;
        *) echo "FAILED: $name: $said"; exit 1 ;;
    esac
    local runs=${said#*runs=}; runs=${runs%% *}
    echo "ok: $name ran $count jobs, $((runs - count)) of them twice, while $kills workers were killed, in $((SECONDS - start)) s"
}

# A server with two workers in its process gets SIGTERM while they run jobs of 0.4 seconds each. The two
# jobs that run have to finish, and no other job may be left borrowed.
stops() {
    local name=$1 db=$2 http=5311 pid code=0 said ran left
    while (exec 3<>"/dev/tcp/127.0.0.1/$http") 2>/dev/null; do http=$((http + 1)); done
    "$app" "$db" slow 40
    "$app" "$db" serve "$http" 2>"$tmp/serve.log" & pid=$!; pids=("$pid")
    for _ in $(seq 100); do curl -s -m 1 "http://127.0.0.1:$http/" >"$tmp/answer" && break; sleep 0.05; done
    [ "$(cat "$tmp/answer")" = hello ] || { echo "FAILED: $name: no answer next to the workers"; cat "$tmp/serve.log"; exit 1; }
    sleep 1
    kill -TERM "$pid"
    for _ in $(seq 100); do kill -0 "$pid" 2>/dev/null || break; sleep 0.05; done
    kill -0 "$pid" 2>/dev/null && { echo "FAILED: $name: the server still runs 5 seconds after SIGTERM"; exit 1; }
    wait "$pid" || code=$?
    [ "$code" -eq 0 ] || { echo "FAILED: $name: SIGTERM ended the server with $code"; cat "$tmp/serve.log"; exit 1; }
    said=$("$app" "$db" report)
    ran=${said#*runs=}; ran=${ran%% *}; left=${said#*waiting=}; left=${left%% *}
    [ "$ran" -ge 3 ] && [ "$said" = "different=$ran runs=$ran waiting=$((40 - ran)) failed=0 held=0" ] || { echo "FAILED: $name: after SIGTERM: $said"; exit 1; }
    echo "ok: $name server stopped after $ran jobs and put the other $left back"
}

stops SQLite "$tmp/stop.db"
"$bin/createdb" -h 127.0.0.1 -p "$port" -U postgres stop
stops PostgreSQL "postgres://postgres@127.0.0.1:$port/stop?sslmode=disable"
trial SQLite "$tmp/jobs.db"
trial PostgreSQL "postgres://postgres@127.0.0.1:$port/postgres?sslmode=disable"
