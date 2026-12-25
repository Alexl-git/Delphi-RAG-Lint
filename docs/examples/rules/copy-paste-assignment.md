---
rule: copy-paste-assignment
---

# copy-paste-assignment

The third line was copied from the second and changed on one side only. Every address gets its town as its zip code.

## Wrong

```pascal
type
  TAddress = record
    Street, Town, Zip: string;
  end;

procedure CopyAddress(const ASource: TAddress; var ATarget: TAddress);
begin
  ATarget.Street := ASource.Street;
  ATarget.Town := ASource.Town;
  ATarget.Zip := ASource.Town;
end;
```

## Right

```pascal
type
  TAddress = record
    Street, Town, Zip: string;
  end;

procedure CopyAddress(const ASource: TAddress; var ATarget: TAddress);
begin
  ATarget.Street := ASource.Street;
  ATarget.Town := ASource.Town;
  ATarget.Zip := ASource.Zip;
end;
```
