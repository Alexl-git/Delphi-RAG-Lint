unit DRagLint.FieldRepoEd.App;

{ drag-lint 1.52 -- lane TTD: command line of the field repository editor (dl-field-repo.exe).

    dl-field-repo.exe [--repo <file.dlrepo>]     open the editor (asks for the file when omitted)
    dl-field-repo.exe --selftest                 run the built-in checks, exit 0 / 1

  Reconcile tab (1.69 TT-RECON-VIEW):
    --engine <drag-lint.exe>      engine that runs `repo reconcile` (default: drag-lint.exe beside this exe)
    --dfm <a.dfm>[;<b.dfm>...]    DFMs of the report        --db <index.sqlite>   or a project index's DFMs
    --reconcile                   open on the Reconcile tab and run the report at once

  The same code is compiled into the DevExpress build (dl-field-repo.exe, default) and the
  TDBGrid build (dl-field-repo-std.exe); see DRagLint.FieldRepoEd.Grid. }

interface

/// <summary>Parses the command line and runs the editor or the self test.</summary>
/// <returns>The process exit code: 0 ok, 1 failed self test or unusable repository.</returns>
function RunEditorApp: Integer;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Vcl.Dialogs,
  Winapi.Windows,
  DRagLint.UI.Theme,
  DRagLint.UI.CmdHelp,
  DRagLint.FieldRepoEd.Form,
  DRagLint.FieldRepoEd.SelfTest;

const
  OPT_SELFTEST = '--selftest';
  OPT_REPO = '--repo';
  OPT_ENGINE = '--engine';
  OPT_DFM = '--dfm';
  OPT_DB = '--db';
  OPT_RECONCILE = '--reconcile';
  ENGINE_NAME = 'drag-lint.exe';
  REPO_FILTER = 'Field repository (*.dlrepo)|*.dlrepo|All files (*.*)|*.*';

function ArgValue(const pName: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to ParamCount - 1 do
    if SameText(ParamStr(I), pName) then
      Exit(ParamStr(I + 1));
end;

function HasArg(const pName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), pName) then
      Exit(True);
end;

function PickRepoFile: string;
var
  Dlg: TOpenDialog;
begin
  Result := '';
  Dlg := TOpenDialog.Create(nil);
  try
    Dlg.Filter := REPO_FILTER;
    if Dlg.Execute then
      Result := Dlg.FileName;
  finally
    Dlg.Free;
  end;
end;

function RunEditor: Integer;
var
  FileName: string;
  Form: TRepoEditorForm;
begin
  Result := 0;
  FreeConsole;
  Application.Initialize;
  TDLTheme.Init; { EXETHEME25: app mode / --theme style and UI font before the open dialog and the form }
  FileName := ArgValue(OPT_REPO);
  if FileName = '' then
    FileName := PickRepoFile;
  if FileName = '' then
    Exit;
  try
    // Owned by nobody and freed here: freed by Application in the unit finalization the process never ended
    // after the window closed (1.69 TT-RECON-VIEW; the GUI test closes it with WM_CLOSE and waits for exit 0).
    Form := TRepoEditorForm.CreateEditor(nil);
    try
      Form.EngineExe := ArgValue(OPT_ENGINE);
      if Form.EngineExe = '' then
        Form.EngineExe := ExtractFilePath(ParamStr(0)) + ENGINE_NAME;
      if ArgValue(OPT_DFM) <> '' then
        Form.ReconcileDfms := ArgValue(OPT_DFM).Split([';'], TStringSplitOptions.ExcludeEmpty);
      Form.ReconcileDb := ArgValue(OPT_DB);
      Form.OpenRepo(FileName);
      if HasArg(OPT_RECONCILE) then
        Form.ShowReconcile;
      Form.ShowModal;
    finally
      Form.Free;
    end;
  except
    on E: Exception do
    begin
      Application.MessageBox(PChar(E.Message), 'drag-lint field repository', MB_OK or MB_ICONERROR);
      Result := 1;
    end;
  end;
end;

{ The command line of --help; the name is the exe's, the two builds share this unit }
function CmdSpec: TDLCmdSpec;
begin
  Result.Tool := ChangeFileExt(ExtractFileName(ParamStr(0)), '');
  Result.ValueSwitches := [OPT_REPO, OPT_ENGINE, OPT_DFM, OPT_DB];
  Result.FlagSwitches := [OPT_SELFTEST, OPT_RECONCILE];
  Result.Help := 'Usage: ' + Result.Tool + ' [--repo <file.dlrepo>] [--reconcile] [--dfm <a.dfm>[;<b.dfm>]] [--db <index.sqlite>]' +
    sLineBreak + '       [--engine <drag-lint.exe>]' + sLineBreak +
    'The field repository editor. Without --repo it asks for the file.' + sLineBreak +
    '  --reconcile       open the reconcile view' + sLineBreak + '  --selftest        check the editor itself and exit';
end;

function RunEditorApp: Integer;
begin
  if HandleCmdLine(CmdSpec, Result) then
    Exit;
  Result := if HasArg(OPT_SELFTEST) then RunEditorSelfTest else RunEditor;
end;

end.
