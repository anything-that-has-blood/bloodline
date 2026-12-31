title: ORM: Hooks and live updates
lead: Run statements for every row that is added, changed or removed, and push the changes to the browser.

## Quick Start

Set `hooks: true` on the model, and implement `bl.orm.Hooks` for it. Without `hooks: true`, the implementation is never called. This hook records every change in a second table:

```blood orm-hooks
```

`changed` is called once for each row that is written. `row` is the row as it was saved or, for `Removed`, as it was before. `at_ms` is the time of the database, in milliseconds since 1970.

`bl.orm.adding(row)` returns the statement that inserts a row.

## What a Hook Can Do

A hook returns statements. They run in the same transaction as the write, so either everything is saved or nothing:

- If a statement fails, or `changed` itself fails, the write is undone and returns the error. A hook can refuse a change this way.
- A hook has no access to the database, the network or the clock, so it cannot slow down a write in a way that you do not see.
- To send an email or call another service, return a statement that stores the work, and do it after the commit.
- The hooks of other models do not run for the statements that a hook returns.

> Hooks only see writes that go through `bl.orm`. They do not run for SQL statements, for other programs, or for rows that the database removes because of `ON DELETE CASCADE`.

## Live Updates

With [`bl.bus`](bus), a hook can tell every open browser about a change. `bl.bus.sending` returns the statement that sends a message:

```blood orm-live
```

The message goes out when the transaction commits, and never if it is rolled back.

One route keeps the response open, and any other can write. The handler does not have to send anything:

```blood orm-live-app
```

Create the tables of both packages, and run a receiver next to the server. It passes the messages on to the open responses:

```blood orm-live-serve
```

Receive the changes in the browser:

```js
const prices = new EventSource("/prices/live")
prices.addEventListener("added", (e) => console.log("new", JSON.parse(e.data)))
prices.addEventListener("changed", (e) => console.log("changed", JSON.parse(e.data)))
prices.addEventListener("removed", (e) => console.log("removed", JSON.parse(e.data)))
```

Changes normally arrive within 100 ms, also in the browsers that are connected to other [processes](processes). For PostgreSQL, see [Live updates across processes](bus#live-updates-across-processes). To react on the server, implement a [listener](bus#your-own-messages).

Everyone who can open the route sees every change. If rows belong to a user, use a topic for each user, and check who opens the response.

## Testing

Test a hook by its effect on the database:

```blood orm-hooks-test
```

`bl.bus.deliver` passes on the messages that were sent, without a receiver. `Heard` is a listener of the test that keeps them:

```blood orm-live-test
```

## Many Rows

With hooks, every row costs additional statements, and `upsert_all` runs a statement for each row. An upsert of a row that several requests add and remove at the same moment can fail with `sql.Error.Busy`.

If thousands of rows change at once, use a model without hooks for the same table, and send a single message yourself.
