# Database: packages/orm, packages/db, packages/migrate

`scripts/database.sh` runs the built trial programs of `tests/{db,orm,auth,migrate}` against a PostgreSQL of its own and SQLite files.

## packages/orm/model.blood 9ed000b200
The `Model` trait that the derive fills in, columns (`Col`), rows as changes (`Change`), `Hooks` and `Json<T>`.
- A `Col` holds a `Place`: a column, or a path within a JSON column. A whole JSON column cannot be compared, only its fields.
- `Json` is sent as text: `JSONB` on PostgreSQL, `TEXT` on SQLite. `to_val` decodes it once more, as `NaN` would be saved as `null` and make the row unreadable.
- Covered by `tests/orm/suite.blood`, which runs on both databases.

## packages/orm/derive.blood e4d9d1145a
`@derive(bl.orm.Model)`, which runs in the compiler and emits `{T}.Cols`, `{T}.c`, `Model` and `sql.Row`.
- Refuses names that are not plain identifiers of up to 63 bytes, a column twice, refined types, generic structs, an `Option` as key, and a model without a key. So names need no escaping later.
- `Option` marks a column as optional, which decides how conditions and sorting treat `NULL`.

## packages/orm/condition.blood d4f38eef62
Conditions and sorting as a tree of `Node`, which becomes SQL only when the dialect is known.
- Values are always bound. Only names, JSON paths and limits become part of the text; paths with quotes, backslashes, line breaks or NUL are `Usage`.
- Missing values follow Blood: `is_not` and `not` include them. `push_nodes` always writes brackets, so AND and OR cannot mix.
- On SQLite, `one_of` is a list of up to 100 values (`LISTED`) in a `SELECT` from one table, where SQLite uses an index for it, and of up to 16 (`SHORT`) elsewhere. Above that it is a subquery with `VALUES`, which reads the table once. It must stay a condition: as a join, it repeated rows and hid indexes of other filters.
- `not` needs `coalesce` only around something that can be missing (`can_miss`), because the databases use no index for it. PostgreSQL gets booleans as words, for partial indexes with generic plans.
- SQLite refuses expressions that are more than 100 deep, so `push_nodes` splits long lists in halves.
- `among` is `IN (SELECT ..)`. The subquery leaves out missing values, as one of them would make the opposite of `IN` match nothing. Its names have no alias: the inner table wins, and it has every column that they can name.
- `lets_all` finds filters that are true for every row, also nested ones, for updates and deletes.
- An error in a value is kept in the node (`Broken`) and appears when the query runs.
- Covered by `reading`, `grouping` and `json` in `tests/orm/suite.blood`.

## packages/orm/select.blood fe6a8863a7
`from`, filters, sorting, `all`, `first`, `count`, `count_by`, `sum`, `sum_real` and `each`.
- Statements with more than 32 values are not kept prepared (`sized`), as each number of conditions is another one in every connection.
- `LIMIT` is a number in the text, so that PostgreSQL can plan with it; `OFFSET` is bound. A limit below 0 becomes 0.
- SQLite gets `NULLS FIRST/LAST` for optional columns, to sort as PostgreSQL does.
- `count_by` reads the value as it is, and leaves out the group without one if the type of the column cannot hold it. So `filled` decides, and no other argument.
- A trait cannot name a result type, so whole and real numbers have a `sum` each. Both cast, because PostgreSQL returns `NUMERIC` for a sum of `BIGINT`.
- `each` continues after the last primary key, and keeps no transaction open. With a key of several columns, it first reads the rest with the same first columns, and then what is behind it. One condition with `OR` for both could not start in the index.
- Covered by `reading`, `grouping` and `batches` in `tests/orm/suite.blood`.

## packages/orm/join.blood 48fc0ae733
`join`, `left_join` and `children`.
- The tables have the aliases `a` and `b`, and the columns `a_0`, `a_1`, .. and `b_0`, .., because PostgreSQL cuts names after 63 bytes. A row of `B` with only empty values counts as none.
- On SQLite, a sort with a limit picks the rows of `A` in a subquery first (`ahead`), for an inner join only those with a match (`EXISTS`). The same subquery picks rows found by `one_of`, which would use no index in a join.
- `children` queries 500 ids at a time, or up to 100 ids on SQLite in lists of 5, which always use the index, and keeps the order of the ids, also when an id is there twice.
- Covered by `joining` in `tests/orm/suite.blood`.

## packages/orm/write.blood 2c03971df7
Inserts, upserts, `save`, `update`, `delete`, and the hooks around them.
- One statement without hooks runs alone. Several statements, or any hook, run in one transaction, which is a savepoint within `sql.InTx`.
- `begin` keeps the isolation level of the user on PostgreSQL. `sql.tx_write` does not.
- Inserts are divided by the number of bound values (`max_bind_params`, at most 30,000).
- A statement with several rows is not kept prepared, because each number of rows would be another one in every connection.
- Upserts of a model with hooks run row by row: insert first, then update, up to 3 times, then `Busy`. The insert names the columns, so the database refuses those without a unique constraint before an update could change several rows.
  Each attempt uses up a generated key, as `ON CONFLICT DO UPDATE` does.
