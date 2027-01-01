# Index: packages/core, request side, and packages/server/api.blood, server.blood

Read at version 0.20.0, and compared with each change up to 0.23.0 (Blood 0.0.30). log, later and supervisor are not covered here.

## packages/core/package.blood 27bd8dc5a8
Manifest of package `bl`, which depends on nothing outside the standard library.
- Tests and `bench.blood` are in their own batch, so they are not part of the package.

## packages/core/request.blood 40d5072542
The request as a plain value, with lookups of headers, cookies, query and path parameters.
- Headers stay one text block (`raw_headers`) and are searched on each lookup; the first match wins, for query and cookies too.
- `path` is not percent-decoded. `params` are decoded, and only `Router.resolve` fills them. `query` decodes names and values.
- A body that is not UTF-8 is in `data`, and then `body` is empty. `req.bytes()` (in form.blood) gives either.
- `Req { x, ..req.clone() }` copies the body too. `trace`, `sessions` and `Router.resolve` each do it.
- `std.num.parse_u64` accepts a leading `+`; `param_u64` refuses it first. `find_header`, `same_name`, `after` and `form_decode` are shared with response.blood and form.blood.
- Tests: `request_tests.blood`.

## packages/core/response.blood e1b18a75f6
The response as a plain value, and its constructors.
- `data` is sent instead of `body` unless it is empty. `topic`, `counted` and `later` mark responses that stay open or come later.
- Headers are pairs that may repeat. Line breaks are not checked here: `http` drops such headers when `write_response` hands them over.
- `Resp.html` does not escape; `escape_html` does.
- Tests: in `layers_tests.blood` (headers) and `fail_tests.blood` (`escape_html`).

## packages/core/router.blood 46948967ab
Matches method and path to a value of the app's own enum, with a tree of path segments.
- Meant to be a `const`, built when compiling. Nodes refer to each other by index; node 0 is the root.
- The path is split before decoding, so `%2F` stays inside its parameter. A literal is compared raw first, then decoded.
- `walk` tries literals before the parameter and backtracks. HEAD falls back to GET only when no HEAD route matches.
- The 405 list comes from `allowed_methods`, a scan over all routes, only after nothing matched.
- A segment that is not exactly `{name}` is a literal, also `{}` and `a{id}`. There are no wildcards.
- Tests: `router_tests.blood`. Benchmarks: `bench.blood`.

## packages/core/form.blood b0f879c778
Forms, urlencoded and multipart, and uploaded files.
- `require_content_type` runs first, so the prefix comparison after it only sees the two accepted types.
- Limits: 1,000 parts (413), 8 KiB for the head of a part (400), 70 bytes for a boundary (400).
- The search for the end of a part head starts at the line break before it, so a part without headers is seen and refused. A file field left empty is skipped.
- `Upload.name` is reduced to its last path part without control characters; `content_type` is the client's claim, `detect` reads the first bytes. File contents are copied out of the body.
- Tests: `form_tests.blood`. Example: `examples/guide/upload.blood`.

## packages/core/files.blood 9a2b45166d
Serves static files with ETag, conditional requests and byte ranges.
- Order: path check, open, stat of the open file, If-None-Match (304 without reading), range, read. All from the one descriptor.
- The path is not decoded. Refused as 404: a leading `/`, backslash, NUL, empty segments and any segment that starts with a dot. Symbolic links are followed.
- The ETag comes from metadata (device, inode, length, times), not content. `etag_of` hashes a text and is public.
- Ranges apply only to GET with a matching If-Range. Malformed and multiple ranges are ignored; one past the end is a 416.
- The whole file or range is in memory. `std.path.join` returns an absolute child as it is, so the path check must stay before it.
- Tests: `files_tests.blood`; MemFs records no change time, so ETag changes are tested on the host. Used by `docs/serve.blood`.

