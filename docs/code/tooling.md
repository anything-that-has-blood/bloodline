# Index: tooling, workflows, theme, trials and example programs (at commit adc5664)

## workspace.blood 4cc935f043
Lists all member packages, pins the toolchain (0.0.30) and grants capabilities to transitive standard packages.
- The toolchain version is also in `scripts/install_blood.sh` (with two checksums), README.md, `docs/theme/home.html`, `docs/pages/start.md` and `limits.md`.

# packages/*/package.blood
Manifests of the 17 published packages; all have one shared version.
- `scripts/release.sh` refuses different versions. Dependencies between packages have no `source`, so an app must list each of them.
- Examples, tests, docs and tools carry the same version, but nothing checks theirs.
- `caps` are repeated in docs pages, example and test manifests and `scripts/install.sh`.

## scripts/check.sh 7b6e0840da
Everything that must pass; `tests` and `builds` are the two halves that CI runs as separate jobs.
- `tests`: release notes exist, `blood check`, lint (only `packages/`), `blood test`.
- `builds`: a hand-written list of entries, then docsite, then the trials (processes, database, jobs, idempotency, bus, profile), then `install.sh`.
- A new program or trial has to be added to the list by hand. `profiletrial` is built apart, with `--symbols`.
- Builds one at a time on purpose: sharing one store between blood commands is not known to be safe.

## scripts/install.sh 4dacb3cafc
Installs the packages into empty apps, from a temporary git repository made of the working tree.
- The first app is the manifest on the page "Getting started" plus `hello.blood`; the tag it names must equal the version of `packages/core`.
- The second app uses all packages, with a manifest and code inside the script. New capabilities or API changes must be repeated there.
- Runs last in `check.sh builds`. Uses stores of its own in the temporary folder.

## scripts/install_blood.sh 245fb2b3db
Installs the pinned toolchain on a Linux CI runner and checks installer and archive by checksum.
- Needs `RUNNER_TEMP` and `GITHUB_PATH`. Its hash is part of the key of the CI build cache.

## scripts/release.sh a3229eb2ad
Creates the tag and the GitHub release for the version in `packages/core/package.blood`, unless the tag exists.
- Every manifest of the repository must have that version.
- `notes` only prints the CHANGELOG section `## <version> - <date>`; `check.sh tests` uses it as a check.
- Called by the job `release` in check.yml, on each push to main.

## scripts/processes.sh 664dbef4e0
Tests `bl.server.processes` from outside with the program `crashy`: crashes, orphans, SIGTERM, readiness, a port in use.
- Eight cases run at once, each in a subshell with its own port, log and trap.
- Only Linux checks that every process gets requests; on macOS one process gets every connection.

## scripts/database.sh 0d8f9940fc
Runs the trials dbtrial, authtrial, migratetrial and ormtrial on a PostgreSQL of its own, then freezes, stops and restarts it, and kills SQLite writers.
- Needs `initdb`, `psql`, `sqlite3`, `perl` (for a timeout). `SHOW=1` prints the logs of the failures.
- Compares `tests/migrate/embedded.blood` with fresh output of `migratetrial ... embed`.
- `sleep`, `each STOP/CONT` and the 800 ms limit belong together with the 500 ms deadline in dbtrial.

## scripts/jobs.sh a1b1fed6f9
Runs jobs while workers are killed at random, and checks that a server with workers stops cleanly, on SQLite and PostgreSQL.
- `stops` runs before `trial`. Uses `jobstrial`; the report must be exactly `different=N ... waiting=0 failed=0 held=0`. A trial in which no worker was killed fails.

## scripts/idempotency.sh facbbc49c7
Four processes send the same keyed requests, also after one was killed, on PostgreSQL and SQLite.
- Uses `oncetrial`; equal digests mean equal responses. After a kill, one request may have run twice with `once`, and none with `once_in_tx`.

## scripts/bus.sh a5df83ba2c
Three live servers on one database: every client gets every message once, also after a late commit, a restart and a kill.
- Uses `bustrial`. Expected counts add up through the trial (300, 304, 305, 306), so a new message changes all later ones.

