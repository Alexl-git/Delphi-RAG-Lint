---
rule: waitfor-result-ignored
units: System.SysUtils, System.SyncObjs
---

# waitfor-result-ignored

WaitFor also returns when the time is up. Code that does not look at the result goes on as if the data had arrived.

## Wrong

```pascal
const
  TimeoutMs = 5000;

procedure ProcessWhenReady(AReady: TEvent; const AProcess: TProc);
begin
  AReady.WaitFor(TimeoutMs);
  AProcess();
end;
```

## Right

```pascal
const
  TimeoutMs = 5000;

// False: the data did not arrive in time and nothing was processed.
function ProcessWhenReady(AReady: TEvent; const AProcess: TProc): Boolean;
begin
  Result := AReady.WaitFor(TimeoutMs) = wrSignaled;
  if Result then
    AProcess();
end;
```

## Delphi 5

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
