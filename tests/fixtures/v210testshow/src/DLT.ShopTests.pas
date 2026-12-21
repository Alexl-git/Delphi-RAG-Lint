unit DLT.ShopTests;

interface

type
  TShopTests = class
  public
    [Test]
    procedure TotalWorks;
    [Test]
    procedure RefundWorks;
  end;

implementation

uses
  DLT.Shop;

procedure TShopTests.TotalWorks;
begin
  var S:= TShop.Create;
  S.Total(1, 2);
end;

procedure TShopTests.RefundWorks;
begin
  var S:= TShop.Create;
  S.Refund(1, 2);
end;

end.
