---
rule: secret-value-in-config-file
scope: project
---

# secret-value-in-config-file

A password in a configuration file next to the sources goes into the repository and every copy of it.

## Wrong

```pascal
function ConfigFileName: string;
begin
  Result := 'deploy.ini';
end;
```

```ini
[database]
password=Sup3r-Secret-9731
```

## Right

```pascal
function ConfigFileName: string;
begin
  Result := 'deploy.ini';
end;
```

```ini
[database]
; the installer asks for the password and stores it in the credential manager
password=
```