- An update or delete whose filters are true for every row needs `everything()`, or is `Usage`. Filters that are true because of the values in the table, or of their range, are not recognized.
- `add` takes only types with `Number`, which has the range of the field as SQL. The statement fails on purpose if the sum is outside, because a saved sum that does not fit makes the row unreadable.
- `replace_all` gets the columns to replace: all but the key for `upsert` and `upsert_by`, and a checked list for `upsert_only`.
- An update with `set_some` that names no column is a query (`unchanged`): no write, no hooks, and still `Usage` without a filter.
- `perform` calls the hooks after each statement, once for each returned row, and sends their statements as one batch. Used by `bl.auth`. Covered by `writing`, `conflicts` and `hooks` in `tests/orm/suite.blood`.

## packages/orm/package.blood ba8d9ebe90
The package `bl.orm`, which depends only on `sql`.

## packages/db/migrate.blood e5e718c16f
Applies, undoes, lists and checks migrations, and records them in `bl_migrations`.
- `run` repeats `turn`: one transaction that reads the history again, plans everything, then runs up to the first task without a transaction.
- PostgreSQL: a try-lock for the transaction, and `Busy` sleeps 0.1 s. A task without a transaction runs on a second connection while the first keeps the lock. SQLite: it runs after the transaction (`Alone`), without a lock.
- `info` and `validate` change nothing. Tables `<owner>_migrations` from before 0.18 are read, copied once and kept.
- Repeatable migrations have version 0 in the table, and run after those of all owners.
- Covered by `tests/db/suite.blood` on both databases, `tests/migrate/released_tests.blood`, and the race in `scripts/database.sh`.

## packages/db/statements.blood 29f29ed16a
Splits a script into statements with their lines, for `migrate.blood`.
- Knows quotes, `E'..'`, dollar quotes and nested comments of PostgreSQL, `[..]` and backticks of SQLite, trigger bodies and `BEGIN ATOMIC`. In PostgreSQL, a `;` in brackets does not end a statement, for `CREATE RULE`.
- Refuses statements that control a transaction, also for migrations without one.
- Covered by `splitting` in `tests/db/suite.blood`.

## packages/db/shared.blood f83c80c691
Serves one `sql.Db` to several threads through two queues: readers, and one writer.
- Statements outside a transaction with the kind `.Query` go to the readers, everything else to the writer.
- While a transaction is open, jobs of others wait in `waiting` and run in their order afterwards. Statements of a transaction that has ended go to the database, which refuses them.
- The idle limit of a transaction runs from its last answer (`since`), however many other jobs arrive.
- Each caller blocks for its answer, so a thread has one job in the queues at most.
- A failed commit is rolled back by the lane. Covered by `tests/db/shared_tests.blood`.

## packages/db/guard.blood 04dd2b7a03
The circuit breaker (`Breaker`) and `Guard`, which uses it and retries reads.
- Only `Connection` and `Timeout` count as failures, and only the last attempt of a retry is reported. Any other answer closes the breaker.
- When it is open, a compare-exchange on `retry_at` lets one call through per pause. Statements within a transaction never ask it, but report to it.
- Only a `SELECT` outside a transaction and `begin` are retried, up to 3 attempts.
- Covered by `tests/db/suite_tests.blood`.

## packages/db/deadline.blood 7eb30b5b26
Ends the network waits of a request at a time, through `std.sys.Poll` and `std.sys.Net`.
- Both layers belong before the client. A shorter timeout of the client itself stays the client's.
- `DeadlineNet` waits only on a socket that it opened itself and that is still blocking; pooled connections are non-blocking.
- Covered by `tests/db/deadline_tests.blood` and the hanging server in `scripts/database.sh`.

## packages/db/per_thread.blood 048b5b6159
One value for each thread, such as a connection pool.
- A thread claims a place by its id and keeps it. With more threads than values, they share. `mine` needs at least one value.
- Covered by `tests/db/per_thread_tests.blood`.

## packages/db/watch.blood b8e8414349
Logs slow statements, long transactions, many statements, and transactions that were not ended, for one request.
- Never logs parameters. The number of statements is reported once, at the one that goes over the limit.
- Only the first of several open transactions is timed. After a failed commit it still counts as open, until the rollback.
- Covered by `tests/db/watch_tests.blood`.

## packages/db/package.blood 367a27c1e8
The package `bl.db`.

## packages/migrate/folder.blood 4f6140ed50
Reads migrations from SQL files, with Flyway's names and the older `001_name.sql`.
- Underscores in names become spaces, and CRLF becomes LF, so that the checksum does not depend on Git.
- Files are sorted so that the files of one version are next to each other: up before down, PostgreSQL before SQLite.
- `-- no transaction` counts only as the exact first line, after a byte order mark if there is one, and in all files of a version or none.
- Covered by `tests/migrate/folder_tests.blood`.

## packages/migrate/embed.blood b2cede2b63
Writes migrations as Blood source, with the same checksums as the files.
- `scripts/database.sh` compares its output with `tests/migrate/embedded.blood`. Covered by `tests/migrate/embed_tests.blood`.

## packages/migrate/command.blood 6dd72edc6a
The command `migrate` of an application.
- Prints the difference of `info` before and after, also after a failure, because work without a transaction stays.
- Covered by `tests/migrate/command_tests.blood` and `scripts/database.sh`.

## packages/migrate/package.blood fc9c30a1c9
The package `bl.migrate`, which depends on `bl.db` and `sql`.
