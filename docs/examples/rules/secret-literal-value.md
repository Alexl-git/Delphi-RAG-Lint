---
rule: secret-literal-value
units: System.SysUtils
---

# secret-literal-value

A key in the source is in every copy of the repository and in the exe. Removing it later does not help: it has to be revoked.

## Wrong

```pascal
function AccessKeyId: string;
begin
  Result := 'AKIAQ7M2XK4PLD9RT5VB';
end;
```

## Right

```pascal
function AccessKeyId: string;
begin
  Result := GetEnvironmentVariable('AWS_ACCESS_KEY_ID');
end;
```
