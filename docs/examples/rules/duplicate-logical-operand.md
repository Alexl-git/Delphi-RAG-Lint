---
rule: duplicate-logical-operand
---

# duplicate-logical-operand

The same question twice. The second one should ask for the street; copy and paste. Addresses without a street get through.

## Wrong

```pascal
function IsComplete(const AName, AStreet, ATown: string): Boolean;
begin
  Result := (AName <> '') and (ATown <> '') and (ATown <> '');
  if not Result then
    Writeln('Incomplete: ', AStreet);
end;
```

## Right

```pascal
function IsComplete(const AName, AStreet, ATown: string): Boolean;
begin
  Result := (AName <> '') and (AStreet <> '') and (ATown <> '');
  if not Result then
    Writeln('Incomplete: ', AStreet);
end;
```
