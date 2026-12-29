title: Models and queries
lead: Read and write the tables of your application with typed queries, joins and hooks, on PostgreSQL and SQLite.

`bl.orm` turns a struct into a table. The compiler checks the names, the types and the table of every column, and a query returns the same rows on both databases.

It does not hide the database. A query runs when you call a function that returns its rows, never because you read a field. Relations are not loaded unless you ask for them, and the package never changes your schema. SQL and `bl.orm` work side by side, also in the same transaction.

## Installation

`bl.orm` is a separate package, available from version 0.17.0:

```text package.blood
Dep {
    name: "bl.orm"
    source: .Git {
        url: "https://github.com/anything-that-has-blood/bloodline.git"
        tag: "v0.16.0"
        path: "packages/orm"
    }
    caps: [.Clock]
}
```

It works with every `sql.Db` for PostgreSQL or SQLite. See [Databases](database) for how to provide one.

## Defining Models

Derive `bl.orm.Model` for a struct with one field for each column:

```blood orm-model
```

| Annotation | On | Description |
|---|---|---|
| `table` | the struct | the name of the table. Required |
| `hooks: true` | the struct | runs your [hooks](orm#hooks) for every row that is written |
| `key: true` | a field | part of the primary key. At least one field needs it |
| `generated: true` | a field | the database makes the value. Inserts leave it out |
| `column` | a field | the name of the column, if it differs from the name of the field |

A column that can be `NULL` is an `Option`. A column that contains JSON is a `bl.orm.Json<T>`.

The derive also adds `Note.c()`, which returns the columns for use in queries, and `sql.Row`, so `sql.query_as<Note>` works too.

Create the tables with [migrations](migrations):

```blood orm-migrations
```

## Reading Rows

`bl.orm.from` starts a query, and `all` runs it:

```blood orm-read
```

| Function | Returns |
|---|---|
| `all()` | every row, as a `Vec` |
| `first()` | the first row, or `None` |
| `count()` | the number of rows that match, regardless of `limit` and `skip` |
| `each(batch)` | nothing. Runs a block for [every row](orm#many-rows) |

### Conditions

Several calls of `filter` all have to match. Use `any_of`, `all_of` and `not` for other combinations:

```blood orm-conditions
```

| Condition | Matches |
|---|---|
| `is`, `is_not` | equal and different values |
| `above`, `at_least`, `below`, `at_most` | larger and smaller values |
| `one_of` | any value of a list |
| `contains`, `starts_with` | part of a text. Upper and lower case differ, and there are no wildcards |

A column of another table, or a value of another type, does not compile. Values are always sent separately from the SQL, so they cannot change the statement.

Missing values behave as in Blood, not as in SQL:

- `is(.None)` finds rows without a value.
- `is_not(.Some("a"))` and `not` include rows without a value.
- `asc` sorts them last, and `desc` first, on both databases.

`filled()` turns an optional column into one that always has a value, for example to compare it without `.Some`.

## Joins

`join` returns each row together with the matching rows of another table, as a `Pair` with `first` and `second`:

```blood orm-join
```

`left_join` keeps the rows that have no match. Its `second` is an `Option`. Conditions before the join are about the first table, conditions after it about the second.

To load the rows that belong to several others, use `children`. It runs one query for every 500 ids, and returns the rows in the order of the ids:

```blood orm-children
```

For joins of more than two tables, aggregates and reports, write SQL and read it with `sql.query_as`.

## JSON

`bl.orm.Json<T>` stores any type with `std.Json` in a `JSONB` column on PostgreSQL and in a `TEXT` column on SQLite. In the JSON of your API, it appears as the value itself.

Filter and sort by the fields inside it with `text`, `int`, `real` and `bool`. Separate nested fields with a dot, as in `int("size.width")`:

```blood orm-json
```

The compiler does not check these paths. A field that is absent, or that has another type, counts as a missing value.

`set` replaces the whole value. If you often filter by a field, store it in a column of its own with an index, because a condition on JSON reads every row that the other conditions leave.

## Many Rows

`all` keeps the whole result in memory. `each` reads the table in batches and runs a block for every row:

```blood orm-each
```

- Rows arrive in the order of the primary key. Every batch is a query that continues after the last row, so later batches are as fast as the first one.
- No connection or transaction is held between batches.
- Rows that are added or removed in the meantime may or may not be included.
- `each` cannot be combined with `order`, `limit` or `skip`.

## Writing Rows

```blood orm-write
```

| Function | Description |
|---|---|
| `insert(row)` | adds a row and returns it with its generated values |
| `insert_all(rows)` | adds all rows or none |
| `insert_if_new(row)` | adds a row, or returns `None` if it violates a unique constraint |
| `upsert(row)` | adds a row, or replaces the one with the same primary key |
| `save(row)` | replaces the row with the same primary key, or returns `None` if there is none |
| `update<M>()` | changes columns of all rows that match |
| `delete<M>()` | removes all rows that match |

`run()` returns the number of rows, and `rows()` the rows themselves. An update or delete without a filter fails with `sql.Error.Usage`. If you want to change the whole table, call `everything()`.

`save` writes every field and overwrites what other requests have changed since you read the row. Use `update` to change single columns, and `add` for counters.

To combine several writes, use a transaction as with SQL: `sql.tx_write` and `provide { sql.InTx(t.id()) }`.

## Hooks

A model with `hooks: true` implements `bl.orm.Hooks`. `changed` is called for each row that is added, changed or removed, and returns further statements:

```blood orm-hooks
```

The statements run in the same transaction as the write. If one of them fails, or `changed` itself fails, the write is undone and returns the error.

A hook cannot do anything else: it has no access to the database, the network or the clock. To send an email or call another service, return a statement that stores the work, and do it after the commit.

`bl.orm.adding(row)` returns the statement that inserts a row, for example into a table that records changes. The hooks of other models do not run for these statements.

> Hooks only see writes that go through `bl.orm`. They do not run for SQL statements, for other programs, or for rows that the database removes because of `ON DELETE CASCADE`.

### Live Updates

The hook above sends a message with [`bl.bus`](bus) for each change. `bl.bus.sending` returns the statement for it, so the message goes out when the transaction commits, and never if it is rolled back.

With `bl.bus.ToLive`, the messages reach the browsers that listen to the topic `notes`, on all [processes](processes). See [Live updates across processes](bus#live-updates-across-processes). To react on the server, implement a [listener](bus#your-own-messages).

A bulk update with hooks sends one message for each row. If thousands of rows change at once, send a single message yourself instead.

## Testing

Use an SQLite database in memory. `bl.bus.deliver` passes on the messages that the hooks have sent:

```blood orm-test
```

## Limitations

- MySQL is not supported, because Blood has no client for it.
- Conditions cannot search inside JSON arrays.
- PostgreSQL sorts text by the language settings of the database, and SQLite by the bytes. The order of text can therefore differ between them.
- The package does not compare models with the tables. A model that does not match its table fails when a query runs, so cover each model with a test.
- With hooks, `upsert` on a row that several requests add and remove at the same moment can fail with `sql.Error.Busy`.
