title: Request profiling
lead: Record a single request with a header, and see in a flame graph which functions took the time.

`bl.profile` samples the call stack of one request about every 0.25 ms, while the server keeps serving the others. The recording shows time on the clock, so a function that waits for a database is as visible as one that computes. The viewer is part of the package, and recordings also open in [speedscope](https://www.speedscope.app).

Available from version 0.6.0.

## Installation

`bl.profile` is a separate package. It calls functions of the operating system, which Blood only allows for packages that your application names:

```text package.blood
Dep {
    name: "bl.profile"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.20.0"
        path: "packages/profile"
    }
    caps: [.Clock, .Fs, .Random, .Scheduler, .Stdio]
    allow_ffi: true
    allow_callbacks: ["bl_profile_on_signal", "bl_profile_sample"]
}
```

## Quick Start

Wrap your handler in `bl.profile.requests`. Only what runs inside is recorded, so make it the outermost call:

```blood profile-app
```

Provide `bl.profile.System` and `bl.profile.Live` in `main`:

```blood profile-serve
```

Build with `--symbols`, which keeps the names of functions in the program:

```text
blood build app.main --release --symbols
```

Then send a request with the key in the header `x-bl-profile`. The response has the id of the recording in the same header:

```text
$ curl -s -o /dev/null -D - -H "x-bl-profile: $PROFILE_KEY" http://127.0.0.1:8080/report
HTTP/1.1 200 OK
x-bl-profile: 1798375263424-3f27cc08
```

## The Viewer

Open `/_profile` on your server and enter the key. The page lists the recordings, and can record a `GET` request itself, with the cookies of your browser.

| View | Shows |
|---|---|
| Time order | the calls as they happened, from left to right |
| Merged | the calls with the same callers added up, the longest first |
| Functions | a table with the time in each function (self), and with what it called (total) |

**Only app code** hides the functions of Blood, Bloodline and the system, and adds their time to the function of yours that called them.

## Access from Scripts and Agents

The recordings are JSON in the [file format of speedscope](https://github.com/jlfwong/speedscope/wiki/Importing-from-custom-sources). Both routes need the key in the header `x-bl-profile`, and respond with a `401` without it:

| Route | Response |
|---|---|
| `GET /_profile/list` | id, name, status, duration and time of each recording, the newest first |
| `GET /_profile/<id>.json` | the recording |

## Options

Set the options in `bl.profile.Options`, the argument of `Live`:

| Option | Default | Effect |
|---|---|---|
| `key` | none | Who sends it can record and read. At least 16 characters. Without a key, nothing is recorded and `/_profile` responds with a `404`. |
| `directory` | `"profiles"` | Where the recordings are stored, one file for each. Exclude it from version control. |
| `keep` | `50` | The number of recordings to keep. The oldest are deleted. |
| `interval_us` | `250` | The time between two samples, in microseconds. |
| `samples` | `20_000` | The most samples in one recording. The request continues without being recorded after that. |

## Use in Production

A request without the right key is not slowed down, apart from the comparison of the key. The recorded request takes slightly longer, because its thread stops for each sample, and one more write to `directory` before it responds.

- Treat the key like a password: generate it, for example with `openssl rand -hex 32`, keep it in the [settings](settings), and send it over HTTPS only.
- A recording contains the names of functions, the method and the path. It contains no query strings, headers, bodies or values of variables.
- A path can contain an id or a token of your application, and it is part of the recording.

## Testing

Provide `bl.profile.Off`, which records nothing.

## Limitations

- One request at a time is recorded in each process. Others that ask in the meantime are served without a recording, and have `x-bl-profile: busy` in the response. `failed` means that no recording could be stored.
- Only the thread of the request is recorded. Work that it gives to other threads with `fork` appears as waiting.
- The compiler merges and copies functions, so some do not appear, and others only have a number, such as `(closure 09b9a5)`.
- Stacks deeper than 512 calls or 256 KiB lose their outermost calls.
- On Linux, a sample interrupts system calls with the signal `SIGPROF`. The clients of Blood for HTTP and PostgreSQL continue afterwards. If your own code calls `std.sys.Poll.wait`, it can return `0` before the timeout, as with every other signal.
- Linux and macOS are supported, on ARM. On x86-64, only Linux is.
