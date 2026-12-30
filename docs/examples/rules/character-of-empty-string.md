---
rule: character-of-empty-string
---

# character-of-empty-string

An empty string has no first character. `S[1]` then reads from address 0 and is an access violation, or a range error with range checks on. The usual victim is a routine that worked for years until somebody left a field blank.

Off by default: 19 of 34 findings read in 15 code bases were right (56 %). In the others the text cannot be empty, and the reason stands in another routine.

## Wrong

```pascal
function IsComment(const ALine: string): Boolean;
begin
  Result := ALine[1] = '#';
end;
```

## Right

```pascal
function IsComment(const ALine: string): Boolean;
begin
  Result := (ALine <> '') and (ALine[1] = '#');
end;
```
