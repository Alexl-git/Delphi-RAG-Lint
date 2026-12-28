# Rules about calls of Windows and the RTL

Since 2.11. Seven rules without an autofix. Each of them reports a call that compiles, works on the computer of the developer, and does something else than the
line seems to say. Switch one on with `--enable <id>` or in the configuration, or run it alone:

```text
drag-lint lint-all --db App.sqlite --rule process-handles-not-closed
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Default | Reports |
|---|---|---|---|
| `file-read-locks-others` | warning | **ON** | a file opened with `fmOpenRead` and no share mode |
| `registry-read-needs-admin` | warning | **ON** | a key of the machine opened with write access and only read |
| `process-handles-not-closed` | warning | OFF | `CreateProcess` whose process or thread handle nobody closes |
| `handle-tested-wrongly` | warning | OFF | the result of `CreateFile` tested against 0, that of `CreateMutex` against `INVALID_HANDLE_VALUE` |
| `count-never-negative` | warning | OFF | `Count >= 0`, `Length(S) < 0` |
| `indexof-skips-first` | warning | OFF | `List.IndexOf(X) > 0` |
| `key-state-tested-wrongly` | warning | OFF | `GetKeyState(VK_SHIFT) <> 0` |

All of them run in `lint` and in `lint-all`. A routine of the project that has the name of a Windows or RTL routine is not taken for it when the
index knows the call.

## file-read-locks-others

`fmOpenRead` is only the access. The share mode is the other half of the number, and 0 there means that nobody else gets the file. Two faults follow: another
program, or a second copy of this one, gets a sharing error while the file is open; and this line fails when another program has the file open for reading,
such as an editor or a virus scanner. Write `fmOpenRead or fmShareDenyWrite`. For a file that another program still writes, take `fmShareDenyNone`.

`TFileStream.Create`, `TBufferedFileStream.Create` and `FileOpen` are looked at. Silent when the same routine wrote the file before, under the same name:
such a file belongs to the routine. Silent also in test code, which reads its own data.

## registry-read-needs-admin

`TRegistry.Create` without a parameter asks for `KEY_ALL_ACCESS`, and `OpenKey` uses that also when the code only reads. An ordinary user has no such right below
`HKEY_LOCAL_MACHINE` and `HKEY_CLASSES_ROOT`: `OpenKey` returns False, and the program goes on as if the value were not there. `OpenKeyReadOnly` or
`TRegistry.Create(KEY_READ)` helps.

The object is a local variable or the subject of a `with`. Silent when the routine writes or deletes with it, sets `Access`, or gives the object to another
routine, and for the root key itself (`OpenKey('', False)`).

## process-handles-not-closed

Both handles of `TProcessInformation` belong to the caller, also when nobody uses them and when the started program has ended. The usual slip is to wait for
`hProcess` and to close only that one. The message names the handle that is left.

The record is a local variable. Silent when the record or the handle goes to another routine, into another variable or into the result, and for a `var` parameter: the
caller closes it then.

## handle-tested-wrongly

`CreateFile`, `FileOpen`, `FileCreate`, `FindFirstFile`, `CreateNamedPipe` and `CreateToolhelp32Snapshot` return `INVALID_HANDLE_VALUE` when they fail. `CreateMutex`,
`CreateEvent`, `OpenProcess`, `CreateFileMapping` and `LoadLibrary` return 0. The test can stand on the call itself or on the variable that got the handle.

Silent when the code between the call and the test, or the same condition, looks at the right value too. `> 0` is reported for an unsigned type only: in an
`Integer` a failed call is -1, and the test is right.

## count-never-negative

`Count` of a list class of the RTL and `Length` are never below 0. So `>= 0` and `<> -1` are always true, `< 0` and `= -1` never. `Count` of another class is not
looked at: it may say -1 for "not known yet".

## indexof-skips-first

`IndexOf`, `IndexOfName` and `IndexOfObject` of a list count from 0. `> 0`, `>= 1`, `<= 0` and `< 1` treat the first entry as not found. The type of the list must be known.
`IndexOf` of a string is not looked at: `S.IndexOf('.') > 0` can mean "a dot, but not as the first character".

## key-state-tested-wrongly

`GetKeyState` returns two facts in one number: the sign says that the key is down, the lowest bit changes with every press. `<> 0` is also true for a key
that was pressed once and is up. `GetAsyncKeyState` sets its lowest bit for a key that was pressed since the last call. Compare with `< 0`, or use
`and $8000`. The lamp of Caps Lock, Num Lock, Scroll Lock and Insert is the lowest bit; `GetKeyState` of these keys is silent.

## Measured

Twenty-three indexes of code bases: applications, open source libraries, the demos and sources that come with RAD Studio, and drag-lint. "Read" is the number of
findings compared with the source. Copies of one line are counted once.

| Rule | Findings | Read | Right |
|---|---|---|---|
| `file-read-locks-others` | 76 in 14 code bases | 76 | 65. The other 11 open a file of the program itself or a sample file that nobody else uses |
| `registry-read-needs-admin` | 36 in 5 code bases | 36 | all |
| `process-handles-not-closed` | 11 in 4 code bases | 11 | all; 7 of them close neither handle, 4 forget the thread |
| `handle-tested-wrongly` | 9 in 6 code bases | 9 | all; in 2 of them the call cannot fail there or the wrong test does no harm |
| `count-never-negative` | 3 in 2 code bases | 3 | the comparison is always true each time; in 2 of them another condition of the line decides |
| `indexof-skips-first` | 4 in 3 code bases | 4 | all |
| `key-state-tested-wrongly` | 5 in 2 code bases | 5 | all |

A rule is on by default when at least 20 findings were read and 80 % of them were right. The five others find too seldom for that figure, not too much.

## Not built

More ideas were counted and dropped. *The same costly call twice in one routine*: the better call binding of 2.10 removes four doubtful places of 65 in five code bases
and adds none; at most six are real. *A date format with minutes and months exchanged*, *a leap day made for every year*, *IOResult read twice*: no case. *An untrimmed
buffer of GetTempPath*, *a pointer moved by SizeOf twice*, *the attribute of a file compared with `=`*: one to five true cases in 31,000 files, most of
the rest right as it stands. *The same target assigned twice*: 534 places, nearly all on purpose.