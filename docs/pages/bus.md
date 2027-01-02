title: Pub/sub
lead: Send messages to every process of an application, through its own database or a transport of your choice.

[Multiple processes](processes) do not share memory, so an event that one of them sends does not reach the others. `bl.bus` delivers it to all of them. By default it uses your PostgreSQL or SQLite database, so no message broker is needed.

Use it for [live updates](live) across processes, or to clear a cache that each process keeps.

## Installation

`bl.bus` is a separate package, available from version 0.12.0. It needs [`bl.db`](database) for its migration, and `http` for live updates:

```text package.blood
Dep {
    name: "bl.bus"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.24.1"
        path: "packages/bus"
    }
    caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio]
}
Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
```

## Live Updates Across Processes

`bl.bus.Live` implements `bl.Live`, so your handlers do not change. Provide it instead of `bl.server.Sender`, and run a receiver next to the server:

```blood bus-serve
```

- `FromPool` is what the receiver thread runs. It provides the database and the [transport](bus#transports), and calls `bl.bus.receive`.
- `bl.bus.Database` carries the messages. It is provided twice, for the receiver thread and for the server.
- `bl.bus.ToLive` passes every message on to the live responses of its process.
- `with_receiver` starts the thread, and stops it when the server ends.

`bl.Live.send` also works in programs without live responses, such as [worker threads](workers) or a [job worker](jobs). Provide `bl.bus.Database` and `bl.bus.Live` there. A receiver is only needed in processes that listen.

With SQLite, share the database between the receiver and the server with [`bl.db.share`](database#sqlite), and provide `bl.db.FromShared(shared)` instead of `sql.pg.Pooled(pool)`.

## Your Own Messages

There are two ways to send a message:

| Function | Needs | When it is sent |
|---|---|---|
| `bl.bus.send` | a transport | immediately. Your transactions have no effect on it |
| `bl.bus.send_on_commit` | `sql.Db` | when your transaction commits, and never if it is rolled back. Only for `bl.bus.Database` |

Use `send_on_commit` if the message is about a change in the database:

```blood bus-send
```

The [hooks](orm-hooks) of `bl.orm` return statements instead of running them. Use `bl.bus.sending(message, at_ms)` there, which returns the statement for a message.

To react to messages, implement `bl.bus.Listener` and provide it instead of `bl.bus.ToLive`:

```blood bus-listener
```

The process that sent a message receives it too, in the same way as all others. `heard` runs on the receiver thread, one message after the other, so a slow listener delays the messages after it.

## Transports

`bl.bus.Transport` is the service that carries messages. Two implementations are included:

| Layer | Reaches | Use |
|---|---|---|
| `bl.bus.Database` | every process with the same database | production |
| `bl.bus.InMemory` | the same process | tests, and applications with a single process |

`InMemory` needs the layer `bl.bus.Queue.Memory`. To run a receiver with it, provide `bl.bus.FromQueue` as the `Receiver`.

To use something else, such as a message broker, implement `bl.bus.Transport` as a layer of your own:

- `send(m)` sends one message to all processes.
- `read()` returns what arrived since the last call, without waiting for more. The first call only marks where to start. After a failure, the next call continues where this one was.
- Failures of your own are `bl.bus.TransportError.Other` with a text. The receiver logs it, and tries again every second.

`receive`, `bl.bus.Live` and your listeners work with every transport. `send_on_commit` and `sending` do not.

## Testing

`bl.bus.deliver` reads once and calls the listener on the same thread, so a test needs no receiver and no waiting:

```blood bus-test
```

## Delivery

This describes `bl.bus.Database`:

- Every process with a running receiver gets each message once, normally within 100 ms.
- Messages are for processes that are running. One that starts later does not receive earlier messages. For work that must not be lost, use a [background job](jobs).
- If the database is unreachable, the receiver tries again every second and then continues where it stopped. Messages are kept for 5 minutes. After a longer interruption, messages can be missing, and the receiver logs a warning.
- Messages arrive in the order in which they were sent. With PostgreSQL, a message from a transaction that commits late can arrive after newer ones. If it commits more than 10 seconds after a newer message was read, it is not delivered. Send messages at the end of long transactions.
- With PostgreSQL, a message whose transaction was open when a receiver started can be missing for this receiver.
- When a message cannot be sent, `bl.bus.send` fails with `bl.bus.TransportError`. `bl.Live.send` logs the error and returns `0`.

## Options

`bl.bus.Options` has one option:

| Option | Default | Description |
|---|---|---|
| `poll_ms` | `100` | how often the receiver reads the transport. A lower value delivers faster, with more queries |

`bl.bus.Database` reads a table instead of using `LISTEN` and `NOTIFY`. This also works through connection poolers such as PgBouncer, has no size limit of 8,000 bytes, and does not lose messages while a connection is interrupted.

## Limitations

- `bl.Live.listeners`, and the number that `bl.Live.send` returns, only count the clients of the same process. A [limit per client](live#limiting-connections-per-client) applies per process.
- With `bl.bus.Database`, every message is written to the database. Do not use it for thousands of messages per second.
