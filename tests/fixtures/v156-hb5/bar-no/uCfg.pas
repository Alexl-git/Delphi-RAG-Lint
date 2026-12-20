unit uCfg;

{ Fixture of DLTester twin DLT.T2l1.Hb (preset before-app-run): the configuration load the program must run
  before Application.Run. }

interface

var
  GCfg: Integer;

procedure LoadConfig;

implementation

procedure LoadConfig;
begin
  GCfg:= 1;
end;

end.
