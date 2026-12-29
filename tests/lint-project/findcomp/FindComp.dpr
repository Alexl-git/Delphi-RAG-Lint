program FindComp;

uses
  Vcl.Forms,
  uMain in 'uMain.pas' {MainForm},
  uChild in 'uChild.pas' {ChildForm},
  uPart in 'uPart.pas' {Part: TFrame},
  uOdd in 'uOdd.pas' {OddForm},
  uOther in 'uOther.pas';

begin
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
