program Shop;

uses
  Vcl.Forms,
  uShopData in 'uShopData.pas' {ShopData: TDataModule},
  uShopMain in 'uShopMain.pas' {ShopMain},
  iORDERS in 'iORDERS.pas',
  uORDERS in 'uORDERS.pas',
  uORDERS_SERVER in 'uORDERS_SERVER.pas';

begin
  Application.CreateForm(TShopData, ShopData);
  Application.CreateForm(TShopMain, ShopMain);
  Application.Run;
end.
