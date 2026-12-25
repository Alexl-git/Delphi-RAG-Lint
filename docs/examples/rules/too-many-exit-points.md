---
rule: too-many-exit-points
---

# too-many-exit-points

With many exits it is hard to see which conditions lead where, and a clean-up step added at the end is easily skipped.

## Wrong

```pascal
function Problem(const AName, AStreet, ACity, AZip, ACountry: string): string;
begin
  if AName = '' then Exit('name');
  if AStreet = '' then Exit('street');
  if ACity = '' then Exit('city');
  if AZip = '' then Exit('zip');
  if ACountry = '' then Exit('country');
  if AName = ACity then Exit('same');
  Result := '';
end;
```

## Right

```pascal
function Problem(const AName, AStreet, ACity, AZip, ACountry: string): string;
begin
  Result := '';
  if AName = '' then
    Result := 'name'
  else if AStreet = '' then
    Result := 'street'
  else if ACity = '' then
    Result := 'city'
  else if AZip = '' then
    Result := 'zip'
  else if ACountry = '' then
    Result := 'country'
  else if AName = ACity then
    Result := 'same';
end;
```

## Delphi 5

`Exit(Value)` came with Delphi 2009; in Delphi 5 assign Result and call Exit.
