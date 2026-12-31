title: ORM: Queries
lead: Filter, sort and join tables, search in JSON and go through large tables with `bl.orm`.

The examples use the models `User` and `Note` from [Defining Models](orm#defining-models).

## Quick Start

`bl.orm.from` starts a query. `Note.c()` returns the columns to filter and sort by, and `all` runs the query:

```blood orm-read
```

| Function | Returns |
|---|---|
| `all()` | every row, as a `Vec` |
| `first()` | the first row, or `None` |
| `count()` | the number of rows that match, regardless of `limit` and `skip` |
| `count_by(column)` | the number of rows for [each value](orm-queries#counts-and-sums) of a column |
| `sum(column)`, `sum_real(column)` | the [sum](orm-queries#counts-and-sums) of a column |
| `each(batch)` | nothing. Runs a block for [every row](orm-queries#large-tables) |

## Conditions

Several calls of `filter` all have to match. Use `any_of`, `all_of` and `not` for other combinations:

```blood orm-conditions
```

| Condition | Matches |
|---|---|
| `is`, `is_not` | equal and different values |
| `above`, `at_least`, `below`, `at_most` | larger and smaller values |
| `one_of` | any value of a list. An empty list matches nothing |
| `among` | any value that a column has in the [rows of another query](orm-queries#filtering-by-another-table) |
| `contains`, `starts_with` | part of a text. Upper and lower case differ, and there are no wildcards |

A column of another table, or a value of another type, does not compile. Values are always sent separately from the SQL, so they cannot change the statement.

`contains` and `starts_with` read every row that the other conditions leave.

### Optional Filters

A query is a value, so you can add conditions step by step:

```blood orm-optional
```

### Missing Values

A column that can be `NULL` is an `Option`. Conditions treat it as in Blood, not as in SQL:

- `is(.None)` finds rows without a value.
- `is_not(.Some("a"))` and `not` include rows without a value.
- `asc` sorts them last, and `desc` first, on both databases.
- `above`, `at_least`, `below` and `at_most` never match a missing value. To go through pages sorted by an optional column, query the rows without a value separately.

`filled()` turns an optional column into one that always has a value, for example to compare it without `.Some`, or to join by it.

## Sorting and Pages

`order` sorts by a column, and further calls by the next one where rows are equal. `limit` sets the maximum number of rows. End with a unique column, such as the key. Otherwise the order of equal rows is not defined, and a row can appear on two pages.

For pages, filter by the last row of the previous page. This stays fast for any number of pages:

```blood orm-pages
```

If you sort by a column that is not unique, compare the key where the column is equal. The first filter below repeats part of the second one, so that PostgreSQL can use an index:

```blood orm-pages-by
```

`skip(n)` leaves out the first rows. The database still reads them, so use it only for short lists.

## Joins

`join` returns each row together with the matching rows of another table, as a `Pair` with `first` and `second`:

```blood orm-join
```

`left_join` keeps the rows that have no match. Its `second` is an `Option`:

```blood orm-left-join
```

Conditions before the join are about the first table, and conditions after it about the second. After a `left_join`, they decide which rows of the second table count, and all rows of the first one stay. `limit` counts pairs. Use `first()` instead of `all()` for a single pair.

## Filtering by Another Table

`among` finds the rows whose value appears in a column of another query, as `IN (SELECT ...)` in SQL. Unlike a join, it returns each row once, and it also works in updates and deletes:

```blood orm-among
```

Missing values of the other column are ignored, so `not(c.id.among(...))` returns all rows that do not appear there. The other query can have filters, including `among`, but no `order`, `limit` or `skip`. These fail with `sql.Error.Usage`.

## Related Rows

To load the rows that belong to several others, use `children`. It runs one query for every 500 ids, or on SQLite one for every 5 if there are at most 100, and returns the rows in the order of the ids:

```blood orm-children
```

It compares the ids exactly, also if the column ignores upper and lower case, and fails with `sql.Error.Usage` for a row whose id is not in the list.

## Counts and Sums

`count_by` groups the rows by a column, and returns each value with its number of rows, sorted by the value. `sum` adds the values of a column:

```blood orm-totals
```

- Rows without a value are a group of their own. For `count_by(n.tag.filled())`, they are left out.
- `sum` is for columns with whole numbers and returns an `i64`, and `sum_real` is for `f64` and `f32`. For an optional column, use `filled()`. The sum of no rows is `0`, and a sum that does not fit into an `i64` is an error.
- Fields within [JSON](orm-queries#json) work too, such as `count_by(n.details.text("color"))`.
- All of them ignore `order`, `limit` and `skip`, as `count` does.

For other aggregates, or groups of several columns, use [SQL](orm#using-sql).

## JSON

Filter and sort by the fields of a `bl.orm.Json` column with `text`, `int`, `real` and `bool`. Separate nested fields with a dot, as in `int("size.width")`:

```blood orm-json
```

- The compiler does not check these paths. A field that is absent, or that has another type, counts as a missing value.
- `int` finds whole numbers of up to 18 digits, however they are written, such as `3.0`. All others count as missing, and so do numbers that are too large for `real`. On SQLite, a number with a decimal point or an exponent is only exact to about 15 digits.
- Conditions cannot search inside arrays, or compare the whole value. `is(.None)` on an optional JSON column finds the rows without one.
- A condition on JSON reads every row that the other conditions leave. If you often filter by a field, store it in a column of its own with an index. On PostgreSQL, the database can fill it: declare the column as `color TEXT GENERATED ALWAYS AS (details->>'color') STORED`, and mark its field with `generated: true`.

## Large Tables

`all` keeps the whole result in memory. `each` reads the table in batches, and runs a block for every row:

```blood orm-each
```

- Rows arrive in the order of the primary key. Every batch continues after the last row, so later batches are as fast as the first one.
- No connection or transaction is held between batches.
- Rows that are added or removed in the meantime may or may not be included.
- `each` cannot be combined with `order`, `limit` or `skip`.
