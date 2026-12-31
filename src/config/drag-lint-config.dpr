program drag_lint_config;

{$APPTYPE GUI}

uses
  DRagLint.Core.DirWalk in '..\core\DRagLint.Core.DirWalk.pas',
  Winapi.Windows,
  Vcl.Forms,
  DRagLint.Core.PageHint in '..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\core\DRagLint.Core.FormText.pas',
  DRagLint.UI.Theme in '..\common\DRagLint.UI.Theme.pas',
  DRagLint.UI.CmdHelp in '..\common\DRagLint.UI.CmdHelp.pas',
  System.SysUtils,
  System.Classes,
  DRagLint.Index.Manifest in '..\index\DRagLint.Index.Manifest.pas',
  DRagLint.Index.Plan in '..\index\DRagLint.Index.Plan.pas',
  DRagLint.Index.Coverage in '..\index\DRagLint.Index.Coverage.pas',
  DRagLint.Core.Model in '..\core\DRagLint.Core.Model.pas', // dl:unit DRagLint.Core.Model accepted -- DRAGLINT_VERSION is the version --version prints
  DRagLint.Core.StudioEnv in '..\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Project.Resolver in '..\project\DRagLint.Project.Resolver.pas',
  Config.ManifestSession in 'Config.ManifestSession.pas',
  Config.MainForm in 'Config.MainForm.pas' {MainForm},
  Config.IndexesFrame in 'Config.IndexesFrame.pas' {IndexesFrame: TFrame},
  Config.SettingsFrame in 'Config.SettingsFrame.pas' {SettingsFrame: TFrame},
  Config.EngineRunner in 'Config.EngineRunner.pas',
  DRagLint.Core.ThreadEnd in '..\core\DRagLint.Core.ThreadEnd.pas',
  DRagLint.Core.JsonFile in '..\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Index.Glob in '..\index\DRagLint.Index.Glob.pas',
  DRagLint.Project.LegacyOptions in '..\project\DRagLint.Project.LegacyOptions.pas';

begin
  var Spec: TDLCmdSpec;
  Spec.Tool := 'drag-lint-config';
  Spec.ValueSwitches := ['--config', '-config'];
  Spec.FlagSwitches := nil;
  Spec.Help := 'Usage: drag-lint-config [--config <drag-lint.json>]' + sLineBreak +
    'The settings of drag-lint: indexed projects, libraries and options.';
  var Code: Integer;
  if HandleCmdLine(Spec, Code) then
  begin
    ExitCode := Code;
    Exit;
  end;
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  TDLTheme.Init; { EXETHEME25: app mode / --theme style and UI font before the first form }
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
