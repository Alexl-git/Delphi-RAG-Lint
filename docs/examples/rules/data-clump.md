---
rule: data-clump
scope: project
---

# data-clump

Street, town and zip code always travel together. When the country is added, all routines change. A record has a name and grows in one place.

## Wrong

```pascal
procedure PrintLabel(const AStreet, ATown, AZip: string);
begin
  Writeln(AStreet, AZip, ATown);
end;

function IsComplete(const AStreet, ATown, AZip: string): Boolean;
begin
  Result := (AStreet <> '') and (ATown <> '') and (AZip <> '');
end;

function OneLine(const AStreet, ATown, AZip: string): string;
begin
  Result := AStreet + ', ' + AZip + ' ' + ATown;
end;
```

## Right

```pascal
type
  TAddress = record
    Street, Town, Zip: string;
  end;

procedure PrintLabel(const AAddress: TAddress);
begin
  Writeln(AAddress.Street, AAddress.Zip, AAddress.Town);
end;

function IsComplete(const AAddress: TAddress): Boolean;
begin
  Result := (AAddress.Street <> '') and (AAddress.Town <> '') and (AAddress.Zip <> '');
end;

function OneLine(const AAddress: TAddress): string;
begin
  Result := AAddress.Street + ', ' + AAddress.Zip + ' ' + AAddress.Town;
end;
```
