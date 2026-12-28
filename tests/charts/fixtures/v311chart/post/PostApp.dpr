program PostApp;

uses
  Vcl.Forms,
  uVisits in 'uVisits.pas' {frmVisits};

begin
  Application.Initialize;
  Application.CreateForm(TfrmVisits, frmVisits);
  Application.Run;
end.