## .github/workflows/check.yml 413c903f85
Jobs `check` (tests, coverage), `build` (programs, trials, installation), `speed`, `badge`, `release`.
- `release` needs `check` and `build`, not `speed`. Only `badge` and `release` can write.
- Only `build` uses the build cache, so a stale entry cannot hide a failing test.
- Coverage comes from Bloodwork at a pinned commit, limit 90%. `speed` compares with the commit before the push, or the base of the pull request.
- A newer push cancels the run of a pull request, but never one on `main`, which could be releasing.

## .github/workflows/docs.yml 966d3049f7
Builds `docsite` and publishes `docs/site` to GitHub Pages on each push to main, without waiting for `check`.
- Passes the base path as a prefix.

## tools/docs/main.blood 38ea48b612
`docsite [prefix]`: turns `docs/pages/*.md` and CHANGELOG.md into `docs/site`, with navigation, search index and test count.
- Pages must be listed in `groups()`, also for their order. Theme files are copied from a list in `build`.
- Fails for broken internal links and anchors, unknown regions and unused regions. Region names are unique across `examples/guide`, `examples/api` and `examples/login`; `examples/tasks` is shown by whole file.
- Links are written from `/` and moved under the prefix by `at_prefix` at the end.
- `docs/site` is deleted before the build.

## tools/docs/markdown.blood c57775f365
The Markdown subset of the pages; it refuses other lines instead of guessing.
- Supports `##`, `###`, tables, `- `, `1. `, `> `, fences, paragraphs and raw HTML blocks. No nested lists or wrapped items.
- A block needs a blank line before it, otherwise it becomes part of the paragraph.
- Ids of `###` get a number when repeated, those of `##` do not. `main.blood` slugs `##` again for the search index.
- Covered by `markdown_tests.blood`.

## tools/docs/highlight.blood 5ab793bf79
Escapes and marks up code for blood, ts, js, sh and json; other languages are only escaped.

## tools/docs/home.blood 72dba089c7
Fills `docs/theme/home.html` with samples and drawings.
- `ACTS` must describe each layer of the sample `stack`, or the build fails. The same goes for the changed lines of `failing`.
- `DRAW_MS` and the classes `t0` to `t17` must match `home.css`: no style attributes, because the content security policy forbids them.
- The numbers in `bars` repeat the table in `docs/pages/workers.md`. Covered by `home_tests.blood`.

## tools/speed/main.blood 20322f5b3a
`speed <commit>`: compares benchmarks of the checkout with another commit; fails at more allocations or over 10% more time.
- In CI, two versions of Blood are not compared, because only one is installed there.
- Takes the best of three alternating rounds. A benchmark whose own code changed is not compared.
- Covered by `main_tests.blood`.

## docs/serve.blood d0d2f740f7
The program `docs`: serves `docs/site` with its 404 page. It is also shown as an example.
- Arguments are address and port, by default 127.0.0.1 and 8090. Has tests with `MemFs`.

## docs/theme/page.html d20f50c19e
Template and styles of the documentation pages.
- `{{name}}` values come from `page()` in `tools/docs/main.blood`; an unknown name fails the build.
- The menu is a native popover: a sidebar above 52rem, opened by the button below that. Ids in use: main, search, results, theme, menu, nav.

## docs/theme/style.css 4694bb3153
See the note about `docs/theme/page.html`.

## docs/theme/site.js ad764264c7
Theme, copy buttons, search and the current section in "On this page". Pages work without it.
- Addresses are resolved from the script's own address, so the prefix needs no setting.
- `search.json` is loaded at the first search, and again if that failed. A hidden line with `role="status"` tells screen readers the result. The theme is stored in `localStorage.theme`, which `home.js` reads too.

## docs/theme/home.html c1f0d14413
The homepage: a carousel of five packages made of radio buttons, then one section for each subject.
- The package is switched by CSS (`:has(:checked)`), so it works without a script.
- Results under the samples are written by hand; the tests in `examples/guide/home.blood` check them.
- Colors and fonts are repeated in `style.css`. Names of processes, port logs and speeds are text in the page.

