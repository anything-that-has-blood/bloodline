title: Pub/sub
lead: Send messages to every process of an application, through its own database.

[Multiple processes](processes) do not share memory, so an event that one of them sends does not reach the others. `bl.bus` delivers it to all of them. It uses your PostgreSQL or SQLite database, and no message broker is needed.

Use it for [live updates](live) across processes, or to clear a cache that each process keeps.

## Installation

`bl.bus` is a separate package, available from version 0.12.0. It needs [`bl.db`](database) for its migration:

```text package.blood
Dep {
    name: "bl.bus"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.13.0"
        path: "packages/bus"
    }
    caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio]
}
```

## Live Updates Across Processes

`bl.bus.Live` implements `bl.Live`, so your handlers do not change. Provide it instead of `bl.server.Sender`, and run a receiver next to the server:

```blood bus-serve
```

- `FromPool` is what the receiver thread runs. It provides the database and calls `bl.bus.receive`.
- `bl.bus.ToLive` passes every message on to the live responses of its process.
- `with_receiver` starts the thread, and stops it when the server ends.

`bl.Live.send` also works in programs without live responses, such as [worker threads](workers) or a [job worker](jobs). Provide `bl.bus.Live` there. A receiver is only needed in processes that listen.

With SQLite, share the database between the receiver and the server with [`bl.db.share`](database#sqlite), and provide `bl.db.FromShared(shared)` instead of `sql.pg.Pooled(pool)`.

## Your Own Messages

Send a message with `bl.bus.send`. In a transaction, it is delivered when the transaction commits, and never if it is rolled back:

```blood bus-send
```

To react to messages, implement `bl.bus.Listener` and provide it instead of `bl.bus.ToLive`:

```blood bus-listener
```

The process that sent a message receives it too, in the same way as all others. `heard` runs on the receiver thread, one message after the other, so a slow listener delays the messages after it.

## Delivery

- Every process with a running receiver gets each message once, normally within 100 ms.
- Messages are for processes that are running. One that starts later does not receive earlier messages. For work that must not be lost, use a [background job](jobs).
- If the database is unreachable, the receiver tries again every second and then continues where it stopped. Messages are kept for 5 minutes. After a longer interruption, messages can be missing, and the receiver logs a warning.
- Messages arrive in the order in which they were sent. With PostgreSQL, a message from a transaction that commits late can arrive after newer ones. If it commits more than 10 seconds after a newer message was read, it is not delivered. Send messages at the end of long transactions.
- When a message cannot be sent, `bl.bus.send` fails with `sql.Error`. `bl.Live.send` logs the error and returns `0`.

## Options

`bl.bus.Options` has one option:

| Option | Default | Description |
|---|---|---|
| `poll_ms` | `100` | how often the receiver reads the table. A lower value delivers faster, with more queries |

`bl.bus` reads a table instead of using `LISTEN` and `NOTIFY`. This also works through connection poolers such as PgBouncer, has no size limit of 8,000 bytes, and does not lose messages while a connection is interrupted.

## Limitations

- `bl.Live.listeners`, and the number that `bl.Live.send` returns, only count the clients of the same process. A [limit per client](live#limiting-connections-per-client) applies per process.
- Every message is written to the database. Do not use it for thousands of messages per second.
