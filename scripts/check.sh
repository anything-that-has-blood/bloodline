#!/bin/sh
# Everything that must pass before a change is merged.
#   scripts/check.sh           all of it
#   scripts/check.sh tests     checks, lint and tests
#   scripts/check.sh builds    every program, the docs, the trials with failures, and the installation
# CI runs the two parts as separate jobs at the same time.
set -eu
cd "$(dirname "$0")/.."
part=${1:-all}

blood pkg fetch # a fresh clone has none of the locked packages yet

if [ "$part" != builds ]; then
    sh scripts/release.sh notes > /dev/null # each version needs a section in CHANGELOG.md
    blood check
    # Only the framework: warnings in the examples and the docs server make a full lint exit with 1.
    blood lint packages/core packages/server packages/settings packages/db packages/auth packages/ratelimit packages/idempotency packages/bus packages/migrate packages/cache packages/orm packages/mcp packages/jobs packages/profile packages/metrics packages/otel packages/jwt
    blood test
fi

if [ "$part" != tests ]; then
    # `blood check` and `blood test` can both pass on a `main` that does not build, so build them all.
    # One at a time: nothing says that two blood commands can safely share one store, and three
    # groups with a store each were no faster on a CI machine. CI keeps the store between runs.
    out=$(mktemp -d)
    trap 'rm -rf "$out"' EXIT
    for entry in hello.main guide.home.main settings.main processes.main workers.main database.main logging.main crashy.main dbtrial.main authtrial.main migratetrial.main ormtrial.main ormstart.main ormlive.main migrations.main embed.main jobstrial.main oncetrial.main bustrial.main bus.main profiled.main metered.main telemetry.main upload.main jobs.main login.main soak.main api.main tasks.main docs.main docsite.main speed.main; do
        blood build "$entry" -o "$out/${entry%.main}"
    done
    # The names of functions are only in a program that is built with this.
    blood build profiletrial.main --symbols -o "$out/profiletrial"

    "$out/docsite"

    bash scripts/processes.sh "$out/crashy"
    bash scripts/database.sh "$out/dbtrial" "$out/authtrial" "$out/migratetrial" "$out/ormtrial"
    bash scripts/jobs.sh "$out/jobstrial"
    bash scripts/idempotency.sh "$out/oncetrial"
    bash scripts/bus.sh "$out/bustrial"
    "$out/profiletrial" "$out/profiles"

    sh scripts/install.sh
fi
