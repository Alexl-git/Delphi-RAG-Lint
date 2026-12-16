program dl_console;

{ dl-console.exe -- the DL Console: a window for every drag-lint command, for users without the IDE plugin.
  Plain VCL (it builds in Delphi Community Edition) and it only SPAWNS drag-lint.exe.
    dl-console.exe [--project <x.dproj|x.dpr|x.dpk>] [--engine <drag-lint.exe>] [--test-names]
  --test-names marks every control with the window property 'dl:<name>' for the GUI tests.
  dl-console-app.res is checked in (manifest: themed controls, per-monitor DPI); regenerate it from dl-console-app.rc.
  It is NOT called dl-console.res: msbuild writes a file of that name itself on every build. }

uses
  Vcl.Forms,
  DRagLint.Core.ThreadJoin in '..\..\core\DRagLint.Core.ThreadJoin.pas',
  DRagLint.Core.OutputEncoding in '..\..\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.ControlChannel in '..\..\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.EngineHold in '..\..\core\DRagLint.Core.EngineHold.pas',
  DragLint.Plugin.ProcRun in '..\..\delphi-plugin\DragLint.Plugin.ProcRun.pas',
  DRagLint.Console.Model in 'DRagLint.Console.Model.pas',
  DRagLint.Console.Engine in 'DRagLint.Console.Engine.pas',
  DRagLint.Console.Runner in 'DRagLint.Console.Runner.pas',
  DRagLint.Console.Ui in 'DRagLint.Console.Ui.pas',
  DRagLint.Console.Catalog in 'DRagLint.Console.Catalog.pas',
  DRagLint.Console.Writes in 'DRagLint.Console.Writes.pas',
  DRagLint.Console.Confirm in 'DRagLint.Console.Confirm.pas',
  DRagLint.Console.ProjectBar in 'DRagLint.Console.ProjectBar.pas' {DLProjectBar: TFrame},
  DRagLint.Console.CommandList in 'DRagLint.Console.CommandList.pas' {DLCommandList: TFrame},
  DRagLint.Console.ParamForm in 'DRagLint.Console.ParamForm.pas' {DLParamForm: TFrame},
  DRagLint.Console.RunPanel in 'DRagLint.Console.RunPanel.pas' {DLRunPanel: TFrame},
  DRagLint.Console.MainForm in 'DRagLint.Console.MainForm.pas' {DLConsoleForm};

{$R 'dl-console-app.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'DL Console';
  Application.CreateForm(TDLConsoleForm, DLConsoleForm);
  Application.Run;
end.
