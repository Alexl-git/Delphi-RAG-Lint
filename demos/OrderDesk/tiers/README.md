# OrderDesk with three tiers

OrderDesk with a Firebird database, a server and a client. drag-lint writes the row classes, the server units and
their tests from `orderdesk.sql`; the files in this folder are written by hand.

| Folder | What | Written by |
|---|---|---|
| `shared` | the rows, used by client and server | drag-lint |
| `server` | load and save of each table | drag-lint |
| `tests` | tests of the two folders above | drag-lint |
| this folder | the connection between client and server (HTTP), the database file, the three programs | hand |

The data services of the server also list, delete and lock rows (`--row-lock`), for example
`List('WHERE CITY = :CITY ORDER BY NAME', ['Oslo'], Rows)` and `Delete(Row)`. `Test.ListDelete.pas` calls both; the
client and the protocol between the two do not use them.

## One user edits a row

The client asks for a row with `edit` and gets it with a lock. As long as the lock lives, another user can read the row
but not edit, save or delete it; the server answers 409 with the name of the user who has it. `save` keeps the lock,
`save-exit` and `release` (Cancel) end it, `renew` keeps it alive. It ends by itself 15 minutes after the last sign of
life, so a client that was switched off blocks nobody for longer. The locks are rows of the table in
`server\dl_row_lock.sql`. `Test.RowLock.pas` shows each case.

This server has no request for an admin to remove a lock earlier: with HTTP it cannot know whether a client still runs.

`uRowServer.pas` and `uRowClient.pas` are the two ends of the connection, `uRowHandler.pas` answers one request.

## You need

* Delphi 13 with FireDAC for Firebird, Indy and DUnitX.
* Firebird, version 4 or later, 64 bit, as its installer puts it down. No Firebird server has to run: the program
  loads `fbclient.dll` and opens the database file itself.
  When the library is not on the PATH, name it before you start the server or the tests:
  `set ORDERDESK_FBCLIENT=C:\Program Files\Firebird\Firebird_4_0\fbclient.dll`
* For a Win32 build you need a 32-bit Firebird. The `WOW64` folder of a 64-bit Firebird does not do: its library
  looks for the 64-bit engine and stops with "unknown Win32 error 193".

## Build and start

Build `OrderDeskServer.dproj` and `OrderDeskClient.dproj` in RAD Studio (Win64). Start the server first:

```
Win64\Debug\OrderDeskServer.exe
Win64\Debug\OrderDeskClient.exe
```

The server makes `orderdesk.fdb` in this folder at its first start. The client saves a customer and an order with two
items, reads them back, lets two users edit the same customer, and asks for a customer that does not exist.

The server listens on 127.0.0.1 only and asks for no password. Add a login before you open it to a network.

## Tests

`OrderDeskTests.exe` makes a new `orderdesk-tests.fdb` at each start. A row has no NULL: loading and saving an empty
column writes its default value. The generated test `NullSurvivesLoadSave` reports that. To leave it out:

```
Win64\Debug\OrderDeskTests.exe --exclude:OrmNull
```

## Write the units again

Run this in a copy of the folder. Without `--apply` a command only shows what it would do.

```
drag-lint repo init --repo orderdesk.dlrepo
drag-lint repo seed-fb --ddl orderdesk.sql --repo orderdesk.dlrepo --apply
drag-lint repo gen-orm --repo orderdesk.dlrepo --code-dir shared --base-units on --save --apply
drag-lint repo gen-dataservice --repo orderdesk.dlrepo --code-dir shared --server-dir server --row-lock --apply
drag-lint repo gen-orm-tests --repo orderdesk.dlrepo --tests-dir tests --apply
```

After a change of `orderdesk.sql`:

```
drag-lint repo refresh-schema --ddl orderdesk.sql --repo orderdesk.dlrepo --apply
drag-lint repo update-orm --repo orderdesk.dlrepo --code-dir shared --server-dir server --apply
```

The server runs the two scripts only for a new database. Change the table in `orderdesk.fdb` too, or delete the file.
