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
  ProjectSetup.MainForm in 'ProjectSetup.MainForm.pas',
  DRagLint.Core.BackupFile in '..\..\core\DRagLint.Core.BackupFile.pas',
  DRagLint.Core.ContextDefaults in '..\..\core\DRagLint.Core.ContextDefaults.pas',
  DRagLint.Core.ControlChannel in '..\..\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.DirWalk in '..\..\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.PageHint in '..\..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FileTime in '..\..\core\DRagLint.Core.FileTime.pas',
  DRagLint.Core.JsonFile in '..\..\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.OutputEncoding in '..\..\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.Versions in '..\..\core\DRagLint.Core.Versions.pas',
  DRagLint.Project.ContextFile in '..\..\core\DRagLint.Project.ContextFile.pas',
  DRagLint.Index.Manifest in '..\..\index\DRagLint.Index.Manifest.pas',
  DRagLint.Project.LegacyOptions in '..\..\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Preprocess.Profile in '..\..\preprocess\DRagLint.Preprocess.Profile.pas',
  DRagLint.Preprocess.Types in '..\..\preprocess\DRagLint.Preprocess.Types.pas',
  DRagLint.Project.DefineProfile in '..\..\project\DRagLint.Project.DefineProfile.pas',
  DRagLint.Project.OwnRoots in '..\..\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Sql.WideBind in '..\..\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.Storage.FileMembership in '..\..\storage\DRagLint.Storage.FileMembership.pas',
  DRagLint.Storage.IndexAge in '..\..\storage\DRagLint.Storage.IndexAge.pas',
  DRagLint.Storage.Schema in '..\..\storage\DRagLint.Storage.Schema.pas',
  DRagLint.Core.FormText in '..\..\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadEnd in '..\..\core\DRagLint.Core.ThreadEnd.pas';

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
