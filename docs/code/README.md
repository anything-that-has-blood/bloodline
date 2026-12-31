# Notes about the code

What the signatures do not show: what each file is for, what has to hold, and what to watch out for. Read `.index/`
instead of these files: `sh scripts/index.sh` writes it, with these notes and the signatures side by side, one file for
each package. `sh scripts/index.sh hook` lets git do that before each commit; it never stops one.

When a file changed since its note, the script says so. Correct the note, then run `sh scripts/index.sh seen FILE`.

How the packages depend on each other: https://blooddraw.fly.dev/b/sJY-1P_9DaQ88lpkh6nAB5wUX7C8jr00
