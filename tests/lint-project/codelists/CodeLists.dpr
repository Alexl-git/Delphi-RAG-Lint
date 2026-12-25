program CodeLists;

uses
  Vcl.Forms,
  uKeep in 'uKeep.pas',
  uAsk in 'uAsk.pas' {AskForm};

begin
  Application.Initialize;
  Application.CreateForm(TAskForm, AskForm);
  Straight;
  Application.Run;
end.