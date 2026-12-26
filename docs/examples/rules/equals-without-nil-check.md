---
rule: equals-without-nil-check
---

# equals-without-nil-check

Everybody may call Equals with nil or with another object. The cast then reads memory that is no article: an access violation, or a wrong yes.

## Wrong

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
  Result := TArticle(Obj).Number = FNumber;
end;

function TArticle.GetHashCode: Integer;
begin
  Result := FNumber;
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

`strict private` came with Delphi 2005. In older versions write `private`.
