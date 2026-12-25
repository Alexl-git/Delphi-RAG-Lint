---
rule: ssh-host-key-not-checked
---

# ssh-host-key-not-checked

Without the check of the host key any machine that answers is taken for the server, and it receives the password.

## Wrong

```pascal
function Command(const AHost: string): string;
begin
  Result := 'ssh -o StrictHostKeyChecking=no ' + AHost;
end;
```

## Right

```pascal
function Command(const AHost: string): string;
begin
  Result := 'ssh -o StrictHostKeyChecking=yes ' + AHost;
end;
```
