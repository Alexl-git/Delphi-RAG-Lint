---
rule: guarded-variable-reassigned
scope: project
---

# guarded-variable-reassigned

The finally block frees only the object that the variable holds at the end. The first one is never freed.

## Wrong

```pascal
type
  TNames = class
  private
    FCount: Integer;
    FLast: string;
  public
    procedure Add(const AName: string);
    property Count: Integer read FCount;
    property Last: string read FLast;
  end;

procedure TNames.Add(const AName: string);
begin
  Inc(FCount);
  FLast := AName;
end;

procedure Build;
var
  Names: TNames;
begin
  Names := TNames.Create;
  try
    Names.Add('a');
    Names := TNames.Create;
    Names.Add('b');
  finally
    Names.Free;
  end;
end;
```

## Right

```pascal
type
  TNames = class
  private
    FCount: Integer;
    FLast: string;
  public
    procedure Add(const AName: string);
    property Count: Integer read FCount;
    property Last: string read FLast;
  end;

procedure TNames.Add(const AName: string);
begin
  Inc(FCount);
  FLast := AName;
end;

procedure Build;
var
  Names: TNames;
begin
  Names := TNames.Create;
  try
    Names.Add('a');
    Names.Add('b');
  finally
    Names.Free;
  end;
end;
```
