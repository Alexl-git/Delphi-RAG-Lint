program OptionsPagesHarness;
{ The settings pages of the plugin without an IDE; the cases are in OptionsPagesCases. Args: <rules-sample.json> <empty work folder>. }
{$APPTYPE CONSOLE}
uses
  Vcl.Forms,
  OptionsPagesCases in 'OptionsPagesCases.pas';

begin
  Application.Initialize;
  var Failed: Integer:= RunCases(ParamStr(1), ParamStr(2));
  Writeln('FAILED: ', Failed);
  if Failed > 0 then Halt(1);
end.
