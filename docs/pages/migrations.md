title: Migrations
lead: Change the tables of PostgreSQL and SQLite with numbered SQL files. Each one runs once, and the database records what ran, when, and with which checksum.

Migrations work as in [Flyway](https://documentation.red-gate.com/flyway): SQL files in a folder, a version in the name of each file, and a table with the history. The packages of Bloodline bring their own migrations, which run together with yours.

## Installation

`bl.migrate` reads the files and adds the command `migrate` to your application. It needs [`bl.db`](database#installation), which runs the migrations:

```text package.blood
Dep {
    name: "bl.migrate"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.24.1"
        path: "packages/migrate"
    }
    caps: [.Clock, .Fs, .Net, .Scheduler, .Stdio]
}
```

## Quick Start

Create the folder `migrations` with one file:

```text migrations/V1__create_notes.sql
CREATE TABLE notes (
    id BIGINT PRIMARY KEY,
    body TEXT NOT NULL
);
```

Read the folder, and call `bl.migrate.command` in `main` before the server starts. `notes` is the [owner](migrations#owners) of these migrations:

```blood migrations-command
```

Apply the migrations, then start the application:

```text
$ ./notes migrate
applied  notes 1  create notes
1 migration applied
$ ./notes
```

To change the tables later, add a file with a higher version, such as `V2__add_tags.sql`. Do not edit a file that was applied.

Without the command, call `bl.db.migrate(sets)` in place of `bl.db.validate(sets)`. The application then applies its migrations each time it starts, which is safe with several [processes](processes).

## File Names

| File | Effect |
|---|---|
| `V2__add_tags.sql` | The migration with version 2. It runs once. |
| `U2__add_tags.sql` | [Undoes](migrations#undoing-migrations) version 2. Optional. |
| `R__notes_view.sql` | A [repeatable migration](migrations#repeatable-migrations). It runs again each time the file changes. |
| `V2__add_tags.postgres.sql` | Only for PostgreSQL. |
| `V2__add_tags.sqlite.sql` | Only for SQLite. |

- A version is a whole number above 0, such as `1`, `001` or `20261229`. Two underscores follow it.
- The ending for a database works for all three kinds of files.
- The files are read when the program runs, relative to the working directory. Deploy the folder together with the program, or [compile it in](migrations#compiling-the-files-in).
- A `.sql` file with another name, or a version that occurs twice, fails with a `bl.migrate.FolderError`. Other files are ignored.
- The names used before version 0.18, `001_create_notes.sql` and `001_create_notes.down.sql`, keep working.

## Commands

| Command | Effect |
|---|---|
| `migrate` | Applies all pending migrations. |
| `migrate info` | Lists all migrations and their state. Changes nothing. |
| `migrate validate` | Fails unless all migrations are applied and unchanged. Changes nothing. |
| `migrate undo <owner> <version>` | Undoes the migrations of an owner that come after this version, or all of them with `0`. |
| `migrate baseline <owner> <version>` | Records the migrations of an owner up to this version as applied, without running them. |
| `migrate repair` | Accepts the current SQL of migrations that were changed after they were applied. |

Each command is also a function of `bl.db`, such as `bl.db.info(sets)` and `bl.db.undo(sets, "notes", 1)`.

```text
$ ./notes migrate info
applied  notes 1  create notes  2026-12-29T10:15:02Z  by notes_owner  12 ms
pending  notes 2  add tags
```

| State | Meaning |
|---|---|
| `applied` | The migration is in the database. |
| `pending` | `migrate` will apply it. |
| `changed` | It was applied with different SQL. `migrate` fails. |
| `unknown` | It was applied, but the application does not know it, for example after you went back to an older version. |

If a command fails, it writes the reason to standard error, and the program exits with an error.

## The History Table

`migrate` creates the table `bl_migrations` in your database, with one row for each applied migration:

| Column | Content |
|---|---|
| `owner` | The application or package that the migration belongs to. |
| `version` | The version, or `0` for a repeatable migration. |
| `name` | The name from the file. |
| `checksum` | The SHA-256 checksum of the SQL. |
| `applied_by` | The user of the database. Empty on SQLite. |
| `applied_at` | The time, in milliseconds since 1970. |
| `duration_ms` | How long the SQL took. Empty after `baseline`. |

The last three columns are empty for migrations that were applied before version 0.18.

## A Separate Database User

On PostgreSQL, let one user own the tables, and run the application as another user that can only read and write rows. A flaw in the application then cannot change or drop a table.

Create both users once, with the database:

```text
CREATE ROLE notes_owner LOGIN PASSWORD '...';
CREATE ROLE notes_app LOGIN PASSWORD '...';
CREATE DATABASE notes OWNER notes_owner;
```

Connect to the new database as the same administrator, and let only `notes_owner` create tables. Up to PostgreSQL 14, every user can by default:

```text
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT CREATE ON SCHEMA public TO notes_owner;
```

Then connect as `notes_owner`, and give `notes_app` access to the tables that the migrations will create:

```text
ALTER DEFAULT PRIVILEGES GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO notes_app;
ALTER DEFAULT PRIVILEGES GRANT USAGE ON SEQUENCES TO notes_app;
```

Choose the URL by the command, and open the pool with it:

```blood migrations-user
```

Set `MIGRATION_DATABASE_URL` only where you run `./notes migrate`, for example in the deployment job. `bl.db.validate` needs no more than the rights of `notes_app`.

## SQL For Each Database

Bloodline does not translate SQL. Where the databases differ, such as for generated ids, write two files:

```text
migrations/
  V1__create_notes.sql
  V2__create_pages.postgres.sql
  V2__create_pages.sqlite.sql
```

With only one of the two, the migration fails on the other database. In code, `up` states which database the SQL is for:

| `up` | PostgreSQL | SQLite |
|---|---|---|
| `.Both(sql)` | runs `sql` | runs `sql` |
| `.Each { postgres, sqlite }` | runs `postgres` | runs `sqlite` |
| `.Postgres(sql)` | runs `sql` | fails |
| `.Sqlite(sql)` | fails | runs `sql` |

```blood migrations-each
```

## Undoing Migrations

Put the SQL that undoes a migration in a file that starts with `U`:

```text migrations/U2__add_tags.sql
DROP TABLE tags;
```

`./notes migrate undo notes 1` undoes the migrations of the owner `notes` that come after version 1, the last one first.

- If one of them has no such file, the command fails and nothing is undone.
- It usually deletes data. In production, a new migration that corrects the schema is often the better choice.
- The packages of Bloodline cannot be undone, because it would delete accounts and jobs.

## Repeatable Migrations

A file that starts with `R` has no version. It runs when it is new, and again each time its content changes. Use it for views and functions, so that their current definition is in one place:

```text migrations/R__notes_view.sql
DROP VIEW IF EXISTS long_notes;
CREATE VIEW long_notes AS SELECT id FROM notes WHERE length(body) > 1000;
```

- Write it so that it can run again, with `DROP ... IF EXISTS` or `CREATE OR REPLACE`.
- Repeatable migrations run after all migrations with a version, in the order of their names.
- They cannot be undone. To remove a view, delete the file and drop the view in a new migration.

## Migrations Without A Transaction

PostgreSQL refuses some statements in a transaction, such as `CREATE INDEX CONCURRENTLY`, which builds an index while the table stays writable. Make `-- no transaction` the first line of all files of such a migration:

```text migrations/V3__index_notes.postgres.sql
-- no transaction
DROP INDEX CONCURRENTLY IF EXISTS notes_body;
CREATE INDEX CONCURRENTLY notes_body ON notes (body);
```

In code, set `transaction: false`, which applies to `up` and `down`:

```blood migrations-alone
```

- If the process or the database stops in the middle, the migration runs again from its first statement. Write it so that this works, as above: PostgreSQL leaves an invalid index behind when it fails, so drop it first.
- It ends the transaction of the migrations before it. If it fails, they stay applied.
- On PostgreSQL, it needs two connections of the pool: one holds the lock, the other one runs the SQL.

## Existing Databases

If the tables exist already, but were not created by these migrations, write the files for them and record them as applied:

```text
$ ./notes migrate baseline notes 3
recorded  notes 1  create notes
recorded  notes 2  add tags
recorded  notes 3  index notes
3 migrations recorded
```

`migrate` then continues with version 4. On an empty database, it runs all of them.

For a database that was set up with `sql.migrate`, use the owner `schema`. Its history is copied from the table `schema_migrations`.

## Owners

Each owner has its own version numbers, so your version 1 does not collide with version 1 of a package. An owner has 1 to 40 lowercase letters and underscores. `bl` is reserved.

A package that needs tables returns its own migrations. Pass them together with yours:

```blood migrations-packages
```

| Package | Migrations | Owner |
|---|---|---|
| [`bl.auth`](login) | `bl.auth.migrations()` | `bl_auth` |
| [`bl.jobs`](jobs) | `bl.jobs.migrations()` | `bl_jobs` |
| [`bl.idempotency`](idempotency) | `bl.idempotency.migrations()` | `bl_idempotency` |
| [`bl.bus`](bus) | `bl.bus.migrations()` | `bl_bus` |

Their SQL is part of the program, so there are no files to copy.

## Compiling The Files In

`bl.migrate.embed` turns the folder into Blood code, so that you can deploy a single program. Write the code with a small program, and run it after each change:

```blood migrations-embed
```

Commit the result, and use `notes.embedded.migrations()` in place of `bl.migrate.folder`. The checksums are the same, so you can switch at any time. If a file could be forgotten, let a test compare the two:

```text
assert bl.migrate.folder("notes", "migrations")? == notes.embedded.migrations()
```

## Migrations In Code

A package, or an application with few tables, can write its migrations in Blood. This needs only `bl.db`:

```blood database-migrations
```

`down` is the SQL that undoes a migration:

```blood migrations-down
```

Repeatable migrations are in the field `repeatable` of `bl.db.Migrations`:

```blood migrations-repeatable
```

## Guarantees

- All pending migrations run in one transaction. If one fails, none of them are applied. Only a migration [without a transaction](migrations#migrations-without-a-transaction) divides it.
- Several processes can call `migrate` at the same time. One of them runs the migrations while the others wait.
- A migration in a transaction runs once. `migrate` fails if its SQL differs from the recorded checksum.
- The SQL of all pending migrations is checked before the first one runs. A migration cannot contain `BEGIN`, `COMMIT` or another statement that ends the transaction.

## Errors

The functions of `bl.db` fail with a `bl.db.MigrationError`. Its text names the owner, the migration and the line:

```text
migration 2 of notes (add tags) failed in line 3: Error.ForeignKeyViolation
```

An error that leaves `main` is only printed as its type, so log its text first, as in the example above.

| Error | Cause |
|---|---|
| `.Failed` | The database refused a statement. Contains its line and the `sql.Error`. |
| `.Invalid` | The SQL cannot run as a migration, for example because it contains `COMMIT` or a quote that does not end. |
| `.Changed` | The SQL differs from what was applied. Undo the change, and add a new migration. If the change has no effect, such as a comment, use `repair`. |
| `.Late` | The migration is new, but a higher version is applied already. Give it a higher version. |
| `.NoSql` | The migration has no SQL for this database. |
| `.NoDown` | Only from `undo`: nothing undoes the migration, or your list does not contain it. |
| `.Pending` | Only from `validate`: the migration is not applied. |
| `.Unordered`, `.Owner` | The versions do not grow, or an owner is invalid, occurs twice, or is not in the list. |
| `.Unsupported` | The database is neither PostgreSQL nor SQLite. |
| `.Database` | The connection failed, or the database was busy. |

## Testing

Apply the same migrations to an SQLite database in memory at the start of a test:

```blood database-test
```

A migration with a file for each database runs its SQLite version there. Test the PostgreSQL version against a PostgreSQL server.

## Limitations

- Versions are whole numbers. Flyway's `V1.1__name.sql` is refused.
- An older version of the application starts with a database that has newer migrations. `validate` refuses it if a repeatable migration has changed since, because its own version is no longer applied.
- On PostgreSQL, a migration locks the tables it changes until the transaction ends. Change large tables in small steps.
- On SQLite, foreign keys stay enforced during a migration. If you rebuild a table that others reference, `DROP TABLE` deletes or refuses the rows that refer to it. Mark the migration as one [without a transaction](migrations#migrations-without-a-transaction), and switch `PRAGMA foreign_keys` off and on in it.
- On SQLite, nothing stops two processes from running the same migration without a transaction at the same time.
