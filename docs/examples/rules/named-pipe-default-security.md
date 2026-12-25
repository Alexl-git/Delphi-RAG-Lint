---
rule: named-pipe-default-security
units: Winapi.Windows
---

# named-pipe-default-security

With no security attributes the pipe gets the default access list, which lets every user on the machine read it.

## Wrong

```pascal
function OpenPipe: THandle;
begin
  Result := CreateNamedPipe('\\.\pipe\orders', PIPE_ACCESS_DUPLEX, PIPE_TYPE_BYTE,
    1, 4096, 4096, 0, nil);
end;
```

## Right

```pascal
function OpenPipe(const ASecurity: TSecurityAttributes): THandle;
begin
  Result := CreateNamedPipe('\\.\pipe\orders', PIPE_ACCESS_DUPLEX, PIPE_TYPE_BYTE,
    1, 4096, 4096, 0, @ASecurity);
end;
```
