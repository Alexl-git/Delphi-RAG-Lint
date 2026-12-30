program DemoMain;

uses
  Vcl.Forms,
  uWork in 'uWork.pas',
  uLate in 'uLate.pas',
  uFirst in 'uFirst.pas' {frmFirst};

var
  Worker: TWorker;

procedure Helper;
begin
  Worker.Rest;
end;

procedure NeverCalled;
begin
end;

begin
  Application.Initialize;
  Worker:= TWorker.Create;
  Worker.Start;
  if ParamCount > 0 then Helper;
  Application.CreateForm(TfrmFirst, frmFirst);
  Application.Run;
  Worker.Level:= 3;
  if False then Worker.Skipped;
end.
