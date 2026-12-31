title: Forms and Uploads
lead: Read HTML forms, accept files from them, and handle request bodies that are not text.

`req.form()` reads the body of a `<form>`, or of a `FormData` object from JavaScript, with or without files.

Available from version 0.6.0.

## Quick Start

This application accepts a photo, stores it and serves it:

```blood upload-app
```

The server accepts bodies up to 1 MiB unless you configure a higher limit, so raise it for the path of the upload with a [`bl.server.RouteLimit`](operations#limits-per-route):

```blood upload-serve
```

`max_response` is the corresponding limit for responses of [worker threads](workers), and defaults to 16 MiB.

## Fields and Files

`req.form()?` accepts `multipart/form-data` and `application/x-www-form-urlencoded`. It fails with a `415` for other types, and with a `400` if the body is malformed.

- `form.field(name)` returns the first value with this name as an `Option<str>`. `form.fields` contains all of them, including repeated names.
- `form.file(name)?` returns the first file of this field, or fails with a `422` that names the field. `form.files` contains all files, for `<input type="file" multiple>`.

A file is a `bl.Upload`:

| Field | Description |
|---|---|
| `field` | name of the form field |
| `name` | file name on the user's machine, without directories and control characters |
| `content_type` | type that the client sent, `application/octet-stream` if it sent none |
| `data` | the content, as `Vec<u8>` |

`file.detect()` returns the type that the first bytes indicate: `image/png`, `image/jpeg`, `image/gif`, `image/webp`, `application/pdf`, or `""` for anything else.

## Validation

The client controls the name, the type and the content of a file. If you serve uploaded files from the origin of your application, an HTML or SVG file can run scripts with the session of whoever opens it.

- Accept only the types that you need, and compare them with `file.detect()` instead of `content_type`.
- Store files under a name of your own, with an extension that matches the detected type.
- Keep `secure_headers` in the stack. Its `x-content-type-options: nosniff` prevents browsers from guessing another type.
- Serve files of other types from a separate domain, or with the header `content-disposition: attachment`.

> `detect` only looks at the first bytes. It does not verify that the rest of the file is valid.

## CSRF Protection

A form without JavaScript cannot send the header that [`bl.require_csrf`](sessions#csrf-protection) expects. Put the token in a hidden field, and check it with `form.require_csrf`:

```text
<input type="hidden" name="csrf_token" value="...">

let form = req.form()?
form.require_csrf(req)?
```

## Other Binary Bodies

A client can also send a file as the whole body, for example with `fetch(url, { method: "PUT", body: file })`. `req.bytes()` returns the body as bytes, whether it is text or not.

If the body is not valid UTF-8, `req.data` contains it and `req.body` is empty. Bodies whose content type indicates text, such as JSON, are [rejected](operations#invalid-utf-8) in that case.

## Testing

A test can send a form as text. `std.sys.MemFs` replaces the disk:

```blood upload-test
```

## Limits

- A [`RouteLimit`](operations#limits-per-route) applies to the whole body, which is a little larger than the files in it. A larger body is refused before it is received.
- With `serve`, whose limit is fixed, `bl.limit_body(req, bytes)?` sets a lower one in a handler. It runs after the body was received.
- A form can have at most 1,000 parts.
- The whole body is kept in memory, and `form()` copies the files. The layers `bl.trace` and `bl.sessions` and `Router.resolve` each copy the request as well. Plan with about six times the size of the uploads that run at the same time, or respond to uploads before these layers. For files of more than about 100 MB, let the browser upload to an object storage such as S3 directly.
