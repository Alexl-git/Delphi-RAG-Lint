program Service320;

{ unit-used-by-no-unit: the code of this program names a unit that App320 only lists. }

uses
  Vcl.Forms,
  uTwice in 'uTwice.pas' {frmTwice};

begin
  Application.Initialize;
  Application.CreateForm(TfrmTwice, frmTwice);
  Application.Run;
end.
