unit uLogin;

{ Fixture of retired runner run_v168_HBLOGIN: the modal login, two calls below the program block. }

interface

function DoLogin: Boolean;

implementation

uses
  Vcl.Forms, uCfg;

function ShowLogin: Boolean;
begin
  var F:= TForm.Create(nil);
  try
    Result:= F.ShowModal = 1;  // PUMP
  finally
    F.Free;
  end;
end;

function DoLogin: Boolean;
begin
  LoadConfig;
  Result:= ShowLogin;
end;

end.
