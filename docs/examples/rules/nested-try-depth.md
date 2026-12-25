---
rule: nested-try-depth
units: System.Classes, System.SysUtils
---

# nested-try-depth

Four try levels in one routine make it unclear which handler gets which exception and in which order the blocks run.

## Wrong

```pascal
procedure CopyData;
var
  A, B, C: TStringList;
begin
  A := TStringList.Create;
  try
    B := TStringList.Create;
    try
      C := TStringList.Create;
      try
        try
          A.Add('x');
          B.Assign(A);
          C.Assign(B);
        except
          on E: EListError do
          begin
            Writeln(E.Message);
            raise;
          end;
        end;
      finally
        C.Free;
      end;
    finally
      B.Free;
    end;
  finally
    A.Free;
  end;
end;
```

## Right

```pascal
procedure FillLists(ASource, ATarget, ACopy: TStrings);
begin
  ASource.Add('x');
  ATarget.Assign(ASource);
  ACopy.Assign(ATarget);
end;

procedure CopyData;
var
  A, B, C: TStringList;
begin
  B := nil;
  C := nil;
  A := TStringList.Create;
  try
    B := TStringList.Create;
    C := TStringList.Create;
    FillLists(A, B, C);
  finally
    C.Free;
    B.Free;
    A.Free;
  end;
end;
```
