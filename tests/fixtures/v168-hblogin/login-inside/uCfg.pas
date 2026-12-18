unit uCfg;

{ Fixture of DLTester DLT.T170f.HbLogin (preset before-login): the configuration load the program must run
  before the login form is shown. }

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
