program dl_project_setup;

{ Writes <ProjectBase>.dlcontext.json for a project that has only a .dpr.
  Usage: dl-project-setup.exe [App.dpr] [/smoke] [--theme light|dark] [--ui-font "NAME,SIZE"]
  (/smoke: open the form, then close; the theme switches: DRagLint.UI.Theme) }

uses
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
