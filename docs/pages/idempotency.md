title: Idempotency keys
lead: Run a request once, however often the client repeats it, and return the same response each time.

If the connection breaks after a client sent `POST /payments`, the client does not know whether the payment was made. With an idempotency key, it can repeat the request safely: the server recognizes the key and returns the response of the first request instead of paying again.

`bl.idempotency` stores the keys and responses in your PostgreSQL or SQLite database, so they are shared by all threads and [processes](processes), and survive a restart.

## Installation

`bl.idempotency` is a separate package, available from version 0.11.0. It needs [`bl.db`](database) for its migration:

```text package.blood
Dep {
    name: "bl.idempotency"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.21.0"
        path: "packages/idempotency"
    }
    caps: [.Clock, .Fs, .Net, .Random, .Scheduler, .Stdio]
}
```

Add its table to your [migrations](migrations):

```text
bl.db.migrate([bl.idempotency.migrations(), tables()])?
```

## Quick Start

Wrap a handler in `bl.idempotency.once`. This one adds a row with [`bl.orm`](orm):

```blood idempotency
```

The client generates a random key for each operation, such as a UUID, and sends the same key when it repeats the request:

```bash
curl http://localhost:8080/payments \
  -H 'Idempotency-Key: 8e03978e-40d5-43e8-bc93-6894a57f9324' \
  -d '{"to":"bob","cents":500}'
```

The second argument separates the keys of different users. Always pass the id of the authenticated user or tenant, and authenticate before you call `once`. Otherwise a client that knows the key of someone else receives their response.

## Responses

| Request | Response |
|---|---|
| The key is new | the response of the handler |
| The key was used before, for the same request | the stored response, with the header `Idempotent-Replayed: true` |
| The first request with the key is still running | `409` with `Retry-After: 1` |
| The key was used for a different method, path, query or body | `422` |
| The key is longer than 255 bytes, or missing although `required` is set | `400` |
| The database does not respond | `503`, and the handler does not run |

- `GET`, `HEAD`, `OPTIONS` and `QUERY` requests always run, because they do not change anything.
- A response with status `500` or higher, or `429`, is not stored. The client can repeat the request with the same key, and the handler runs again. Use a [transaction](database) in the handler, so that a failed attempt leaves nothing behind.
- All other responses are stored, including `4xx`. To correct a rejected request, the client has to use a new key.
- `Set-Cookie` headers are not stored. [Live](live) and [deferred](later) responses are not stored either.

## Options

| Option | Default | Description |
|---|---|---|
| `required` | `false` | reject requests without a key. By default, they run normally |
| `keep_ms` | 24 hours | how long a response is kept. After that, the key counts as new |
| `lease_ms` | 5 minutes | how long a key is reserved for a running request. If the process terminates, the request can run again after this time |

> `lease_ms` must be longer than the longest request, including its waits. If a handler is still running when the lease ends, a repeated request starts it a second time.

## Request Timeouts

After a [request timeout](workers#request-timeouts), the client receives a `503` while the handler is still running. When the client repeats the request with the same key, it receives a `409` until the handler has returned, and then its response. Without a key, the operation would run twice.

## Expired Responses

Expired responses remain in the table until you delete them. Call `bl.idempotency.delete_expired()` regularly, for example in a [recurring job](jobs). It returns the number of deleted rows.

## Testing

Use `sql.sqlite.Memory`:

```blood idempotency-test
```

## Limitations

- The key and the changes of your handler are stored separately. If the process terminates after the handler has committed its changes, but before the response is stored, a repeated request runs the handler again after `lease_ms`. The same applies if the database fails when the response is stored, which is logged. If your handler calls another service, such as a payment provider, pass the key on to it.
- Responses are stored in plain text. Do not use `once` for routes whose response contains secrets, such as new access tokens.
