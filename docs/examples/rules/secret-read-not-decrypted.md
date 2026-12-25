---
rule: secret-read-not-decrypted
units: System.IniFiles
---

# secret-read-not-decrypted

A password read as it is was stored as it is. Everybody who can read the file has it.

## Wrong

```pascal
unit Settings;

interface

uses
  System.IniFiles;

function ReadPassword(AIni: TIniFile): string;

implementation

function ReadPassword(AIni: TIniFile): string;
begin
  Result := AIni.ReadString('database', 'Password', '');
end;

end.
```

## Right

```pascal
unit Settings;

interface

uses
  System.IniFiles;

function ReadPassword(AIni: TIniFile): string;

implementation

function Decrypt(const AText: string): string;
begin
  Result := AText;
end;

function ReadPassword(AIni: TIniFile): string;
begin
  Result := Decrypt(AIni.ReadString('database', 'Password', ''));
end;

end.
```
