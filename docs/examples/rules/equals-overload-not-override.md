---
rule: equals-overload-not-override
scope: project
---

# equals-overload-not-override

The list calls Equals(TObject), and this class did not change that one. Your method is never used, and equal articles count as different.

## Wrong

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(AOther: TArticle): Boolean;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(AOther: TArticle): Boolean;
begin
  Result := (AOther <> nil) and (AOther.Number = FNumber);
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
