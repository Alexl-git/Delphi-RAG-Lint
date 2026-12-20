program Shop;

uses
  Vcl.Forms,
  Shop.Login in 'ui\Shop.Login.pas' {LoginForm},
  Shop.Main in 'ui\Shop.Main.pas' {MainForm},
  Shop.Orders in 'core\Shop.Orders.pas',
  Shop.Prices in 'core\Shop.Prices.pas',
  Shop.Stock in 'core\Shop.Stock.pas',
  Shop.Tables in 'data\Shop.Tables.pas',
  Shop.Types in 'Shop.Types.pas';

begin
  Application.Initialize;
  Application.CreateForm(TLoginForm, LoginForm);
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
