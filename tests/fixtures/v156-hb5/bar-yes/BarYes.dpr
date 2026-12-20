program BarYes;

{ Fixture of DLTester twin DLT.T2l1.Hb, R1: LoadConfig is a top-level statement before Application.Run -> YES. }

uses
  Vcl.Forms,
  uCfg in 'uCfg.pas';

begin
  Application.Initialize;
  LoadConfig;
  Application.Run;
end.
