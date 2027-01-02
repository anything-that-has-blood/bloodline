# Index: packages/auth, jwt, ratelimit, mcp, settings, and examples/login

Read at version 0.20.0, and compared with each change up to 0.24.0 (Blood 0.0.30).

## packages/auth/package.blood 220aa3b16b
Manifest of `bl.auth`, which needs `bl`, `bl.db`, `bl.orm`, `http` and `sql`.
- The package has no tests of its own: they are in `tests/auth`, against pretend providers, on SQLite (`suite_tests.blood`) and PostgreSQL (`main.blood`).

## packages/auth/auth.blood 0ffd5ca7d4
The services `Auth` and `SignUp`, the layer `Live`, `routes`, the guards for users, and the cookies.
- `routes` calls `Auth.session` for every request, then `respond` only for `/auth/`, then `renew`. A database failure in `session` is a 503.
- `Live` keeps one flag between `session` and `renew`, so provide it per request (or per thread that handles one request at a time).
- Session ids start with `bl.auth:`; `user` and `this_device` check it, so a session of `bl.sessions` never counts as a login.
- `renew` does nothing if the response already sets the session cookie, as login and logout do.
- `local_path` is the only guard against open redirects; every `return_to` passes through it before it is stored. Tests: `tests/auth/suite.blood`, `tests/auth/suite_tests.blood`.

## packages/auth/flow.blood c017d1216d
The routes: login page, start, callback, connect, logout.
- Unknown paths and providers give `.None`, which leaves the request to the app. HEAD on start and callback is a 405.
- Callback order: state against the cookie, take the attempt out of the database, ask the provider, find or open the account, new session, end the old one, cookies.
- A wrong state leaves the attempt alone. Once the state fits, the attempt is over whatever happens.
- `connect` and `logout` need the CSRF token, in the header or the form field `csrf_token`. `finish_connect` checks that the same user is still logged in.
- Failures in the browser flow are pages (`or_page`); `connect` and `logout` answer with JSON failures through `bl.recover`. Tests: `tests/auth/suite.blood`; concurrent callbacks and first logins in `tests/auth/main.blood`.

## packages/auth/accounts.blood dc630b734b
Users, identities, sessions and logins in progress, and their migrations.
- Cookie secrets are 32 random bytes as base64url (43 characters). The tables only have their SHA-256, as `id`, and `is_hash` checks an id that comes from a request.
- state, nonce and PKCE verifier are HMACs of the attempt secret, so nothing of them is stored.
- Email addresses are stored in lower case. Accounts are never joined by them. `find_person` looks for the identity twice, because of concurrent first logins.
- Expired sessions are deleted at the next login, expired attempts at the next start. A session is extended at most once a day.
- `delete_user` and `disconnect` run in `sql.tx_write`; `disconnect` first updates the user row to lock it. Tests: `tests/auth/suite.blood`.

## packages/auth/provider.blood e8a6fa1491
The conversation with a provider: authorize address, code exchange, ID token checks, GitHub API.
- The signature of an ID token is not checked, on purpose: it comes straight from the token address over HTTPS.
- All calls of one login share `BUDGET_MS`. Answers are limited to 256 KiB. 5xx and 429 become 503, any other status than 200 a 502.
- `Live(at_once)` never queues: calls over the limit fail at once. Provide it once per process.
- Only reasons are logged. `aud` may be a list only with this app alone; an email address counts only if verified (GitHub: primary and verified).
- Tests: `tests/auth/suite.blood` (`bad_answers`, `unconfirmed_email`), with `tests/auth/pretend.blood` as provider.

## packages/auth/config.blood c796de997a
Providers and the checked configuration.
- `config` is the only way to a `Config`, because `url` and `providers` are private. `session_days` and `login_path` are public and not checked.
- All addresses are built from the configured URL, never from `Host`. HTTP is accepted only for localhost and 127.0.0.1, and decides cookie names and `Secure`.
- Provider names become path segments and are stored with identities; `login`, `logout` and `connect` are reserved.
- Tests: `tests/auth/suite_tests.blood`.

## packages/auth/tokens.blood ca12eec888
API tokens for programs, and `require_scope`.
- A token is `bl_` and a secret like that of a session; its hash is the id. The table is version 2 of the migrations in accounts.blood. A new token removes the expired ones of its user.
- `require_scope` takes the session path (with `bl.require_csrf`) only if the authorization scheme is not Bearer. A bad token is never made good by a session.
- `create_token` relies on the caller having called `require_user`.
- `seen_s` is written at most once an hour, and a failure of that write is ignored.
- Tests: `tests/auth/tokens.blood`.

