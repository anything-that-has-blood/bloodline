title: Caching
lead: Keep the results of slow queries and calls in memory for a limited time.

`bl.cache` is a key-value store in the memory of the process. Values expire, the memory is limited, and a value that many requests need at the same time is only loaded once.

Use it for results that your code computes. Static files do not need it: [`bl.serve_file`](files) sends an `ETag`, and browsers keep their own copy.

## Installation

`bl.cache` is a separate package, available from version 0.15.0:

```text package.blood
Dep {
    name: "bl.cache"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.22.0"
        path: "packages/cache"
    }
    caps: [.Clock, .Random]
}
```

Provide `bl.cache.Memory(bl.cache.Options {})` once in `main`, around the server, so that all requests share it. Creating it reads random bytes from the system, which can fail, so `main` needs `fails { std.sys.IoError }`.

## Quick Start

`get_or` returns the stored value. If there is none, it runs the block and keeps the result, here for 60 seconds. The block reads the prices with [`bl.orm`](orm), but any code can be in it:

```blood cache-get
```

The type of the value must implement `std.Json`. If the block fails, `get_or` fails with the same error, and nothing is kept.

> Every request with the same key gets the same value. If a value belongs to a user, put the id of the user into the key, such as `"orders:${user.id}"`.

## Removing Values

Call `forget` when the data has changed, after the transaction has committed:

```blood cache-forget
```

`bl.cache.clear()` removes all values.

### Multiple Processes

Each of [multiple processes](processes) has its own cache, and `forget` only affects its own process. To remove a value everywhere, send a message with [`bl.bus`](bus) and call `forget` in its listener:

```blood cache-bus
```

Until the message arrives, normally within 100 ms, a process can still return the old value. If a process misses the message, for example because it lost the database for several minutes, the value stays until it expires. Choose a time that is acceptable for that case.

## Concurrent Requests

- When several threads need a missing value at the same time, one of them loads it. The others wait for the result.
- If that load fails, one of the waiting threads tries it again.
- If a load takes longer than `wait_ms`, one of the waiting threads loads the value itself.
- If `forget` is called during a load, the result of the load is not kept, because it can be out of date. A request that asks after `forget` never gets the old value.

Do not call `get_or` with the same key inside of its own block. It would wait for itself.

## Options

| Option | Default | Description |
|---|---|---|
| `max_bytes` | 64 MiB | the memory for keys and values. When it is full, the values that were not used for the longest time are removed |
| `wait_ms` | `10_000` | how long other threads wait for a load before one of them takes over |

A value that is larger than `max_bytes` is returned, but not kept.

## Testing

Provide `bl.cache.Off` to run every block, or `bl.cache.Memory` to test the cache as well.

## Your Own Store

`bl.cache.Cache` is a service. To keep values somewhere else, implement it as a layer. `get_or` and `forget` work with it.
