---
rule: hardcoded-credential
---

# hardcoded-credential

A password in the source can be read from the executable and from the version history. It cannot be changed without a new release.

## Wrong

```pascal
type
  TSettings = record
    Password: string;
  end;

procedure FillDefaults(var ASettings: TSettings);
begin
  ASettings.Password := 'Summer2024!';
end;
```

## Right

```pascal
type
  TSettings = record
    Password: string;
  end;

procedure FillDefaults(var ASettings: TSettings; const AStoredPassword: string);
begin
  ASettings.Password := AStoredPassword;
end;
```
