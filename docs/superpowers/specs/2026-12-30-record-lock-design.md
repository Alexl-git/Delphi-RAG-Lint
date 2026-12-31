# Lock on a record in the generated data services (design)

Lane RECLOCK315, 2026-12-30. Request: owner, field repository list of 30 December, point B2. No product code yet.
Facts marked (P) were measured with a proof program on new scratch databases; see "Proof".

## 0. As built in 2.17: the rules of the owner (2026-12-31) and what they changed

The rules win over the sections below:

- **A.** A lock is for one single record.
- **B.** After it ends it is gone: anyone may take the record, nobody cleans up.
- **C.** An admin can remove a lock, provided the station that made it is no longer connected.
- **D.** Detail records stay free for other stations.
- **E.** The owner ends the lock with Save and Exit, also before its time is over.

Assumed, not said by the owner: Cancel and closing the form end the lock too; a plain Save keeps it and starts its time again.

How C is decided. `ForceRelease` never guesses; every answer but a sure "disconnected" leaves the lock.

- Who is an admin says the calling program (`IRowLockRules.IsAdmin`); without the object nobody is one. The database user does not count. So a
  user cannot remove his own old lock either, as section 5 proposed.
- Behind a server that holds the connections, only the server knows its clients: `IRowLockRules.StationState`.
- When each station has its own connection (`STATION_OWN_CONNECTION`), the lock keeps `CURRENT_CONNECTION` and computer + Windows user. The
  station is connected while `MON$ATTACHMENTS` has that connection, or another one of the same computer and user (it may have reconnected). A user
  without `MONITOR_ANY_ATTACHMENT` sees only his own connections, so the answer is "unknown". In an embedded database Firebird names no computer: there every
  connection but the one that asks counts as the station.

Table: beside the columns of section 4 it has `STATION` and `CONNECTION_ID`.
## 1. Decisions

1. **Recommended: a lock table with an expiry time.** One small table, `DL_ROW_LOCK`, holds who edits which row and until when. It is
   the only one of the three ways that answers "who has it, for how long" and that works when each request has its own connection, as in
   `OrderDesk\tiers`.
2. **The lock is checked again at the save**, in the same transaction as the write. A client that slept or lost its lock cannot
   overwrite newer data. Expiry alone would not give that.
3. **On Firebird the save also notices writers that know nothing of the lock** (a script, an old program). It compares the row version
   that Firebird keeps itself; your tables do not change.
4. **OFF by default.** One option, `gen-dataservice --row-lock`. Without it the output is byte for byte that of today.
5. **Reading is never blocked.** `Load` and `List` work as today.
6. **Firebird only at first**, because the generated services are Firebird only: SQL Server and SQLite refuse their `UPDATE OR INSERT` (P).
   The lock table itself works on all three (P).

**Why at all.** `Save` writes every column. Today two users load the same customer, one changes the city, the other the e-mail address:
both saves return True and the first change is gone (P). As long as nobody shares a record, as the owner says, this does not happen.

## 2. The three ways compared

| | Firebird `WITH LOCK` | Lock table with expiry | Check at the save (old values / row version) |
|---|---|---|---|
| User learns of the conflict | when opening the form | when opening the form | after typing |
| Shows who and how long | no, only a transaction number (P) | yes (P) | no |
| Form open for 20 minutes | one open transaction all that time; the oldest active transaction stood still over 200 commits (P), so old row versions pile up | nothing stays open | nothing stays open |
| One connection per request | impossible, the lock ends with the transaction (P) | works | works |
| Client crashes | lock gone once the server notices (P) | lock stays until it expires (P) | nothing to clean up |
| Stops writers that do not take part | yes | no | notices them |
| SQL Server | `UPDLOCK` is alike (P); once the open transaction has written, readers wait too, with the default settings (P) | works (P) | needs a `ROWVERSION` column (P) |
| SQLite | none: a write transaction blocks every other writer (P) | works (P) | needs a column of your own |

`WITH LOCK` still has a place: for a moment, inside the save (section 4).

## 3. What is generated

`gen-dataservice --row-lock` writes, beside the units of today:

* **`uMicServerLockService.pas`**, written once and kept, like `uMicServerListService`. The class stands between the List/Delete class
  and the class of the table. `uMicServerDataService` and `IuMicObject` stay as they are (P: the lock works on the unchanged base unit).
  The key comes from the parameters of the `SELECT` in region 8A, so there is no new region and `update-orm` needs no change.
