---
rule: discarded-effect-free-result
scope: project
---

# discarded-effect-free-result

The function only calculates and gives the answer back; here nobody takes it. The text still has its blanks.

## Wrong

```pascal
function WithoutStar(const AText: string): string;
begin
  Result := '';
  if AText <> '*' then
    Result := AText;
end;

function CleanName(const AName: string): string;
begin
  Result := AName;
  WithoutStar(Result);
end;
```

## Right

```pascal
function WithoutStar(const AText: string): string;
begin
  Result := '';
  if AText <> '*' then
    Result := AText;
end;

function CleanName(const AName: string): string;
begin
  Result := WithoutStar(AName);
end;
```
