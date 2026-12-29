program dl_field_repo;

{$APPTYPE CONSOLE}

{ drag-lint 1.52 -- lane TTD: field repository editor, DevExpress grid build (compile with
  -DDL_DEVEX): the default shipped build (ruling A3). The TDBGrid fallback is
  dl-field-repo-std.dpr. The console window is released at start unless --selftest runs. }

uses
  DRagLint.Core.EngineDlls in '..\..\core\DRagLint.Core.EngineDlls.pas', { MSG312: no box of Windows about a damaged DLL }
  DRagLint.Core.Model in '..\..\core\DRagLint.Core.Model.pas',
  DRagLint.UI.CmdHelp in '..\..\common\DRagLint.UI.CmdHelp.pas',
  Vcl.Forms,
  DRagLint.UI.Theme in '..\..\common\DRagLint.UI.Theme.pas',
  DragLint.Plugin.ThemeHook in '..\..\delphi-plugin\DragLint.Plugin.ThemeHook.pas',
  DragLint.Plugin.WindowFit in '..\..\delphi-plugin\DragLint.Plugin.WindowFit.pas',
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteDef,
  FireDAC.Stan.ExprFuncs,
  FireDAC.VCLUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.Core.DirWalk in '..\..\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Sql.WideBind in '..\..\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.Schema in '..\..\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.TextBackup in '..\..\sql\DRagLint.FieldRepo.TextBackup.pas',
  DRagLint.FieldRepoEd.Grid in 'DRagLint.FieldRepoEd.Grid.pas',
  DRagLint.FieldRepoEd.ReconcileModel in 'DRagLint.FieldRepoEd.ReconcileModel.pas',
  DRagLint.FieldRepoEd.Reconcile in 'DRagLint.FieldRepoEd.Reconcile.pas',
  DRagLint.FieldRepoEd.Form in 'DRagLint.FieldRepoEd.Form.pas',
  DRagLint.FieldRepoEd.SelfTest in 'DRagLint.FieldRepoEd.SelfTest.pas',
  DRagLint.FieldRepoEd.App in 'DRagLint.FieldRepoEd.App.pas',
  DRagLint.FieldRepo.Kinds in '..\..\sql\DRagLint.FieldRepo.Kinds.pas';

{$R '..\..\common\DRagLint.UI.Dpi.res'}

begin
  Halt(RunEditorApp);
end.
