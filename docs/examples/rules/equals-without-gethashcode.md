---
rule: equals-without-gethashcode
---

# equals-without-gethashcode

A dictionary first asks for the hash code. Two articles with the same number give different ones, so the dictionary keeps both, and ContainsKey says no.

## Wrong

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(Obj: TObject): Boolean; override;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj is TArticle) and (TArticle(Obj).Number = FNumber);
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

## Delphi 5

Equals and GetHashCode came with Delphi 2009.