## docs/theme/home.css a4c2ad74e3
See the note about `docs/theme/home.html`.

## docs/theme/home.js 6846861f42
Runs the carousel, plays drawings when they are seen, copies commands.
- The animation `stay` of the bar is the clock; pausing it pauses the slides.
- `play` drawings get `wait` or `run`; without either everything is visible. With reduced motion, nothing plays.

## tests/processes/crashy.blood 4bb290d671
The app for `scripts/processes.sh`: `/trap`, `/slow` (2 s) and the process id, in the modes plain, live, workers and broken.

## tests/db 81b3efa60e
Program `dbtrial` (`suite`, `migrate`, `write`, `watch`) for `scripts/database.sh`, and tests on SQLite.
- `suite` prints only `suite: ` when all holds.

## tests/auth 827f090f80
Program `authtrial <url>`: every login scenario on PostgreSQL with a pretended provider, and logins at the same time. `providers` asks the real ones.

## tests/migrate 689d5d7ae3
Program `migratetrial` with SQL files in `sql/`, for the command, both databases and SQL as code.
- `embedded.blood` is generated: run the program with `embed` after a change in `sql/`.
- `released_tests.blood` has the checksum of every migration of the packages. A new migration needs a line there.

## tests/jobs 3babf04c8d
Programs `jobstrial`, `oncetrial` and `bustrial` for the scripts of the same name, and tests on SQLite.
- Leases are short in the trials (2 s and 1 s), but the default of 5 minutes in `jobstrial serve`, so that a held job shows.

## tests/idempotency 6b758c1907
See the note about `tests/jobs`.

## tests/bus 523f9f6a83
See the note about `tests/jobs`.

## tests/orm 86bb0138c6
Program `ormtrial [url]`: one suite for PostgreSQL and SQLite; prints nothing if all holds. `blood test` runs it on SQLite.
- `random.blood` compares random queries, joins and batches with a filter in memory. A failure names the seed.
- `random_writes.blood` does the same with 15 kinds of write, with and without hooks and transactions. A new kind of write belongs in `WRITES`, `expect` and `write`.

## tests/profile/main.blood f23f8e2ff6
Program `profiletrial <empty directory>`: records real requests and checks where time went. Needs `--symbols`.

## tests/soak eb8f245cbd
Program `soak`: hours of load with failures of the database, watching memory, files and connections. CI only builds it.
- Needs `oha` and PostgreSQL. Replaces port 8080 in the text of two examples, and fails if they no longer contain it.

## examples/guide 4b8ed911d1
Every sample of the documentation, one file for each subject, with tests; regions are marked `// docs: name` to `// docs: end`.
- The entry is `hello.main`; other programs have a namespace of their own, such as `ormstart.main` or `profiled.main`.
- `hello.blood` is also in README.md, in "Getting started" and in `install.sh`.
- `home.blood` has the samples of the homepage; its results are repeated in `docs/theme/home.html`.
- `jobs.blood`, `cache.blood`, `bus.blood`, `idempotency.blood`, `metered.blood`, `telemetry.blood` use `bl.orm`; `database.blood` and `workers.blood` use `sql` directly.

## examples/api/api.blood f99b1ba5bf
A JSON API from an annotated service, with the TypeScript client. The homepage shows its region `api-service` from `@derive(http.Api)` on.

## examples/tasks 2046c4c230
A complete app: router, all layers, guest sessions, CSRF, `bl.orm` on SQLite, on the event loop.
- `docs/pages/tasks.md` shows `store`, `app` and `main` as whole files, and one test copied by hand.

## examples/login e8b7fbf21b
Login with Google and GitHub, on PostgreSQL (a pool for each thread) or SQLite (`bl.db.share`), with worker threads.
- `/auth/` has a longer deadline (10 s), because the callback waits for the provider first.
- Providers without a client id are left out. `tokens.blood` is only a sample for the page about API tokens.
