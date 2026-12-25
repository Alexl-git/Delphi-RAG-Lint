program drag_lint_config;

{$APPTYPE GUI}

uses
  DRagLint.Core.DirWalk in '..\core\DRagLint.Core.DirWalk.pas',
  Winapi.Windows,
  Vcl.Forms,
  DRagLint.Core.Encoding in '..\core\DRagLint.Core.Encoding.pas',
  DRagLint.UI.Theme in '..\common\DRagLint.UI.Theme.pas',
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
  Config.EngineRunner in 'Config.EngineRunner.pas';

begin
  { v210 TAILS21B: FindCmdLineSwitch('version') strips ONE dash, so it never matched --version after the first argument }
  var AskVersion: Boolean:= False;
  for var I: Integer:= 1 to ParamCount do
    if SameText(ParamStr(I), '--version') or SameText(ParamStr(I), '-version') or SameText(ParamStr(I), '/version') then AskVersion:= True;
  if AskVersion then
  begin
    AllocConsole;
    Writeln('drag-lint-config ' + DRAGLINT_VERSION);
    ExitCode := 0;
    Exit;
  end;
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  TDLTheme.Init; { EXETHEME25: app mode / --theme style and UI font before the first form } // dl:ok ui-call-in-console-or-service@016e -- REVIEWED 2026-12-23 EXETHEME25: a GUI exe; the console exists only for --version, which exits above
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
