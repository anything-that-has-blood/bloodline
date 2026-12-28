title: Migrations
lead: Apply the schema migrations of your application and of the packages it uses, to PostgreSQL and SQLite, each under its own version numbers.

`bl.db.migrate` applies every pending migration to the `sql.Db` it is given, and records the applied versions in the database. It is part of `bl.db`, see [Installation](database#installation). Migrations are SQL, written in your code or in [files](migrations#sql-files).

## Quick Start

Return the migrations of your application as a `bl.db.Migrations`, with an owner and a list of `bl.db.Migration`:

```blood database-migrations
```

Call `migrate` in `main`, before the server starts:

```blood database-serve
```

To change the schema later, add a migration with a higher version. Do not edit one that was applied.

## SQL For Each Database

`up` states which database the SQL is for. Bloodline does not translate SQL.

| `up` | PostgreSQL | SQLite |
|---|---|---|
| `.Both(sql)` | runs `sql` | runs `sql` |
| `.Each { postgres, sqlite }` | runs `postgres` | runs `sqlite` |
| `.Postgres(sql)` | runs `sql` | fails |
| `.Sqlite(sql)` | fails | runs `sql` |

Use `.Each` where the databases differ, such as for generated ids:

```blood migrations-each
```

## Undoing Migrations

`down` is the SQL that undoes a migration. It is optional:

```blood migrations-down
```

`bl.db.rollback(migrations, "notes", 1)` undoes the migrations of the owner `notes` that come after version 1, the last one first. With version 0, it undoes all of them.

- If one of them has no `down`, `rollback` fails and nothing is undone.
- `down` usually deletes data. In production, a new migration that corrects the schema is often the better choice.
- The packages of Bloodline have no `down`, because it would delete accounts and jobs.

## Migrations Without A Transaction

PostgreSQL refuses some statements in a transaction, such as `CREATE INDEX CONCURRENTLY`, which builds an index while the table stays writable. Set `transaction: false` for them, which applies to `up` and `down`:

```blood migrations-alone
```

- If the process or the database stops in the middle, the migration runs again from its first statement. Write it so that this works, as above: PostgreSQL leaves an invalid index behind when it fails, so drop it first.
- It ends the transaction of the migrations before it. If it fails, they stay applied.
- On PostgreSQL, it needs two connections of the pool: one holds the lock, the other one runs the SQL.

## Owners

Each owner has its own version numbers and its own table, such as `notes_migrations`. The owner can contain lowercase letters and underscores.

A package that needs tables returns its own `Migrations`, with an owner of its own. Pass them to `migrate` together with yours:

| Package | Migrations | Owner |
|---|---|---|
| [`bl.auth`](login) | `bl.auth.migrations()` | `bl_auth` |
| [`bl.jobs`](jobs) | `bl.jobs.migrations()` | `bl_jobs` |
| [`bl.idempotency`](idempotency) | `bl.idempotency.migrations()` | `bl_idempotency` |
| [`bl.bus`](bus) | `bl.bus.migrations()` | `bl_bus` |

## SQL Files

`bl.migrate` is a separate package, available from version 0.13.0. It reads migrations from a folder:

```text package.blood
Dep {
    name: "bl.migrate"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.13.0"
        path: "packages/migrate"
    }
    caps: [.Clock, .Fs, .Net, .Scheduler, .Stdio]
}
```

The name of a file contains the version, the name and, if the SQL is for one database only, the database:

```text
migrations/
  001_create_notes.sql
  002_create_pages.postgres.sql
  002_create_pages.sqlite.sql
  002_create_pages.down.sql
```

`bl.migrate.folder` returns them as a `bl.db.Migrations`. The two files of version 2 become one migration with `.Each`:

```blood migrations-folder
```

- A file that ends with `.down.sql` undoes the migration. It can be for one database too, such as `002_create_pages.postgres.down.sql`.
- To run a migration [without a transaction](migrations#migrations-without-a-transaction), make `-- no transaction` the first line of all its files.
- The files are read when the program runs, relative to the working directory. Deploy the folder together with the program, or compile it in.
- A `.sql` file with another name, or a version that occurs twice, fails with a `bl.migrate.FolderError`. Other files are ignored.

### Compiling The Files In

`bl.migrate.embed` turns the migrations into Blood code, so that the program needs no folder. Write the file with a small program, and run it after each change:

```blood migrations-embed
```

Commit the file, and use `notes.embedded.migrations()` in place of `bl.migrate.folder`. The checksums are the same, so you can switch at any time. If a file could be forgotten, let a test compare the two:

```text
assert bl.migrate.folder("notes", "migrations")? == notes.embedded.migrations()
```

## Command Line

`bl.migrate.command` adds the command `migrate` to your application. It returns `true` if it ran one of them:

```blood migrations-command
```

| Command | Effect |
|---|---|
| `migrate` | Applies all pending migrations. |
| `migrate status` | Lists all migrations. Changes nothing. |
| `migrate down <owner> <version>` | Undoes the migrations of an owner that come after this version, or all of them with `0`. |

```text
$ ./notes migrate
applied  bl_jobs 1  jobs
applied  bl_jobs 2  recurring jobs
applied  notes 1  create notes
3 migrations applied
```

`migrate status` shows each migration with one of these states:

| State | Meaning |
|---|---|
| `applied` | The migration is in the database. |
| `pending` | `migrate` will apply it. |
| `changed` | It was applied with different SQL. `migrate` fails. |
| `unknown` | It was applied, but the application does not know it, for example after you went back to an older version. |

If a command fails, it writes the reason to standard error, and the program exits with an error.

An application that is migrated by the command should not migrate at startup too. Call `bl.db.require` instead, as above. It fails if a migration is pending or changed. In your own code, `bl.db.status` returns the same list as `migrate status`.

## Guarantees

- All pending migrations run in one transaction. If one fails, none of them are applied. Only a migration [without a transaction](migrations#migrations-without-a-transaction) divides it.
- Several processes can call `migrate` at the same time. One of them runs the migrations while the others wait. Each of [multiple processes](processes) can therefore call it at startup.
- A migration in a transaction runs once. Its SQL is recorded as a checksum, and `migrate` fails if it differs later.

## Errors

`migrate`, `rollback`, `status` and `require` fail with a `bl.db.MigrationError`. Its text names the owner and the migration:

```text
migration 2 of notes (create pages) has no SQL for SQLite
```

An error that leaves `main` is only printed as its type, so log its text first, as in the example above.

| Error | Cause |
|---|---|
| `.Failed` | The database refused the SQL. Contains the `sql.Error`. |
| `.Changed` | The SQL differs from what was applied. Undo the change, and add a new migration. |
| `.Late` | The migration is new, but a higher version is applied already. Give it a higher version. |
| `.NoSql` | The migration has no SQL for this database. |
| `.NoDown` | Only from `rollback`: the migration has no `down`, or your list does not contain it. |
| `.Pending` | Only from `require`: the migration is not applied. |
| `.Unordered`, `.Owner` | The versions do not grow, or an owner is invalid, occurs twice, or is not in the list of `rollback`. |
| `.Unsupported` | The database is neither PostgreSQL nor SQLite. |
| `.Database` | The connection failed, or the database was busy. |

## Switching From sql.migrate

To switch from `sql.migrate`, use the owner `schema`. It uses the same table, `schema_migrations`.

## Testing

Apply the same migrations to an SQLite database in memory at the start of a test:

```blood database-test
```

A migration with `.Each` runs its SQLite version there. Test the PostgreSQL version against a PostgreSQL server.

## Limitations

- On PostgreSQL, a migration locks the tables it changes until the transaction ends. Change large tables in small steps.
- On SQLite, nothing stops two processes from running the same migration without a transaction at the same time.
