title: Logging
lead: Write log lines with a level, choose the least level for each environment, and collect everything in one place.

`bl.Log` is the log of an application. The access log, the server and the packages of Bloodline write to it, and so does your own code. A line has one of five levels, and is one line of text.

Levels are available from version 0.8.0.

## Quick Start

Declare `bl.Log` in `needs`, and write to it:

```blood log-app
```

In `main`, provide where the lines go, and the least level:

```blood log-serve
```

```text
$ LOG_LEVEL=debug ./app
DEBUG import: 3 lines
WARN import: skipped 1 empty lines
POST /import -> 200
```

## Levels

| Level | Function | Use |
|---|---|---|
| `Trace` | `bl.Log.write(.Trace, text)` | every step, for a short time |
| `Debug` | `bl.Log.debug(text)` | details that help to find a mistake |
| `Info` | `bl.Log.line(text)` | something that is as expected |
| `Warn` | `bl.Log.warn(text)` | something to look at, although the work was done |
| `Error` | `bl.Log.error(text)` | a failure |

Bloodline itself uses them as follows:

- The [access log](layers#access-log) writes a response with status `500` or higher as `Error`, and every other as `Info`. A `404` or a `401` is a mistake of the client, not of your application.
- Failed logins caused by a provider, data that [`bl.otel`](tracing) could not send, and the [query diagnostics](diagnostics) are `Warn`.

The level is written in front of the text. Lines with the level `Info` have none, so an access log looks the same as without levels.

## Choosing the Least Level

`bl.Log.AtLeast(level)` wraps the log that is provided before it, and drops everything below `level`. `bl.Log.level(name)` reads a level from a setting, and returns `None` for an unknown name. With `warn`, the access log only contains failures.

Without `AtLeast`, every line is written, including `Debug`.

## Destinations

- `bl.Log.Stderr` writes to standard error, where your service manager can collect it.
- `bl.Log.File` appends to `bloodline.log` in the working directory.
- `bl.Log.Off` discards everything.
- [`bl.otel.Logs`](tracing#logs) also sends the lines to a collector, with their level and their trace.

For another destination, implement the only function of the service, `write`:

```text
pub layer Mine: bl.Log needs { std.sys.Stdio } {
    fn write(level: std.log.Level, text: str) { ... }
}
```

The order in `provide` matters. `AtLeast` applies to all destinations that come before it:

```text
provide { bl.Log.Stderr, bl.otel.Logs(telemetry), bl.Log.AtLeast(.Info), App } { ... }
```

## Packages That Use std.Log

Blood has a log service of its own, `std.Log`, which discards everything by default. [`bl.db.Watch`](diagnostics) and packages that do not know Bloodline write to it. `bl.Log.Standard` passes these lines on to `bl.Log`, with their level and their fields:

```text
WARN bl.db: slow statement request="GET /notes" elapsed_ms=302 sql="SELECT id, body FROM notes ORDER BY id LIMIT 50"
```

Provide it after the layers of `bl.Log`. Spans of `std.Log` are not passed on.

## Worker Threads

All [worker threads](workers) can share one log. Provide it in `main`, and declare `bl.Log` in the `needs` of your `Worker` layer.

## Behavior

- Each call writes exactly one line. Line breaks are replaced with spaces, so that user input cannot forge log entries.
- If writing fails, the request continues without an error.
- Lines are written as they are. Do not log secrets, tokens or passwords.

## Testing

Provide `bl.Log.File` with a disk in memory, and read the file:

```blood log-test
```

To discard the lines, provide `bl.Log.Off`.
