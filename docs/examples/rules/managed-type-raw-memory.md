---
rule: managed-type-raw-memory
---

# managed-type-raw-memory

FillChar overwrites the string pointer without releasing the string. The memory leaks, and copying such a record with Move later ends in an access violation.

## Wrong

```pascal
type
  TPerson = record
    Name: string;
    Age: Integer;
  end;

procedure Reset(var APerson: TPerson);
begin
  FillChar(APerson, SizeOf(APerson), 0);
end;
```

## Right

```pascal
type
  TPerson = record
    Name: string;
    Age: Integer;
  end;

procedure Reset(var APerson: TPerson);
begin
  APerson := Default(TPerson);
end;
```

## Delphi 5

Default came with Delphi 2009. In Delphi 5 call Finalize(APerson) before FillChar.
