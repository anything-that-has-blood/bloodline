title: API Tokens
lead: Let scripts and other programs call your application for a user, with tokens that you create, limit and revoke.

API tokens are part of [`bl.auth`](login). A user creates one in your application, and a program sends it with each request:

```text
curl -H "Authorization: Bearer bl_..." https://example.com/tasks
```

For tokens that another service signs, use [JSON Web Tokens](jwt).

Available from version 0.6.0.

## Quick Start

`bl.auth.create_token` creates a token, and `bl.auth.require_scope` accepts it:

```blood tokens
```

The response of `POST /tokens` is the only time that the token is available. The database contains a hash of it, so show it to the user once.

The table is created by `bl.auth.migrations()`. If you are upgrading an application, run your migrations before you start the new version.

## Scopes

A scope is a name that you choose, such as `tasks:read`, with letters, digits and `.`, `:`, `_` or `-`. A token has one or more scopes, and `require_scope` compares the whole name: `tasks` does not include `tasks:read`.

`bl.auth.require_scope(req, scope)?` returns the user that the token belongs to:

| Request | Result |
|---|---|
| Token with the scope | the user |
| Token without the scope | `403` |
| Unknown, expired or revoked token | `401` |
| Session, without a token | the user. Requests that change state also need the [CSRF token](sessions#csrf-protection). |
| Neither | `401` |

A session has no scopes, because the user can do everything that their account allows.

> Only routes that call `require_scope` accept tokens. `bl.auth.require_user` and `bl.auth.require_role` never do, so a route is not open to programs unless you decide so.

A token has the current role of its user. If a scope is for administrators, compare `user.role` after `require_scope`.

## Managing Tokens

- `bl.auth.create_token(user.id, name, scopes, days)?` returns the `id` and the `token`. It expires after `days`, at most 3650.
- `bl.auth.tokens(user.id)?` lists the tokens that have not expired, with `name`, `scopes`, `created_s`, `expires_s` and `seen_s`. `seen_s` is the last use, updated once per hour, or `0`.
- `bl.auth.revoke_token(user.id, id)?` ends one, and fails with a `404` if it does not belong to the user.
- `bl.auth.revoke_tokens(user.id)?` ends all of them.

`bl.auth.delete_user` also deletes the tokens. Logging out does not end them, not even with `everywhere=1`.

## Security

- A token has 256 bits of randomness, and only its SHA-256 hash is stored.
- Every token starts with `bl_`, so that secret scanners can find one that was published by mistake.
- Tokens are only read from the `Authorization` header, never from the URL, which ends up in logs.
- Requests with a token need no CSRF token, because browsers do not add this header to requests of other sites.
- Use [rate limits](ratelimit) with `user.id` as the key to limit a program that sends too many requests.