* **`dl_row_lock.sql`**, the table. The generator never runs it; you do.
* **`u<T>_SERVER.pas`** with the other ancestor. Nothing else in it changes.

```sql
CREATE TABLE DL_ROW_LOCK (
  TABLE_NAME  VARCHAR(63)  NOT NULL,
  ROW_KEY     VARCHAR(200) CHARACTER SET ASCII NOT NULL,  -- '4:1234;' = length and text of each key column
  TOKEN       CHAR(32)     CHARACTER SET ASCII NOT NULL,  -- one per opened form, not per user
  LOCKED_BY   VARCHAR(100) NOT NULL,                      -- user and computer
  SINCE_UTC   TIMESTAMP WITH TIME ZONE NOT NULL,
  EXPIRES_UTC TIMESTAMP WITH TIME ZONE NOT NULL,
  ROW_VERSION BIGINT,                                     -- version of the row when it was locked
  CONSTRAINT PK_DL_ROW_LOCK PRIMARY KEY (TABLE_NAME, ROW_KEY));
```

```pascal
TRowLockState = (rlsDone, rlsHeldByOther, rlsLost, rlsChanged, rlsNotFound, rlsFailed);
TRowLock = record KeyText, LockedBy, Token: string; DaysLeft: Double; end;

ILockDataService<I: IMicObject> = interface(IListDataService<I>)
  function LoadForEdit(const pObj: I; const pWho: string; out pLock: TRowLock): TRowLockState; // lock, then load
  function SaveLocked(const pObj: I; const pToken: string): TRowLockState;                     // keeps and renews the lock
  function Renew(const pObj: I; const pToken: string; out pDaysLeft: Double): TRowLockState;
  function Release(const pObj: I; const pToken: string): TRowLockState;
  function ForceRelease(const pObj: I; const pWho: string): TRowLockState;
  function Locks: TArray<TRowLock>;                       // of this table, not expired, without tokens
  function KeyText(const pObj: I): string;                // finds the row of a List in Locks
end;
```

**Options, complete list**

| Where | Name | Default |
|---|---|---|
| command line | `--row-lock` (includes `--list-delete`; with `--table` for chosen tables) | off |
| property of the service | `LockDays: Double`, how long a lock lives without renewal | `15 / 1440` (15 minutes) |
| constant in the unit | `ROW_LOCK_TABLE` | `DL_ROW_LOCK` |
| virtual method | `MayForce(pOwner, pWho): Boolean` | True for the same user only |

A unit that has the lock keeps it when the generator runs again without the option, as with `--list-delete`. A table without a primary
key is refused with a message.

## 4. How it works

* **Taking a lock:** first an `UPDATE` that takes over an expired row, then an `INSERT`. The primary key decides between two clients.
  Six clients at once, 100 rounds, on each database: never two owners (P). The lock is taken **before** the row is read, never after.
* **`SaveLocked`**, one transaction: (1) renew the lock where the token fits; no row means `rlsLost`. (2) Lock the data row and compare
  its version in one statement: `SELECT .. WHERE key AND RDB$RECORD_VERSION = :v WITH LOCK`; no row means `rlsChanged`. (3) The `Save` of
  today, as a nested transaction. (4) Remember the new version, commit. If the database refuses the row, everything is undone and the
  lock stays (P).
* **`Save` and `Delete` without a token** take the lock for the length of their own transaction. They return False while another user
  holds the row (P for `Save`). They do not protect against an old copy in memory; that needs `LoadForEdit`.
* **Two traps found on the way (P):** `WITH LOCK` itself changes `RDB$RECORD_VERSION`, so reading it after locking always reports a
  change. And a failed cursor must be closed before its transaction is rolled back.

## 5. The cases asked for

* **Client crashes.** Nobody cleans up. The lock is refused to others until it expires, then the next user gets it (P). Expired rows
  older than one day are deleted when a lock is taken.
* **Clocks.** Only the clock of the database counts. Clients send and receive intervals in Double days, never a time. Trap (P): in
  Firebird 4 `CAST(CURRENT_TIMESTAMP AT TIME ZONE 'UTC' AS TIMESTAMP)` is the local time of the session, 14 hours apart between New York
  and Tokyo. Therefore `TIMESTAMP WITH TIME ZONE`, which Firebird stores in UTC: written in New York and read in Tokyo it gave the same
  rest, and one day over the change to summer time was 24 hours (P). SQL Server: `SYSUTCDATETIME()`; SQLite: `julianday('now')`. If the
  server clock is set wrong, a lock lives too long or too short, but no data is lost, because the save checks the token.
