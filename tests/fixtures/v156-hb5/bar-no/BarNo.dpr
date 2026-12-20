program BarNo;

{ Fixture of DLTester twin DLT.T2l1.Hb, R2: the twin of bar-yes with the two statements swapped -> NO (b-first). }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas';

begin
  Application.Initialize;
  Application.Run;
  LoadConfig;
end.
