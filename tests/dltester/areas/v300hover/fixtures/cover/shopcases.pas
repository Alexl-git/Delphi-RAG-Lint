unit shopcases;

{ DUnitX tests known by their attribute only: neither the file nor the class is named after a test. }

interface

uses
  shop;

type
  [TestFixture]
  TShopping = class
  public
    procedure Fill(pCart: TCart);
    [Test]
    procedure AddsAnItem;
    [Test]
    [TestCase('one', '1')]
    procedure KnowsTheTotal(pItem: Integer);
  end;

implementation

{ no test: a helper of the two tests }
procedure TShopping.Fill(pCart: TCart);
begin
  pCart.Add(1);
end;

procedure TShopping.AddsAnItem;
begin
  var Cart: TCart:= TCart.Create;
  Fill(Cart);
  Cart.Free;
end;

procedure TShopping.KnowsTheTotal(pItem: Integer);
begin
  var Cart: TCart:= TCart.Create;
  Writeln(Cart.Total);
  Cart.Free;
end;

end.
