program OldBevels;

uses
  Vcl.Forms,
  uPanels in 'uPanels.pas',
  uMain in 'uMain.pas' {MainForm},
  uChild in 'uChild.pas' {ChildForm},
  uPart in 'uPart.pas' {Part: TFrame};

begin
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
