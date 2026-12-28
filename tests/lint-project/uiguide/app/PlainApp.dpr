program PlainApp;

uses
  Vcl.Forms,
  Vcl.Themes,
  uKeys in 'uKeys.pas' {Keys};

begin
  TStyleManager.TrySetStyle('Carbon'); // OkNoSkins
  Application.CreateForm(TKeys, Keys);
  Application.Run;
end.
