#!/bin/bash
# Checks bl.bus with three live servers on one database, on a PostgreSQL of its own and on an SQLite file: every client
# gets every message once, also when a transaction commits late, the database restarts or a server is killed.
#   scripts/bus.sh <the built bustrial.main> [port]
set -eu
app=$1 port=${2:-5520}
bin=$(pg_config --bindir 2>/dev/null || true)
[ -x "$bin/initdb" ] || bin=$(ls -d /usr/lib/postgresql/*/bin | sort -V | tail -1)
while (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; do port=$((port + 1)); done
tmp=$(mktemp -d)
pids=()
server() { "$bin/pg_ctl" -D "$tmp/data" -l "$tmp/server.log" -w "$@" >/dev/null; }
trap 'kill -9 ${pids[@]+"${pids[@]}"} 2>/dev/null || true; server -m immediate stop || true; rm -rf "$tmp"' EXIT
fail() { echo "FAILED: $1"; tail -n 5 "$tmp"/*.log; exit 1; }

"$bin/initdb" -D "$tmp/data" -U postgres -A trust >/dev/null
printf "port = %s\nlisten_addresses = '127.0.0.1'\nunix_socket_directories = ''\nfsync = off\n" "$port" >> "$tmp/data/postgresql.conf"
server start

post() { curl -s -f -m 10 -o /dev/null -d "$2" "http://127.0.0.1:$1"; }
# What a client got, without the times.
got() { sed -n 's/^data: \([^ {]*\) [0-9]*.*/\1/p' "$tmp/$name.client$1"; }
# everyone <count> <client>...: waits until those clients have that many messages, and checks that none came twice.
everyone() {
    local count=$1 c; shift
    for c in "$@"; do
        for _ in $(seq 100); do [ "$(got "$c" | wc -l)" -ge "$count" ] && break; sleep 0.05; done
        [ "$(got "$c" | wc -l | tr -d ' ') $(got "$c" | sort -u | wc -l | tr -d ' ')" = "$count $count" ] || fail "$name: client $c got $(got "$c" | wc -l) messages, $(got "$c" | sort -u | wc -l) different, instead of $count"
    done
}

trial() {
    name=$1; local db=$2 ports=() servers=() clients=() senders=() p i slowest=0 ms code=0
    "$app" "$db" migrate
    p=5331
    for i in 1 2 3; do
        while (exec 3<>"/dev/tcp/127.0.0.1/$p") 2>/dev/null; do p=$((p + 1)); done
        "$app" "$db" serve "$p" 2>"$tmp/$name$i.log" & servers+=($!); pids+=($!); ports+=("$p"); p=$((p + 1))
    done
    for i in 1 2 3; do
        p=${ports[$((i - 1))]}
        for _ in $(seq 100); do curl -s -m 1 -o /dev/null "http://127.0.0.1:$p/slowest" && break; sleep 0.05; done
        curl -s -N "http://127.0.0.1:$p/events" > "$tmp/$name.client$i" & clients+=($!); pids+=($!)
    done
    sleep 0.5 # The receivers have started.

    # All servers send at the same time.
    for i in 1 2 3; do
        (for n in $(seq 100); do post "${ports[$((i - 1))]}/say" "s$i-$n" || exit 1; done) & senders+=($!)
    done
    for p in "${senders[@]}"; do wait "$p" || fail "$name: sending"; done
    everyone 300 1 2 3
    for p in "${ports[@]}"; do ms=$(curl -s -m 2 "http://127.0.0.1:$p/slowest"); [ "$ms" -le "$slowest" ] || slowest=$ms; done
    [ "$slowest" -lt 500 ] || fail "$name: a message took $slowest ms"

    # A message whose transaction commits after later ones, and one that is undone.
    post "${ports[0]}/hold?ms=700" held & p=$!
    sleep 0.2
    post "${ports[1]}/undo" undone || fail "$name: undo"
    for n in 1 2 3; do post "${ports[1]}/say" "after$n" || fail "$name: sending during a transaction"; done
    wait "$p" || fail "$name: a late commit"
    everyone 304 1 2 3
    ! grep -q undone "$tmp/$name".client* || fail "$name: a message that was undone arrived"

    if [ "$name" = PostgreSQL ]; then
        server -m immediate stop; sleep 1; server start
        for _ in $(seq 60); do post "${ports[0]}/say" back && break; sleep 0.1; done
        everyone 305 1 2 3
    fi

    kill -9 "${servers[2]}"; wait "${servers[2]}" 2>/dev/null || true
    post "${ports[0]}/say" last || fail "$name: sending after a kill"
    everyone $([ "$name" = PostgreSQL ] && echo 306 || echo 305) 1 2

    kill -TERM "${servers[0]}" "${servers[1]}"
    for i in 0 1; do wait "${servers[$i]}" || code=$?; done
    [ "$code" -eq 0 ] || fail "$name: SIGTERM ended a server with $code"
    for p in "${clients[@]}"; do wait "$p" 2>/dev/null || true; done
    pids=()
    echo "ok: $name, three servers, every message once, the slowest in $slowest ms"
}

trial SQLite "$tmp/bus.db"
trial PostgreSQL "postgres://postgres@127.0.0.1:$port/postgres?sslmode=disable"
