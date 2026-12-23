unit UForms;

interface

procedure EditIt;

implementation

uses
  Vcl.Forms;

procedure EditIt;
var
  Frm: TForm;
begin
  Frm:= TForm.Create(nil);
  try
    Frm.ShowModal;
  finally
    Frm.Free;
  end;
end;

end.