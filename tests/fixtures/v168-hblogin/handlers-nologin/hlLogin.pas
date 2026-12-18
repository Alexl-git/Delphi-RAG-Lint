unit hlLogin;

{ check-init fixture of DLTester DLT.T170f.HbLogin: the login routine the program block calls; it pumps no messages. }

interface

function DoLogin: Boolean;

implementation

uses
  Vcl.Forms;

function ShowLogin: Boolean;
begin
  var F:= TForm.Create(nil);
  try
    Result:= F.Tag = 0;
  finally
    F.Free;
  end;
end;

function DoLogin: Boolean;
begin
  Result:= ShowLogin;
end;

end.