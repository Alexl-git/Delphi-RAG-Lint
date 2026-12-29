unit Fixture;

interface

uses
  System.SysUtils;

type
  TItem = class
  end;
  TItemClass = class of TItem;
  TOuter = class
  public type
    TInner = class
    end;
  end;
  TPair<T> = class
  end;
  TBase = class
  private
    FBaseClass: TItemClass;
  public
    property BaseClass: TItemClass read FBaseClass write FBaseClass;
  end;
  TBox = class(TBase)
  private
    FItemClass: TItemClass;
  public
    function Kind: TItemClass;
    function Values(AItem: TObject; ABox: TBox; AClass: TItemClass): string;
    function Types(AItem: TObject): string;
    property ItemClass: TItemClass read FItemClass write FItemClass;
  end;

procedure Run;

implementation

var
  GClass: TItemClass = TItem;

function TBox.Kind: TItemClass;
begin
  Result:= FItemClass;
end;

{ a class reference: `is not` takes only the name of a class }
function TBox.Values(AItem: TObject; ABox: TBox; AClass: TItemClass): string;
begin
  Result:= '';
  if not (AItem is ABox.ItemClass) then Result:= Result + '1';
  if not (AItem is ItemClass) then Result:= Result + '2';
  if not (AItem is FItemClass) then Result:= Result + '3';
  if not (AItem is BaseClass) then Result:= Result + '4';
  if not (AItem is AClass) then Result:= Result + '5';
  if not (AItem is GClass) then Result:= Result + '6';
  if not (AItem is Kind) then Result:= Result + '7';
  if not (AItem is Self.FItemClass) then Result:= Result + '8';
end;

function TBox.Types(AItem: TObject): string;
begin
  Result:= '';
  if not (AItem is TItem) then Result:= Result + 'a';
  if not (AItem is Fixture.TItem) then Result:= Result + 'b';
  if not (AItem is TOuter.TInner) then Result:= Result + 'c';
  if not (AItem is TPair<Integer>) then Result:= Result + 'd';
  { a class of a unit that no index knows }
  if not (AItem is Exception) then Result:= Result + 'e';
end;

procedure Run;
begin
  var Box: TBox:= TBox.Create;
  var Item: TObject:= TItem.Create;
  try
    Box.ItemClass:= TItem;
    Box.BaseClass:= TItem;
    Writeln(Box.Values(Item, Box, TItem), '/', Box.Types(Item));
    Writeln(Box.Values(Box, Box, TItem), '/', Box.Types(Box));
  finally
    Item.Free;
    Box.Free;
  end;
end;

end.