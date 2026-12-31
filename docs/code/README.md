# Notes about the code

What the signatures do not show: what each file is for, what has to hold, and what to watch out for. Read `.index/`
instead of these files: `sh scripts/index.sh` writes it, with these notes and the signatures side by side, one file for
each package. `sh scripts/index.sh hook` lets git do that before each commit; it never stops one.

When a file changed since its note, the script says so. Correct the note, then run `sh scripts/index.sh seen FILE`.

How the packages depend on each other: https://blooddraw.fly.dev/b/sJY-1P_9DaQ88lpkh6nAB5wUX7C8jr00

### Documentation

Build the documentation and serve it at `http://127.0.0.1:8090`:

```sh
blood build docsite.main -o bin/docsite && bin/docsite
blood build docs.main -o bin/docs && bin/docs
```

### Coverage

CI measures which lines the tests run, with [Bloodwork](https://github.com/gothammm/bloodwork), and fails below 90%. To see the missed lines, build it as its README shows, and run it with the arguments in `.github/workflows/check.yml`, without `--fail-under` and `--badge`.
