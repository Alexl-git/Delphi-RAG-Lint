---
rule: equals-constant-result
---

# equals-constant-result

All articles are equal, says this class. A list finds the first one whatever you look for, and a dictionary keeps only one.

## Wrong

```pascal
type
  TArticle = class
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := True;
end;

function TArticle.GetHashCode: Integer;
begin
  Result := 1;
end;
```

## Right

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj is TArticle) and (TArticle(Obj).Number = FNumber);
end;

function TArticle.GetHashCode: Integer;
begin
  Result := FNumber;
end;
```
