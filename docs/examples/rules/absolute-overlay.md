---
rule: absolute-overlay
---

# absolute-overlay

Two names, one place in memory. A change to one changes the other, and the text of the second line does not show it. The result also depends on the order of the bytes.

## Wrong

```pascal
function LowWord(AValue: Integer): Word;
var
  Value: Integer;
  Words: array[0..1] of Word absolute Value;
begin
  Value := AValue;
  Result := Words[0];
end;
```

## Right

```pascal
function LowWord(AValue: Integer): Word;
begin
  Result := Word(AValue and $FFFF);
end;
```
