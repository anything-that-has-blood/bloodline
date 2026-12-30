title: Static files
lead: Serve a directory with content types, ETags, conditional requests and byte ranges.

`bl.serve_file` serves a file from a directory. It sets the content type and an `ETag`, and supports conditional and range requests.

```blood files
```

The first argument is the directory, relative to the working directory. For an empty path or a path that ends in `/`, the function serves `index.html` from that directory. This documentation is served with it.

> The path is not percent-decoded, so files with spaces or other escaped characters in their name are not found.

## Content Types

The content type is derived from the file extension:

| Kind | Extensions |
|---|---|
| Pages and scripts | `.html`, `.css`, `.js`, `.mjs`, `.json`, `.map`, `.wasm`, `.webmanifest` |
| Images | `.svg`, `.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`, `.avif`, `.ico` |
| Fonts | `.woff2`, `.woff`, `.ttf`, `.otf` |
| Audio and video | `.mp4`, `.webm`, `.mov`, `.mp3`, `.m4a`, `.wav`, `.ogg` |
| Text and documents | `.txt`, `.md`, `.csv`, `.xml`, `.pdf` |
| Archives | `.zip`, `.gz` |

Extensions are not case-sensitive. All other files are sent as `application/octet-stream`. To send another type, replace it with `with_header("content-type", ...)`.

## Caching

Every response has an `ETag` and `Cache-Control: no-cache`. The browser keeps the file and asks each time whether it has changed, by sending the `ETag` in `If-None-Match`. If it has not, the response is a `304` without a body, and the content is not read from disk.

The `ETag` is derived from the metadata of the file, such as its size and modification time. It changes with every write. Servers with separate copies of a file send different values, so a client that switches between them downloads the file again.

### Versioned Files

If the name of a file changes with its content, such as `app.3f9a.js`, browsers can use it without asking. Replace the header:

```blood files-versioned
```

Do this only for such files. Browsers do not notice a new version under the same name until the time is over.

## Range Requests

`GET` requests can ask for a part of the file with `bytes=0-99`, `bytes=100-` or `bytes=-100`, and receive a `206`. Only that part is read from disk:

- If `If-Range` does not match the current `ETag`, the response contains the whole file.
- A range that starts past the end of the file returns a `416`.
- Malformed ranges and requests for multiple ranges are ignored, and the response is a `200` with the whole file.

## Security

Paths that could expose files outside the directory, or hidden files in it, return a `404`:

- Paths with a `..` segment, an empty segment or a backslash, or that start with a slash
- Files and directories whose name starts with a dot, such as `.env`

> Symbolic links are followed, including links to files outside the directory.
