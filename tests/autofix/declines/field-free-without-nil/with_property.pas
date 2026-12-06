unit with_property;

{ field-free-without-nil, fixer decline (v167 TAILS167B B3): inside a `with` body
  the name FCache binds to the PROPERTY TOther.FCache, not to the field
  TOwner.FCache the rule names. FreeAndNil(FCache) still compiles there (the
  const [ref] argument gets a temporary) and frees the object without running
  SetCache, so TOther keeps a dangling reference. The fixer must leave the line
  alone; the rule may still report it. }

interface

uses
  System.Classes, System.SysUtils;

type
  TOther = class
  private
    FInner: TStringList;
    function GetCache: TStringList;
    procedure SetCache(AValue: TStringList);
  public
    property FCache: TStringList read GetCache write SetCache;
  end;

  TOwner = class
  private
    FCache: TStringList;
    FOther: TOther;
  public
    procedure DropWith;
  end;

implementation

function TOther.GetCache: TStringList;
begin
  Result:= FInner;
end;

procedure TOther.SetCache(AValue: TStringList);
begin
  FInner:= AValue;
end;

procedure TOwner.DropWith;
begin
  with FOther do
    FCache.Free;
end;

end.