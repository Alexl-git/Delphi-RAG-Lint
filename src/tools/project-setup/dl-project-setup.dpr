program dl_project_setup;

{ Writes <ProjectBase>.dlcontext.json for a project that has only a .dpr.
  Usage: dl-project-setup.exe [App.dpr] [/smoke] [--theme light|dark] [--ui-font "NAME,SIZE"]
  (/smoke: open the form, then close; the theme switches: DRagLint.UI.Theme) }

uses
  DRagLint.Core.Model in '..\..\core\DRagLint.Core.Model.pas',
  DRagLint.UI.CmdHelp in '..\..\common\DRagLint.UI.CmdHelp.pas',
  Vcl.Forms,
  System.SysUtils, System.IOUtils,
  DRagLint.UI.Theme in '..\..\common\DRagLint.UI.Theme.pas',
  ProjectSetup.ContextJson in 'ProjectSetup.ContextJson.pas',
  ProjectSetup.MainForm in 'ProjectSetup.MainForm.pas';

var
  gForm: TSetupForm;
  gFile: string;
  i: Integer;
  gSmoke: Boolean;
  gSkip: Integer;

{$R 'dl-project-setup.res'}

begin
  var Spec: TDLCmdSpec;
  Spec.Tool := 'dl-project-setup';
  Spec.ValueSwitches := nil;
  Spec.FlagSwitches := ['/smoke'];
  Spec.Help := 'Usage: dl-project-setup [<context.json>] [/smoke]' + sLineBreak +
    'The project setup window; the IDE plugin passes the context file.' + sLineBreak +
    '  /smoke            open the window, note it in a file and close';
  var Code: Integer;
  if HandleCmdLine(Spec, Code) then
  begin
    ExitCode := Code;
    Exit;
  end;
  gFile := '';
  gSmoke := False;
  gSkip := 0;
  for i := 1 to ParamCount do
    if gSkip > 0 then
      Dec(gSkip) { the value of a theme switch }
    else if UiSwitchArity(ParamStr(i)) > 0 then
      gSkip := UiSwitchArity(ParamStr(i)) - 1 { --theme / --ui-font / --code-font: not the project file }
    else if SameText(ParamStr(i), '/smoke') then
      gSmoke := True
    else if gFile = '' then
      gFile := ParamStr(i);
  Application.Initialize;
  TDLTheme.Init; { EXETHEME25: app mode / --theme style and UI font before the form }
  gForm := TSetupForm.CreateSetup(Application, gFile);
  if gSmoke then
  begin
    gForm.Show;
    Application.ProcessMessages;
    TFile.WriteAllText(ParamStr(0) + '.smoke.txt', 'SMOKE form-opened visible=' + BoolToStr(gForm.Visible, True));
    gForm.Close;
  end
  else
    gForm.ShowModal;
end.
