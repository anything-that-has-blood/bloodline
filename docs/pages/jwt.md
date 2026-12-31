title: JSON Web Tokens
lead: Accept tokens that an identity provider or another service signed, without a request to that service.

`bl.jwt` reads the token from the `Authorization: Bearer` header and checks it with Blood's `jwt` package. It needs no database. To create tokens for your own users, use [API tokens](tokens), which can be revoked.

> Blood's cryptography has not been audited. You can [use AWS-LC](database#tls-and-cryptography) instead.

Available from version 0.6.0.

## Installation

`bl.jwt` is a separate package. `jwt` and `crypto` are part of Blood:

```text package.blood
Dep {
    name: "bl.jwt"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.22.0"
        path: "packages/jwt"
    }
    caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio]
}
Dep { name: "jwt", source: .Blood }
Dep { name: "crypto", source: .Blood }
```

## Quick Start

Declare the claims that you need as a struct, and call `bl.jwt.require_as` in the handler:

```blood jwt
```

`bl.jwt.require(req, key, rules)?` returns the standard claims instead, such as `sub` and `exp`.

Provide [`crypto.Unaudited` or AWS-LC](database#tls-and-cryptography) in `main`, and create the key there:

- `jwt.VerifyingKey.ed25519_public(bytes)?` for `EdDSA`, with the 32 bytes of the public key.
- `jwt.VerifyingKey.hs256(secret)?`, `hs384` or `hs512` for a secret that both services know. Every service with this secret can also create tokens.

> `RS256` and `ES256` are not supported, because Blood cannot verify their signatures yet. Many identity providers use `RS256` by default, so check whether yours can sign with `EdDSA`. Keys are not downloaded from a JWKS address either.

## Validation

A request without a valid token fails with a `401`. All of these are checked:

| Part | Requirement |
|---|---|
| Algorithm | the one of your key. A token cannot choose it, so `none` is refused. |
| Signature | made with your key |
| `iss` | equals `issuer` |
| `aud` | equals `audience`, or is a list that contains it |
| `exp` | required, and not in the past |
| `nbf` | not in the future, if present |
| `typ` | equals `kind`, if you set it |

`exp` and `nbf` may differ by `leeway_s`, 30 seconds by default, since the clocks of two servers are never exactly the same.

Set `audience` to a name that only your application has. Otherwise a token that a user gave to another application would also work in yours. If the service signs ID tokens and access tokens with the same key, set `kind`, for example to `.Some("at+jwt")`.

The response does not say what was wrong. To find out during development, call `jwt.verify_claims` directly, which returns the reason.

A token stays valid until `exp`, even after the user logged out or lost a permission. Ask for tokens that expire after a few minutes.
