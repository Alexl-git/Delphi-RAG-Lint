---
rule: too-many-parameters
---

# too-many-parameters

A call with many arguments is easy to get wrong, above all when neighbours have the same type. A record names each value.

## Wrong

```pascal
procedure PrintLabel(const AName, AStreet, ACity, AZip, ACountry, APhone, AMail, ANote: string);
begin
  Writeln(AName, AStreet, ACity, AZip, ACountry, APhone, AMail, ANote);
end;
```

## Right

```pascal
type
  TContact = record
    Name, Street, City, Zip, Country, Phone, Mail, Note: string;
  end;

procedure PrintLabel(const AContact: TContact);
begin
  Writeln(AContact.Name, AContact.Street, AContact.City, AContact.Zip, AContact.Country,
    AContact.Phone, AContact.Mail, AContact.Note);
end;
```
