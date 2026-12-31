title: ORM
lead: Read and write the tables of your application through typed models with `bl.orm`, on PostgreSQL and SQLite.

`bl.orm` turns a struct into a table. The compiler checks the names, types and tables of the columns, and a query returns the same rows on both databases.

It does not hide the database. A query runs when you call a function that returns its rows, never because you read a field. The package does not change your schema, and you can mix it with SQL, also in the same transaction.

| To | Read |
|---|---|
| filter, sort, join, search in JSON, or go through a large table | [Queries](orm-queries) |
| insert, update, delete, write in batches, or handle conflicts | [Writes](orm-writes) |
| react to changes, or push them to the browser | [Hooks and live updates](orm-hooks) |

## Installation

`bl.orm` is a separate package, available from version 0.17.0. Add it to your `package.blood`, next to [`bl.db`](database#installation), `sql` and a database client:

```text package.blood
Dep {
    name: "bl.orm"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.20.0"
        path: "packages/orm"
    }
    caps: [.Clock]
}
```

## Quick Start

This is a complete application with one table and two routes. It creates `app.db` and its table when it starts:

```blood orm-start
```

Create a task and list the open ones:

```sh
curl -X POST -d '{"title":"Buy milk"}' http://127.0.0.1:8080/tasks
curl http://127.0.0.1:8080/tasks
```

```json
[{"id":1,"title":"Buy milk","done":false}]
```

For PostgreSQL, change only the client in `main`. See [Databases](database#postgresql).

## Defining Models

Derive `bl.orm.Model` for a struct with one field for each column:

```blood orm-model
```

| Annotation | On | Description |
|---|---|---|
| `table` | the struct | the name of the table. Required |
| `hooks: true` | the struct | runs your [hooks](orm-hooks) for every row that is written |
| `key: true` | a field | part of the primary key. At least one field needs it, and it cannot be an `Option` |
| `generated: true` | a field | the database makes the value. Inserts leave it out |
| `column` | a field | the name of the column, if it differs from the name of the field |

The derive adds `Note.c()`, which returns the columns for use in queries. It also implements `sql.Row`, so `sql.query_as<Note>` works too.

### Column Types

| Field | PostgreSQL | SQLite |
|---|---|---|
| `i64` | `BIGINT` | `BIGINT`, or `INTEGER` for a primary key |
| `i32`, `i16`, `i8`, `u64`, `u32`, `u16`, `u8` | `BIGINT` | `BIGINT` |
| `f64` | `DOUBLE PRECISION` | `REAL` |
| `bool` | `BOOLEAN` | `BOOLEAN` |
| `str` | `TEXT` | `TEXT` |
| `Vec<u8>` | `BYTEA` | `BLOB` |
| `Option<T>` | a column without `NOT NULL` | a column without `NOT NULL` |
| `bl.orm.Json<T>` | `JSONB` | `TEXT` |

`Json<T>` stores any type that implements `std.Json`. In the JSON of your API, it appears as the value itself. A type of your own, such as an enum, can be a column if it implements `sql.ToVal` and `sql.FromVal`.

Other column types are not supported. A value that the field cannot represent fails with `sql.Error.Decode` when the row is read. A single `insert` or `update` can then already be saved, because the database returns the row after the write.

### Creating the Tables

Write the tables as [migrations](migrations). This one belongs to the models above:

```blood orm-model-migrations
```

## Using SQL

Use SQL for joins of more than two tables, aggregates and reports. `sql.query_as` reads the rows into any struct with `@derive(sql.Row)`. Models, SQL and [transactions](orm-writes#transactions) use the same `sql.Db`.

PostgreSQL returns `sum` of a `BIGINT` column as `NUMERIC`. To read it as an `i64` on both databases, write `CAST(sum(visits) AS BIGINT)`.

## Performance

Statements are prepared once per connection and reused. Compared with the same statement written by hand, on an M4 Pro with a local database:

| | PostgreSQL | SQLite |
|---|---|---|
| one row | 49 µs instead of 48 | 3.3 µs instead of 1.7 |
| 50 rows | the same | the same |
| a sorted join, 50 rows of 20,000 | 92 µs instead of 91 | 36 µs instead of 1,614 |
| `upsert_all` with 1,000 rows | 2.2 ms instead of 24.6 for single statements | 1.4 ms instead of 2.2 |

Blood's SQLite sorts a whole join before it applies `LIMIT`. `bl.orm` writes a left join, and an inner join without `skip` and without conditions on the second table, in a form that avoids this.

- Create an index for the columns that you filter, sort and join by.
- With SQLite, declare a numeric key as `INTEGER PRIMARY KEY`. Reading rows in the order of the key is then about 7 times as fast as with `BIGINT PRIMARY KEY`.
- On SQLite, `one_of` with more than 100 values reads the whole table, and so does every `one_of` in an update or delete without another indexed condition.
- On SQLite, sorting by an optional column does not use an index.
- [`bl.db.Watch`](diagnostics) logs slow statements and queries in a loop.

## Testing

Use an SQLite database in memory. Each test has its own:

```blood orm-start-test
```

The package does not compare your models with the tables. A model that does not match its table fails when a query runs, so read and write each model in a test.

## Limitations

- MySQL is not supported, because Blood has no client for it.
- PostgreSQL sorts text by the language settings of the database, and SQLite by the bytes. The order of text can therefore differ.
- SQLite has no `NaN` and stores it as `NULL`. PostgreSQL stores it. In a `Json` column, both databases refuse it with `sql.Error.Usage`.
- A statement can have 32,767 values on PostgreSQL, and about 8,000 in one list on SQLite. A longer `one_of` fails with `sql.Error.Usage`, so split long lists.
- A table is named without its schema, and generic structs cannot be models.
- A model that is `priv` can only be used in its own file, because its columns are private too.
