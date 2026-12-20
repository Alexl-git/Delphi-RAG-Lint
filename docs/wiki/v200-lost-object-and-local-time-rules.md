# Lost objects and local time rules (2.0)

Three lint rules. Two find an object that is lost because the variable holding it is given another one; the third finds the
local wall clock used as a point in time. All three need a project index (`--db`): declared types and class ancestry come from
it. A lint without `--db` reports none of them.

```
drag-lint lint <unit.pas> --db <project.sqlite> --rule field-object-overwritten
drag-lint lint <unit.pas> --db <project.sqlite> --enable guarded-variable-reassigned,local-time-as-instant
drag-lint lint-all --db <project.sqlite> --enable guarded-variable-reassigned,local-time-as-instant
```

| rule | category | severity | default | fix | CWE |
|---|---|---|---|---|---|
| `field-object-overwritten` | resource-lifetime | warning | ON | no | CWE-401 |
| `guarded-variable-reassigned` | resource-lifetime | warning | OFF | no | CWE-401 |
| `local-time-as-instant` | bug-patterns | hint | OFF | no | - |

There is no autofix: whether the old object should be freed, kept in a second variable or copied into (`Assign`) is a decision
about the program.

## field-object-overwritten

A class field still holds an object the class made, and the code gives it a new one. The old object is never freed.

```pascal
constructor TOrder.Create;
begin
  inherited Create;
  FNotes := TStringList.Create;
end;

procedure TOrder.SetNotes(AValue: TStringList);
begin
  FNotes := AValue;     // reported: the list from Create is lost, and AValue now has two owners
end;                    // FNotes.Assign(AValue) is what was meant
```

It reports only with proof that an object is there:

* in one routine: an object created earlier in the same routine reaches the assignment, on every path, on one branch, or from
  the previous pass of a loop;
* across routines: the field is private, every constructor (or `FormCreate`, `DataModuleCreate`, `FrameCreate`,
  `AfterConstruction`) leaves a new object in it, and no other method frees or clears it; or the method that creates it runs at
  construction and is called again from another method of the class.

* through a `var` parameter: with the same proof that the object was made at construction, the field is passed to a routine the
  index binds with certainty and whose body puts a new object in the parameter without freeing, testing or passing on the old one,
  as in `Reader.Read(FNotes)`.

The class must free the field somewhere; that is what makes it the owner.

When several units declare a type of that name, the declarations in units the source uses count. A type no index knows (a vendor
unit outside the index) counts as a class only when the object is created without arguments and the class frees it.

Silent: the field is nil or was freed on every path before; it was freed on one path only (the rule cannot decide); an
interface, a record, a `TInterfacedObject`, `TCollectionItem` or form; a component created with an owner; a thread that frees
itself; a field that was tested, passed on or copied earlier in the same routine; `F := F.Next`; a field a property writes
directly; code under `with`, in a nested routine or in an anonymous method.

Not seen: an object an ancestor's constructor creates and the descendant replaces, a form created once by an event that fires
twice, a protected or public field across routines.

## guarded-variable-reassigned

The local variable a `try .. finally X.Free` guards is given another object inside the block. The `finally` frees whatever is in
X at the end, so the first object is never freed, or the block frees an object it did not create.

```pascal
List := TStringList.Create;
try
  List := LoadNames;      // reported: the first list is lost
  Show(List);
finally
  List.Free;
end;
```

Also reported: `X := nil; try for .. do X := TItem.Create; finally X.Free end` -- only the object of the last pass is freed.

The `finally` must free X whatever happened (`X.Free`, `FreeAndNil(X)`, also behind `if Assigned(X)`); a free behind another
condition is silent. The other silences are those of the rule above.

It ships OFF because the projects it was measured on hold no case of it, so there is no measured share of true reports yet.

## local-time-as-instant

`Now` is the local wall clock. When daylight saving time ends, one local hour happens twice; when it starts, one is skipped. A
local value alone does not say when something happened, and a difference of two of them can be an hour off. The rule reads only
the uses where that matters:

| use | example |
|---|---|
| elapsed time or a deadline across methods | `Now - FStart`, `SecondsBetween(Now, FStart)`, `if Now > FDeadline` where this unit fills the field from `Now` |
| labelled as UTC | `DateToISO8601(Now)`, `DateTimeToUnix(Now)`: their second parameter, `AInputIsUTC`, is True by default, so the result is wrong by the whole zone offset |
| stored | a dataset field, a query parameter, `DataSet['X']`, an ini or registry value |
| sent | a value of `TJSONObject.AddPair` |

`Now` may stand in a local variable that is assigned once.

Silent: a text for a person (a log line, a caption, a file name); `Date`; a format without an hour; whole days (`DaysBetween`,
`Now - F > 7`, `Trunc(Now - F)`); a value converted with `ToUniversalTime`; `AInputIsUTC = False`; a scheduled local time from
elsewhere; a unit that uses another routine named `Now`. Start and end in ONE routine are reported by `gettickcount-wraparound`.

Use a UTC clock for a point in time, and `TStopwatch` or `GetTickCount64` for a duration.

### The time source of the project

The lint config key `accepted_time_source` names the time functions the project uses on purpose: a string, or an array of
strings.

```json
{ "enabled": ["local-time-as-instant"], "accepted_time_source": ["Now"] }
{ "enabled": ["local-time-as-instant"], "accepted_time_source": "TServerClock.UtcNow" }
```

With `Now` in it, stored and sent local times are silent: local time is the project's convention. Elapsed times, deadlines and
values labelled as UTC still report, because those are wrong whatever the convention. Any other name is what the message
recommends.

## Measured

Every hit was read, or 12 random ones of each project with more than that. True = the code does what the rule says.

| source | `field-object-overwritten` | `guarded-variable-reassigned` | `local-time-as-instant` |
|---|---|---|---|
| a client and a server application (they share units) | 174 (the same 174 in both), all true: 58 setters, 58 copies, 58 reads through a `var` parameter | 0 | 2, true |
| a data loader | 0 | 0 | 12, true |
| an older inspection application | 0 | 0 | 40, true |
| drag-lint and its tools | 0 | 0 | 4, true (three are fixed) |
| a file copy tool | 0 | 0 | 1, the code already handles a clock that moves back |
| five open-source libraries and the RTL data units | 4, true | 0 | not run |
