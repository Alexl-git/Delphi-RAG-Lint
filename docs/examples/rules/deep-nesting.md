---
rule: deep-nesting
---

# deep-nesting

At the sixth level nobody remembers what the first one asked. Leave early and give the inner loop a name of its own, and the work stands at the left.

## Wrong

```pascal
procedure CopyWords(AActive: Boolean);
var
  Line: string;
  I: Integer;
begin
  if AActive then
    while not Eof do
    begin
      Readln(Line);
      if Line <> '' then
        for I := 1 to Length(Line) do
          if Line[I] > ' ' then
          begin
            Write(Line[I]);
            if Line[I] = ';' then
              Writeln;
          end;
    end;
end;
```

## Right

```pascal
procedure WriteLine(const ALine: string);
var
  Letter: Char;
begin
  for Letter in ALine do
    if Letter > ' ' then
    begin
      Write(Letter);
      if Letter = ';' then
        Writeln;
    end;
end;

procedure CopyWords(AActive: Boolean);
var
  Line: string;
begin
  if not AActive then
    Exit;
  while not Eof do
  begin
    Readln(Line);
    WriteLine(Line);
  end;
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.