* **Client sleeps.** Woken up, it can still save if nobody took the row meanwhile, even with an expired lock (P). If somebody did, it gets
  `rlsLost`, also when the other user has already released it (P). The form keeps the typed text; the user must load again.
* **Renewal.** The form renews every 5 minutes, but only when there was input since the last time. A form left open over lunch then
  loses its protection, not its data.
* **Forced release** deletes the lock row and writes a warning to the log. The former owner gets `rlsLost` at the save.
* **Permissions.** With three tiers only the account of the server needs rights on `DL_ROW_LOCK`, and the server must take `pWho` from its
  login, not from the request. With two tiers every user needs these rights and could delete a lock by hand: the lock is a help among
  colleagues, not a security barrier.
* **List screens.** `List` takes no locks and its SQL does not change. The screen calls `Locks` once per refresh and marks the rows, for
  example "Anna, PC1, 12 minutes left". What it shows can be seconds old; `LoadForEdit` decides.
* **Same user twice.** The second window is refused as well and may use `ForceRelease`.

**Limits.** Firebird key columns with a case-insensitive collation can get two locks for one row ('abc', 'ABC'); the version check still
catches the second save. A key longer than 200 characters is stored shortened with a hash. On SQL Server and SQLite foreign
writers are noticed only with a version column. After a restore from a backup, empty `DL_ROW_LOCK`. A foreign writer that is just busy
with the row makes the save return `rlsFailed` at once, without waiting; the user saves again.

## 6. Proof

`C:\TEMP\claude\lanes\v315\RECLOCK315\proof` (`LockProof.dpr`, the prototype units, logs). Firebird 4.0 embedded, SQL Server 2016 LocalDB in an
instance of its own (removed again), SQLite through FireDAC; Win64. Base: the generated units of `OrderDesk\tiers`, unchanged; only the customer unit has the
other ancestor.

| Stress test: a foreign writer counts a column up while a user edits the same row | Foreign changes | Kept |
|---|---|---|
| services of today, 4 runs | 131 / 95 / 94 / 135 | 109 / 79 / 77 / 108 |
| lock and version check, 4 runs | 438 / 387 / 456 / 500 | 438 / 387 / 456 / 500 |

With the lock, 227 to 291 of 1000 edits were refused under this load and had to be repeated. With one writer per record that does not happen.

Not proved: `Delete` under a lock, `Renew`, `ForceRelease`, `Locks`, keys of several columns, Win32, a network that breaks instead of a
process that ends, SQL Server newer than 2016. They are tests of slices 1 and 2.

## 7. Work in slices

| Slice | Content | Size |
|---|---|---|
| 1 | `uMicServerLockService` with lock, save, renew, release; `--row-lock`; SQL file; `Save` and `Delete` refuse; help, wiki, registry | M |
| 2 | version check on Firebird; `ForceRelease`, `Locks` | S |
| 3 | `OrderDesk\tiers`: actions `edit`, `renew`, `release`, answer 409 with the name; two clients shown | S |
| 4 | order and items under one lock (question 4) | S |
| later | client units (parked by the owner); SQL Server and SQLite, once services are generated for them | - |

New engine unit `DRagLint.FieldRepo.OrmLockService.pas`; small changes in `DataServiceGen`, `OrmGen`, `OrmUses`, `CLI.Repo`. No change of the
repository schema or the index. Slices 1 and 2 go out together. The ORM team is asked before slice 1 starts.

**Tests, written first:** output without the option is unchanged; the generated unit compiles in Win64 and Win32; every case of section
5; the race; the stress test with today's service as its control; a key of two columns; `Delete`; a killed process; a client in
another time zone; a missing `DL_ROW_LOCK` gives `rlsFailed` and a clear log line, never a save without protection. One Firebird at a time.

## 8. Questions only the owner can answer

| | Question | My default |
|---|---|---|
| 1 | May a project that switches this on get one extra table in its database? | yes, you run the SQL yourself |
| 2 | How long does a lock live without a sign of life? | 15 minutes, renewed while the user types |
| 3 | Saving without having opened the row for editing: allowed when nobody holds the row, or always refused? | allowed, so old code goes on working |
| 4 | Does opening an order also lock its items? | no; each row by itself until slice 4 |
| 5 | Who may break another user's lock? | nobody; only one's own. The project can name others in `MayForce` |
| 6 | Is it worth building now, if nobody shares records today? | yes, slices 1 and 2, after the other 2.15 work |
