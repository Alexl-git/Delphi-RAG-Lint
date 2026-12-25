---
rule: secret-in-config-file
scope: project
---

# secret-in-config-file

A token in a configuration file next to the sources goes into the repository and every copy of it. Removing it later does not help: it has to be revoked.

## Wrong

```pascal
function ConfigFileName: string;
begin
  Result := 'deploy.ini';
end;
```

```ini
[aws]
access_key_id=AKIAQ7M2XK4PLD9RT5VB
```

## Right

```pascal
function ConfigFileName: string;
begin
  Result := 'deploy.ini';
end;
```

```ini
[aws]
; taken from the environment variable AWS_ACCESS_KEY_ID
access_key_id=
```
