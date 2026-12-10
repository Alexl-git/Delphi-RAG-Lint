unit uCfg;

{ Fixture of run_v168_HBLOGIN.ps1 (preset before-login): the configuration load the program must run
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
