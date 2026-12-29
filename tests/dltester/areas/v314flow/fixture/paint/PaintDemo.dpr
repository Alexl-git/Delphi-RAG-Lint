program PaintDemo;

uses
  Vcl.Forms,
  uCanvas in 'uCanvas.pas' {frmCanvas},
  uGauge in 'uGauge.pas',
  uApp in 'uApp.pas' {frmApp},
  uQuiet in 'uQuiet.pas' {frmQuiet};

begin
  Application.Initialize;
  Application.CreateForm(TfrmCanvas, frmCanvas);
  Application.CreateForm(TfrmApp, frmApp);
  Application.Run;
end.
