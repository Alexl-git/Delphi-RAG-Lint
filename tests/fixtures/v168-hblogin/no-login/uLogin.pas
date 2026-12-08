unit uLogin;

{ Fixture of run_v168_HBLOGIN.ps1: the modal login, two calls below the program block. }

interface

function DoLogin: Boolean;

implementation

uses
  Vcl.Forms;

function ShowLogin: Boolean;
begin
  var F:= TForm.Create(nil);
  try
    Result:= F.Tag = 1;
  finally
    F.Free;
  end;
end;

function DoLogin: Boolean;
begin
  Result:= ShowLogin;
end;

end.
