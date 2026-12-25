---
rule: cleartext-credential-storage
units: System.IniFiles
---

# cleartext-credential-storage

Everybody who can read the file, or a backup of it, has the password. Keep the user name and ask for the password, or let Windows encrypt it (CryptProtectData).

## Wrong

```pascal
procedure SaveLogin(ASettings: TIniFile; const AUser, APassword: string);
begin
  ASettings.WriteString('Login', 'User', AUser);
  ASettings.WriteString('Login', 'Password', APassword);
end;
```

## Right

```pascal
// The password is not stored: the login window asks for it.
procedure SaveLogin(ASettings: TIniFile; const AUser: string);
begin
  ASettings.WriteString('Login', 'User', AUser);
end;
```