## packages/auth/direct.blood 1f8d885ad1
Login at a provider for apps with their own accounts, without database, routes or cookies.
- Uses `authorize_address`, `is_state` and `ask` of provider.blood. A `Login` has no expiry; the app has to bind its key to the browser.
- Tests: `tests/auth/suite_tests.blood`.

## packages/auth/pages.blood 94b8f2e8ea
The login page and the error pages.
- The CSP allows only the inline style, by its hash. `page` and `problem` take markup, so callers escape labels.
- Tests: `tests/auth/suite.blood`.

## packages/auth/fake.blood e2bf0308af
Replacement of `Live` for the tests of an app.
- The cookie `bl_auth_fake` contains the whole user, so it believes every request. `/auth/...` is not answered.
- Tests: `tests/auth/suite_tests.blood`; used in `examples/login/app.blood`.

## packages/jwt/package.blood 1b6e99ab29
Manifest of `bl.jwt`, on `bl` and Blood's `jwt`.

## packages/jwt/jwt.blood 8735f2c3dd
Checks the bearer token of a request with Blood's `jwt` package.
- The algorithm comes from the key. Blood's package refuses `none`, `crit`, duplicate keys and oversized tokens, and checks the signature before the claims.
- `exp`, `iss` and `aud` are always required. Empty rules refuse everybody. Every reason is a plain 401.
- No key download and no `kid` handling: there is exactly one key.
- Tests: `packages/jwt/jwt_tests.blood`.

## packages/ratelimit/package.blood e132871534
Manifest of `bl.ratelimit`, on `bl` and Blood's `ratelimit`.

## packages/ratelimit/ratelimit.blood a97e4adbeb
Token buckets for each visitor and rule, in memory.
- Visitors are SipHash values with a random key; at most 50,000 per rule. When full, Blood's limiter removes idle ones, and if none is idle all are cleared.
- One mutex for all rules. A limiter is taken out of the map and put back during each call. Time is monotonic.
- A rule is known by its name: the limits of the first use stay for the life of the process.
- `visitor_of` reads `raw_headers` itself, because the last line counts and `req.header` gives the first.
- Tests: `packages/ratelimit/ratelimit_tests.blood`, `examples/guide/ratelimit.blood`.

## packages/mcp/package.blood ba6996f356
Manifest of `bl.mcp`, on `bl`, `jsonrpc` and Blood's `mcp`.

## packages/mcp/mcp.blood da06886c77
One MCP message for each POST, with a new `mcp.Session` every time.
- Order: origin (403), method (405), content type (400 or 415), version header (400), then JSON-RPC, whose errors are a 200 with an error body.
- For versions before 2026-07-28, `shake_hands` feeds a greeting first and throws its answer away. `begins_alone` says when not to.
- Notifications give a 202. `.Later` keeps nothing: the app stores the request and calls `respond` again.
- Authentication is up to the app, before `respond`.
- The longest message is fixed at 4 MiB, whatever Blood's own limit is.
- Tests: `packages/mcp/mcp_tests.blood`.

## packages/settings/package.blood db8b81005f
Manifest of `bl.settings`, on Blood's `config` only; it does not use `bl`.

## packages/settings/settings.blood 4263aba244
Loads a `config.Config` struct from the environment, `.env.local` and `.env`.
- Later sources of the loader win, so they are added from weakest to strongest. An empty value counts as present.
- A syntax error in a file ends the load before fields are checked. Values never appear in the report.
- It prints the report to standard error itself and fails too.
- Tests: `packages/settings/settings_tests.blood`.

## examples/login/package.blood b148a2e441
Manifest of the example, with `login.main` as entry.

## examples/login/main.blood 33a059296b
Settings, wiring for PostgreSQL and SQLite, and the server. Parts between `docs:` marks are shown in docs/pages/login.md.
- `Providers.Live(4)` is provided once, below the 8 threads; the other layers are provided for each request.
- `/auth/` has a 10 s database deadline, since the callback waits for the provider first; other paths have 2 s.
- PostgreSQL has a pool for each thread, SQLite one shared database.

## examples/login/app.blood 7baddd79e7
The app: account page, `/me`, and its tests with `bl.auth.Fake`.
- Shows both answers without a login: redirect for a page, 401 for an API. Forms carry `csrf_token`.
- Its tests are in the same file.

## examples/login/tokens.blood 161ebf39c2
The example of docs/pages/tokens.md: a route that creates a token, and one that accepts it. It is compiled, but not routed by the app.
