# Data-sized allocations, open kernel objects, unchecked privileged actions

Five security rules (2.0). Four read one unit; the last one reads the project index and stays silent until the project
configuration names its check routines and its privileged actions. No index change, no re-parse.

| rule | severity | default | fix | CWE | OWASP |
|---|---|---|---|---|---|
| `alloc-size-from-data` | warning | ON | no | CWE-789, CWE-770 | A04:2021 |
| `decompress-without-limit` | warning | **OFF** | no | CWE-409 | A04:2021 |
| `world-access-dacl` | warning | ON | no | CWE-732 | A01:2021 |
| `named-pipe-default-security` | warning, hint for an inbound pipe | ON | no | CWE-276 | A01:2021 |
| `privileged-action-without-check` | warning | **OFF**, needs configuration | no | CWE-862 | A01:2021 |

```
drag-lint lint <unit.pas> --rule alloc-size-from-data
drag-lint lint-all --db <project.sqlite> --rule world-access-dacl
drag-lint lint-all --db <project.sqlite> --rule privileged-action-without-check
```

None has an automatic fix: the right limit, the right users and the right check are decisions of the project.

## alloc-size-from-data

```pascal
AStream.ReadBuffer(Len, SizeOf(Len));
SetLength(Buf, Len);                    // reported: a damaged or hostile length asks for gigabytes
```

Reported: `SetLength`, `GetMem`, `AllocMem`, `ReallocMem`, `GetMemory`, `GlobalAlloc`, `LocalAlloc`, and `X.Size := N` /
`X.SetSize(N)` of a declared stream, when the size was read in the same routine

* by a read function without arguments (`Reader.ReadInt32`, `ReadInteger`, `ReadCardinal`, ..), directly or through a variable;
* into a 32 or 64 bit variable by `.Read`, `.ReadBuffer`, `.ReadData`, `ReadFile`, `BlockRead`;
* into a record by one of those calls, when the size is a 32 or 64 bit field of it (`Hdr.PayloadLength`);

and nothing between the read and the allocation limits it. `if Len > 0` and `if Len <= 0` are no upper limit.

Silent: a comparison with anything but 0 or 1 (a constant, `Stream.Size - Stream.Position`, an expected size), a `case` on the
value, `Min(..)`, a mask, the value or its record handed to another routine (it may check it), a value changed since, a type of
16 bits or less, the size of the stream itself. The rule does not follow a size from one routine to another.

The fix: compare with the largest size you accept, or with the bytes that are left, before the allocation.

## decompress-without-limit

`ZDecompress`, `ZDecompressStr`, `ZDecompressStream`, and `CopyFrom(Z)` / `CopyFrom(Z, 0)` / `LoadFromStream(Z)` where Z is a
`TZDecompressionStream`, in a unit that uses a zlib unit. These calls have no limit on the output, so a few kilobytes of input
can expand to gigabytes. A loop that reads blocks is silent.

OFF because the rule cannot see where the data comes from: a file the program wrote itself is no risk. Turn it on for a program
that expands data it receives.

## world-access-dacl

* `SetSecurityDescriptorDacl(@SD, True, nil, False)`: a NULL DACL, full access for everyone. With `False` as the second argument
  there is no access list at all, the default one applies, and the rule is silent.
* An SDDL text that allows Everyone (`WD`, `S-1-1-0`) or Anonymous (`AN`, `S-1-5-7`) to write, change or fully control the
  object: `D:(A;;GA;;;WD)`, `D:NO_ACCESS_CONTROL`. A read-only or deny entry is silent.
* `BuildExplicitAccessWithName(@EA, 'EVERYONE', GENERIC_ALL, SET_ACCESS, ..)`.

The fix: `D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;GA;;;<SID of the user>)`, or no descriptor at all for the default one.

## named-pipe-default-security

`CreateNamedPipe` with `nil` security attributes, or with `@SA` where the routine sets `SA.lpSecurityDescriptor := nil`. The
default descriptor of a named pipe gives full control to SYSTEM, administrators and the creator, and READ access to every user and
the anonymous one. For a pipe that only receives (`PIPE_ACCESS_INBOUND`) other users therefore cannot write, and the finding is
a hint: what is left is that another process can create the name first.

The fix: pass security attributes that name the users who may connect, and add `FILE_FLAG_FIRST_PIPE_INSTANCE` to the first
instance.

## privileged-action-without-check

Reports a call of a privileged action that an entry routine reaches with no check on the way. Only the project knows which
routines are privileged and what a check is, so the rule needs the `authorization` block of `drag-lint-lint.json`, and the rule
itself must be on:

```json
{
  "enabled": ["privileged-action-without-check"],
  "authorization": {
    "checks":   ["RequireRole", "TSession.IsAdmin", "RequiresRole"],
    "actions":  ["TStore.DeleteAll", "Backup*"],
    "handlers": ["TCommands.cmd*"]
  }
}
```

| key | meaning |
|---|---|
| `checks` | routines, flags (fields, properties) and attributes that check the rights of the caller. Required. |
| `actions` | routines of the project that only a checked caller may reach. Required. |
| `handlers` | optional: report only paths that start in one of these routines. |

`*` and `?` are wildcards and case is ignored. A name without a dot is compared with the last part of the routine name, a name
with a dot with the end of the qualified name. Without `checks` or without `actions` the rule reports nothing.

The rule follows the callers in the index from the call of the action up to a routine nobody calls (an event or command handler).
A path is guarded when, before the call, one of its routines

* calls or reads a configured check, or calls a routine that does (three levels deep);
* carries a configured attribute, on the method or on its class.

An action that checks for itself is never reported. A call from one action to another is judged where the outer one is called.

Silent because it cannot be decided: a routine whose callers the index cannot name, a call ring, a chain of more than twelve
routines, a routine passed on as an argument (who runs it is not known), a path that starts in a constructor or destructor. A check in ANY branch before the call counts as a check, so the rule
can miss a path, but a reported path has no check on it that the index knows of. An action declared in a library is not followed:
name the project routine that calls it.
