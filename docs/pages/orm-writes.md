title: ORM: Writes
lead: Insert, update and delete rows, one at a time or in batches, and handle conflicts with `bl.orm`.

## Quick Start

The examples use this model. Its table has a unique constraint on `email`:

```blood orm-contact
```

`insert` adds a row, and returns it with its generated values:

```blood orm-insert
```

| Function | Description |
|---|---|
| `insert(row)`, `insert_all(rows)` | adds rows. Fails with `sql.Error.UniqueViolation` if one exists |
| `insert_if_new(row)`, `insert_all_if_new(rows)` | adds the rows that violate no unique constraint, and returns those |
| `upsert(row)`, `upsert_all(rows)` | adds rows, or replaces those with the same primary key |
| `upsert_by(row, columns)`, `upsert_all_by(rows, columns)` | the same, by [other unique columns](orm-writes#batches) |
| `upsert_only(row, columns, replace)`, `upsert_all_only(rows, columns, replace)` | the same, but replaces [only some columns](orm-writes#replacing-only-some-columns) |
| `save(row)` | replaces the row with the same primary key, or returns `None` if there is none. The model needs a column besides its key |
| `update<M>()` | changes columns of all rows that match |
| `delete<M>()` | removes all rows that match |

## Updating Rows

`update` changes single columns of the rows that match. `add` changes a number in the database, so requests at the same time do not overwrite each other:

```blood orm-update
```

Use `set(column, value)` for all other changes. A [JSON](orm-queries#json) column is replaced as a whole. An update that changes a column twice fails with `sql.Error.Usage`.

`add` works with numbers. For an optional column, write `add(c.visits.filled(), 1)`. A missing value stays missing. If the field cannot hold the sum, the update fails with `sql.Error.Decode`.

### Partial Updates

For a `PATCH` request, in which the client sends only the fields to change, use `set_some`. It changes the column if there is a value:

```blood orm-patch
```

If no field has a value, the update writes nothing, runs no hooks, and returns the rows that match. For an optional column, write `set_some(c.phone.filled(), body.phone)`. `None` leaves the column as it is, so removing a value needs `set(c.phone, .None)`.

### Replacing a Row

`save` writes every field, and overwrites what other requests have changed since you read the row.

## Deleting Rows

```blood orm-delete
```

`run()` returns the number of rows, and `rows()` the rows themselves, for updates and deletes alike.

An update or delete without a filter fails with `sql.Error.Usage`, and so does one whose conditions are true whatever a row contains, such as `not(c.id.one_of([]))`. To change the whole table, call `everything()`.

## Transactions

Combine several writes as with SQL:

```blood orm-transaction
```

`sql.tx_write` uses the isolation level `READ COMMITTED` on PostgreSQL, whatever is set for the database.

On PostgreSQL, a write that fails ends the whole transaction, so do not catch its error and continue. If a row may exist already, use `insert_if_new`.

## Batches

The functions that take several rows send them with as few statements as possible, and save all of them or none. If a table has a generated key, find existing rows by another column with a unique constraint:

```blood orm-upsert
```

A replaced row keeps its primary key. All other columns get the values of the new row, here also `visits` and `version`.

### Replacing Only Some Columns

`upsert_only` and `upsert_all_only` add new rows completely. In a row that exists, they replace only the columns that you list:

```blood orm-upsert-only
```

They fail with `sql.Error.Usage` for an empty list, for a generated column, and for a column of the primary key or of the unique columns.

### Unique Columns

If several columns are unique together, list all of them. Two rows with the same values in one call fail with `sql.Error.Usage`, because it would not be clear which one to keep. For a column that ignores upper and lower case (`CITEXT`, or `COLLATE NOCASE` on SQLite), convert the values to one case first, because `bl.orm` compares them exactly.

On PostgreSQL, two batches that change the same rows in a different order can block each other, and PostgreSQL cancels one of them with `sql.Error.Busy`. Sort large batches by their key.

## Concurrent Changes

If two users edit the same row, the second one overwrites the changes of the first. To prevent that, add a column for the version, and only update the version that the user has seen:

```blood orm-version
```

## Repeated Deliveries

Webhooks and queues can deliver the same event several times. Insert its id with `insert_if_new` in the transaction of the change, and skip the event if the id was there:

```blood orm-once
```

For HTTP requests that a client repeats, use [`bl.idempotency`](idempotency), which also returns the first response again.
