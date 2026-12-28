program SkinApp;

uses
  Vcl.Forms,
  Vcl.Themes,
  uSkinned in 'uSkinned.pas' {Skinned};

begin
  TStyleManager.TrySetStyle('Carbon'); // HitStyle
  TStyleManager.TrySetStyle('Windows'); // OkWindowsStyle
  Application.CreateForm(TSkinned, Skinned);
  Application.Run;
end.