## packages/core/session.blood e9c85783fb
Sessions in a store that can be replaced, their cookie, and the CSRF token.
- Ids are 32 lowercase hex characters; `is_session_id` guards every use of the disk. File names and CSRF tokens are separate HMACs of the id.
- A file holds the wall-clock time of saving in nanoseconds, a line break, then the data. It ends 14 days after the last save, and is removed when next loaded.
- `save` fails for a session that does not exist, so a request that runs during a logout does not bring it back. `destroy` succeeds for one, and fails when the store does.
- `load` answers `.None` only for unknown, expired or malformed sessions, and fails when the store does; the `sessions` layer then answers 500.
- Needs `Log`, which has to be provided before it. `bl.auth` has its own sessions and does not use this store.
- Tests: `session_tests.blood`. Example: `examples/guide/sessions.blood`, `examples/tasks/app.blood`.

## packages/core/guards.blood e191584652
Checks that return or fail, called with `?` at the top of a handler.
- `require_csrf` lets GET, HEAD, OPTIONS and QUERY through, and compares in constant time. `Form.require_csrf` (form.blood) is the version for a form field.
- `limit_body` runs after the body was received; the server has its own limit before that.
- Tests: `session_tests.blood` (CSRF), `layers_tests.blood` and `form_tests.blood` (`limit_body`).

## packages/core/cors.blood 935666d5f0
Answers preflight requests and marks responses that other origins may read.
- Belongs outside of `recover` and of login checks: a preflight request never reaches `next`.
- The origin `null` is never allowed, also not with `*`. Credentials are only for listed origins.
- `Vary: origin` is added when origins are listed or credentials are on, also to refused requests.
- Tests: `cors_tests.blood`.

## packages/core/layers.blood 83d70ef02a
The layers `recover`, `trace`, `access_log` and `secure_headers`.
- Order from the outside: trace, access_log, secure_headers, sessions, recover. `recover` is innermost so that the log sees the final status.
- An incoming `x-trace-id` is kept if it has 1 to 64 letters, digits, `-` or `_`; the root span id is `1`.
- `secure_headers` only sets headers that the handler has not set. `random_hex` is also used by session.blood.
- Tests: `layers_tests.blood`.

## packages/core/fail.blood 920392ed57
All failures of a handler, and the response of each.
- `describe` is the only table of statuses and names. `failure_of` in `packages/server/api.blood` maps statuses back, so a new failure belongs in both.
- The JSON body always has `error` and `fields`. `Allow` and `Content-Range` are set here.
- Tests: `fail_tests.blood`.

## packages/core/health.blood 754e10aba0
The states ready, draining and stopped, with their two checks.
- `packages/server/readiness.blood` uses only `HealthState` and `readyz`. Counting requests is for apps, see `examples/guide/operations.blood`.
- Tests: `health_tests.blood`.

## packages/core/live.blood 907f23afd4
The service `Live` for server-sent events, and the responses that stay open for them.
- Only the interface and `Live.Off` are here. The serving side is `packages/server/live.blood`.

## packages/core/span.blood 34c0338db5
Trace spans, written as lines in the log.
- A child id extends its parent's: `1.2.1`. `access_log` uses `req.span()` for the trace id.
- Tests: `span_tests.blood`.

## packages/core/web.blood 8f392cd760
The service `Web`, which an application implements and both servers and tests call.

## packages/core/tsgen.blood b619ad1648
Generates TanStack Query hooks in TypeScript from a list of operations.
- All names and paths are checked before they are written into code; the generated text relies on that instead of escaping.
- GET and QUERY become queries, the rest mutations. The body of a QUERY is the last argument and the last part of the key.
- A mutation invalidates the path before its last parameter. `id` and `*_id` are numbers, unless `Op.texts` has them.
- `RESERVED` and `USED` need a space around every word. A parameter that is in `USED` gets a `$`.
- Tests: `tsgen_tests.blood`. Called for annotated services by `packages/server/api.blood`.

