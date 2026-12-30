---
rule: character-of-empty-string
---

# character-of-empty-string

An empty string has no first character. `S[1]` then reads from address 0 and is an access violation, or a range error with range checks on. The usual victim is a routine that worked for years until somebody left a field blank.

Off by default: 15 of 26 findings read in 10 code bases were right (58 %). In the others the text cannot be empty, and the reason is no test in the code: the name of a font or of a registry key, a text the program itself stored. With `--db` a parameter is not reported when every caller is known and passes a text it tested.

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
