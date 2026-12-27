---
rule: result-record-field-not-set
scope: project
---

# result-record-field-not-set

The compiler warns when a function sets no field at all; one field is enough to silence it. The others keep what was on the stack, so the caller sees a count that changes from run to run.

## Wrong

```pascal
type
  TSearchAnswer = record
    IsFound: Boolean;
    Position: Integer;
  end;

function FindText(const AText, APart: string): TSearchAnswer;
begin
  Result.IsFound := Pos(APart, AText) > 0;
  if Result.IsFound then
    Result.Position := Pos(APart, AText);
end;

function NextStart(const AText, APart: string): Integer;
begin
  Result := FindText(AText, APart).Position + 1;
end;
```

## Right

```pascal
type
  TSearchAnswer = record
    IsFound: Boolean;
    Position: Integer;
  end;

function FindText(const AText, APart: string): TSearchAnswer;
begin
  Result.Position := Pos(APart, AText);
  Result.IsFound := Result.Position > 0;
end;

function NextStart(const AText, APart: string): Integer;
begin
  Result := FindText(AText, APart).Position + 1;
end;
```
