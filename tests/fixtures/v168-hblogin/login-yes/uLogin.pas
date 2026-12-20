unit uLogin;

{ Fixture of retired runner run_v168_HBLOGIN: the modal login, two calls below the program block (a plain routine,
  then a class method). }

interface

function DoLogin: Boolean;

implementation

uses
  Vcl.Forms;

type
  TLoginBox = class
  public
    class function ShowLogin: Boolean;
  end;

class function TLoginBox.ShowLogin: Boolean;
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
  Result:= TLoginBox.ShowLogin;
end;

end.