unit DragLint.Plugin.Cmd.FieldRepo;

{ 1.52 command unit, owned by lane TTIDE: TableTools migration M10-M11: the
  "Field Repository" submenu that replaces the TableTools Tables menu.

  Six rows are registered in the 1.52 command table (DragLint.Plugin.Cmd152),
  all visible: Open editor (launches dl-field-repo.exe on the active project's
  repository), Refresh schema, FDMemTable from CSV, ORM source (repo gen-orm /
  update-orm), DataService units (repo gen-dataservice) and the Param Array
  assistant (repo gen-param-array on the active unit). The three generator rows
  run a dry run first, show its summary and write only after the user confirms
  (B33 / BK-TTFINISH unhid them once the ORM golden passed).

  1.54 (TT-DIALOG) adds three rows for the form in the editor: Read Fields from
  Dataset, Read Fields of All Datasets of Form (repo read-dfm) and Select Fields
  of Dataset (repo write-dfm). Each is a dry run, a list of the changes to check
  (DragLint.Plugin.FieldSelectDialog) and one run with the --select file of it.

  1.60 (FR-MENU) renames the four form rows (Read Field Info from Dataset / from
  All Datasets on Form, Write Field Info into Dataset..., Copy Grid Columns to
  Grid...) and adds the grid rows: Read from Grid or Layout, Read from All Grids
  on This Form (repo read-grid) and Write to Grid or Layout... (repo write-grid),
  each a dry run, the changes to check, and one run with the --select file.

  The IDE parts (active project, engine exe, async runner) sit behind
  a not-CONSOLE conditional so that the headless console runners
  (run_v152_PLUGFRAME_cmdtable.ps1, run_v152_TTIDE_menu.ps1) compile this unit
  without ToolsAPI; DragLint.Plugin.Editor is not edited. }

interface

uses
  DragLint.Plugin.FormApply;

/// <summary>The arguments of `repo gen-calc` for one form.</summary>
/// <param name="pDfm">The form's .dfm; quoted. The unit is the .pas next to it.</param>
/// <param name="pDataset">--dataset value; '' = every dataset of the form.</param>
/// <param name="pApply">True appends --apply; False = dry run (the verb's default).</param>
/// <returns>'--dfm "f.dfm" --unit "f.pas"' plus ' --dataset "x"' and ' --apply' when asked.</returns>
/// <remarks>Pure.</remarks>
function FieldRepoCalcGenArgs(const pDfm, pDataset: string; pApply: Boolean): string;  // dl:ok unused-public-symbol@ada5 -- test seam: run_v161_FR2MENU.ps1 checks it in a console build outside the plugin index

/// <summary>The arguments of `repo gen-events` for one grid view of a form.</summary>
/// <param name="pDfm">The form's .dfm; quoted. The unit is the .pas next to it.</param>
/// <param name="pView">--to value: the grid view whose columns get the handlers.</param>
/// <param name="pApply">True appends --apply; False = dry run.</param>
/// <returns>'--dfm "f.dfm" --unit "f.pas" --to "v"' plus ' --apply' when asked.</returns>
/// <remarks>Pure.</remarks>
function FieldRepoEventGenArgs(const pDfm, pView: string; pApply: Boolean): string;  // dl:ok unused-public-symbol@57d6 -- test seam: run_v161_FR2MENU.ps1 checks it in a console build outside the plugin index

/// <summary>The arguments of `repo sync-events --from-repository` for one dataset of a form: handler and code in one step.</summary>
/// <param name="pDfm">The form's .dfm; quoted.</param>
/// <param name="pDataset">--dataset value; '' = every dataset of the form.</param>
/// <returns>'--from-repository --to "f.dfm"' plus ' --dataset "x"' when asked; a dry run.</returns>
/// <remarks>Pure.</remarks>
function FieldRepoFieldEventArgs(const pDfm, pDataset: string): string;

/// <summary>The arguments of repo suggest-by-name and repo suggest-by-domain for the tables the user typed.</summary>
/// <param name="pDomain">True = suggest-by-domain.</param>
/// <param name="pTables">As typed, with commas; '' = every table.</param>
/// <returns>'--table "A,B"', with every value that is only shown too; '' as tables gives the offered values only.</returns>
/// <remarks>Pure.</remarks>
function FieldRepoSuggestArgs(pDomain: Boolean; const pTables: string): string;

/// <summary>What the menu does with the outcome of the in-process apply of a write-dfm plan.</summary>
/// <param name="pOutcome">faoApplied, faoFailed or faoFallback (DragLint.Plugin.FormApply).</param>
/// <param name="pTitle">The dialog title of the run ('drag-lint: ...').</param>
/// <param name="pMessage">The outcome's message (why it failed or fell back).</param>
/// <param name="pText">Applied: the notice to show; failed: 'title: message' to show; fallback: the log line.</param>
/// <returns>True = the run is over (show pText, do not run the engine); False = run the disk path (log pText).</returns>
/// <remarks>Pure. Applied does not save the form: File > Revert undoes it.</remarks>
function InProcessApplyVerdict(pOutcome: TFaOutcome; const pTitle, pMessage: string; out pText: string): Boolean;  // dl:ok unused-public-symbol@d757 -- test seam: run_v161_FR2MENU.ps1 checks it in a console build outside the plugin index

/// <summary>The command line of one `drag-lint repo` verb on a project.</summary>
/// <param name="pExe">Full path of the engine exe; quoted in the result.</param>
/// <param name="pVerb">The repo sub-verb, e.g. 'refresh-schema'.</param>
/// <param name="pProject">The project file whose repository is meant
/// (--project); quoted in the result.</param>
/// <param name="pExtra">Further arguments, already quoted; '' for none.</param>
/// <returns>'"exe" repo verb --project "proj"' plus ' ' + pExtra when given.</returns>
/// <remarks>
/// Pure; no side effects. The engine resolves the repository file from
/// the project's fieldRepository key.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.ApplySelection (DragLint.Plugin.Cmd.FieldRepo.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.GenerateIntoForm (DragLint.Plugin.Cmd.FieldRepo.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.InvokeDataService (DragLint.Plugin.Cmd.FieldRepo.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.InvokeOpenEditor (DragLint.Plugin.Cmd.FieldRepo.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.InvokeOrmSource (DragLint.Plugin.Cmd.FieldRepo.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.InvokeRefreshSchema (DragLint.Plugin.Cmd.FieldRepo.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.RunFormStep (DragLint.Plugin.Cmd.FieldRepo.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.ShowFieldsWithLookup (DragLint.Plugin.Cmd.FieldRepo.pas), [dclDragLintWizard]DragLint.Plugin.Cmd.FieldRepo.ShowFieldsWithUsage (DragLint.Plugin.Cmd.FieldRepo.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FieldRepoCommandLine(const pExe, pVerb, pProject, pExtra: string): string;  // dl:ok unused-public-symbol@9ebf -- test seam: run_v152_TTIDE_menu.ps1 checks the command line in a console build outside the plugin index

/// <summary>Prompt text that makes the VCL InputQuery mask its edit (password character).</summary>
/// <param name="pText">The visible prompt, e.g. a label.</param>
/// <returns>#31 followed by pText; Vcl.Dialogs.InputQuery treats a leading #31 as "mask the input" and drops it from the label.</returns>
/// <remarks>Pure. Used for the Refresh Schema connection string, which can carry a password; the value is never echoed or logged.</remarks>
/// <summary>Folder / table / apply arguments of a repo generator verb.</summary>
/// <param name="pCodeDir">--code-dir folder; '' leaves the flag out.</param>
/// <param name="pServerDir">--server-dir folder; '' leaves the flag out.</param>
/// <param name="pClientDir">--client-dir folder; '' leaves the flag out.</param>
/// <param name="pTables">--table value (comma-separated); '' leaves the flag out.</param>
/// <param name="pApply">True appends --apply (write); False = dry run.</param>
/// <returns>The arguments, each value double-quoted, separated by one blank; '' when none.</returns>
/// <remarks>
/// Pure; no side effects.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Cmd.FieldRepo.InvokeDataService (DragLint.Plugin.Cmd.FieldRepo.pas), DragLint.Plugin.Cmd.FieldRepo.InvokeOrmSource (DragLint.Plugin.Cmd.FieldRepo.pas)</para>
/// <para>Calls: DragLint.Plugin.Cmd.FieldRepo.FieldRepoGenArgs.Add, Trim</para>
/// <seealso cref="DragLint.Plugin.Cmd.FieldRepo.FieldRepoGenArgs.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FieldRepoGenArgs(const pCodeDir, pServerDir, pClientDir, pTables: string; pApply: Boolean): string;  // dl:ok unused-public-symbol@30ea -- REVIEWED 2026-11-18 v152 BK-TTFINISH: test seam: run_v152_TTIDE_menu.ps1 checks it in a console build outside the plugin index

/// <summary>The index arguments of a repo generator verb.</summary>
/// <param name="pProjectDb">The index of the active project; '' when it has none.</param>
/// <param name="pLibraryDb">The platform library index; '' when there is none.</param>
/// <returns>'--db "p"' plus ' --library-db "l"' when given; '' without a project index.</returns>
/// <remarks>Pure. With the index the engine takes units out of a uses clause that nothing in the unit needs; without it, it leaves them
/// and says "uses clauses not cleaned". The caller passes only files that exist.</remarks>
function FieldRepoIndexArgs(const pProjectDb, pLibraryDb: string): string;

/// <summary>Which of the two folders of _SERVER and _CLIENT units a run of Generate / Update ORM Source or Generate DataService Units uses.</summary>
/// <param name="pServerDir">Folder of the _SERVER units; '' = the user chose none.</param>
/// <param name="pClientDir">Folder of the _CLIENT units; '' = the user chose none.</param>
/// <param name="pNote">'' with both folders; with one, which units are updated and which are left out; with none, why the run stops.</param>
/// <returns>True = run; False = stop and show pNote.</returns>
/// <remarks>Pure. One folder is enough: a project can have server units and no client units.</remarks>
function OrmTwinScope(const pServerDir, pClientDir: string; out pNote: string): Boolean;

/// <summary>OrmTwinScope of Generate DataService Units, which writes the server units: that folder is needed.</summary>
/// <param name="pServerDir">Folder of the _SERVER units; '' = the user chose none.</param>
/// <param name="pClientDir">Folder of the _CLIENT units; '' = no client units are written.</param>
/// <param name="pNote">'' with both folders; else what is left out, or why the run stops.</param>
/// <returns>True = run; False = stop and show pNote.</returns>
/// <remarks>Pure.</remarks>
function DataServiceScope(const pServerDir, pClientDir: string; out pNote: string): Boolean;

/// <summary>The title of the folder question for the _SERVER or _CLIENT units.</summary>
/// <param name="pKind">'_SERVER' or '_CLIENT'.</param>
/// <param name="pNeeded">The run stops without this folder.</param>
/// <returns>The title; it offers to leave the units out only when the folder is not needed.</returns>
/// <remarks>Pure.</remarks>
function TwinFolderCaption(const pKind: string; pNeeded: Boolean): string;

/// <summary>The lines of a generator dry run worth a message box: the diff lines
/// ('--- ', '+++ ', '@@', '-', '+') are dropped.</summary>
/// <param name="pOutput">The verb's stdout.</param>
/// <param name="pMaxLines">Most lines kept; the rest is counted in a final '... n more lines' line.</param>
/// <returns>The kept lines joined with CRLF.</returns>
/// <remarks>
/// Pure; no side effects.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Cmd.FieldRepo.GenerateIntoForm (DragLint.Plugin.Cmd.FieldRepo.pas), DragLint.Plugin.Cmd.FieldRepo.RunDryThenApply (DragLint.Plugin.Cmd.FieldRepo.pas)</para>
/// <para>Calls: Format</para>
/// <para>Returns: String.Join(sLineBreak, Kept.ToStringArray)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FieldRepoRunSummary(const pOutput: string; pMaxLines: Integer): string;  // dl:ok unused-public-symbol@3193 -- REVIEWED 2026-11-18 v152 BK-TTFINISH: test seam: run_v152_TTIDE_menu.ps1 checks it in a console build outside the plugin index

/// <param name="pText"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: #31 + pText.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Cmd.FieldRepo.InvokeRefreshSchema (DragLint.Plugin.Cmd.FieldRepo.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MaskedPrompt(const pText: string): string;  // dl:ok unused-public-symbol@2bdb -- test seam: run_v152_TTIDE_menu.ps1 checks it in a console build outside the plugin index

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Dialogs,
  {$IFNDEF CONSOLE}
  Winapi.Windows,
  System.JSON,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.CliAsync,
  DragLint.Plugin.Editor,
  DragLint.Plugin.ExeResolver,
  System.UITypes,
  System.IOUtils,
  System.DateUtils,
  Vcl.FileCtrl,
  ToolsAPI,
  DragLint.Plugin.ApplyReload,
  DragLint.Plugin.ModuleReload,
  DragLint.Plugin.Telemetry,
  DragLint.Plugin.Theme,
  DragLint.Plugin.FieldSelectModel,
  DragLint.Plugin.FieldSelectDialog,
  DragLint.Plugin.GridRepoModel,
  DragLint.Plugin.GridPropDiff.Form,
  DragLint.Plugin.SetupLikeModel,
  DragLint.Plugin.SetupLikeDialog,
  DragLint.Plugin.PreviewChange,
  DragLint.Plugin.ChartFrame,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView,
  DragLint.Plugin.FormApplyOta,
  {$ENDIF}
  DragLint.Plugin.Cmd.GridCopy,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.ThemeHook;

const
  PARENT_PATH = 'Field Repository';
  OWNER_LANE = 'TTIDE';
  EDITOR_EXE = 'dl-field-repo.exe';
  INFO_TIMEOUT_MS = 20000;
  REPO_STALL_MS = 300000;
  SUMMARY_LINES = 40;
  WRITE_FILES_ASK = 'Write these files now?';
  REFRESH_ASK = 'Write the checked changes to the repository now? Deletes of vanished columns are not checked and stay out.';
  SUB_READ_DFM = 'read-dfm';
  SUB_WRITE_DFM = 'write-dfm';
  SUB_FIELD_USAGE = 'field-usage';
  SUB_GEN_CALC = 'gen-calc';
  SUB_GEN_EVENTS = 'gen-events';
  SUB_SYNC_EVENTS = 'sync-events';
  SUB_LOOKUP_SOURCE = 'lookup-source';
  JSON_FLAG = '--json';
  NOT_WRITTEN_DIRTY = 'the form has unsaved changes now: nothing written';
  NO_PROJECT_MSG = 'drag-lint: open a project first; the field repository belongs to the active project.';
  { v160 FRAME: command ids of the grid rows (CONTRACTS.md section 6) }
  READ_GRID_CMD_ID = 'field-repository-11-read-grid';
  READ_ALL_GRIDS_CMD_ID = 'field-repository-12-read-all-grids';
  WRITE_GRID_CMD_ID = 'field-repository-13-write-grid';
  SETUP_LIKE_CMD_ID = 'field-repository-17-setup-like'; { 2.14 LIKETHAT314 }
  SUGGEST_CMD_ID = 'field-repository-18-suggest-by-name'; { 2.14 SUGGEST315 }
  SUB_SUGGEST = 'suggest-by-name';
  SUGGEST_DOMAIN_CMD_ID = 'field-repository-22-suggest-by-domain'; { 2.20 }
  SUB_SUGGEST_DOMAIN = 'suggest-by-domain';
  PREVIEW_CHANGE_CMD_ID = 'field-repository-19-preview-change'; { 2.14 PREVIEW315 }
  FIELD_EVENTS_CMD_ID = 'field-repository-20-field-events'; { 2.16 FIELDREPO316 }
  UNDO_FIELD_EVENTS_CMD_ID = 'field-repository-21-undo-field-events';
  { v162 FR3-MENU: the lookup report row }
  LOOKUP_SOURCE_CMD_ID = 'field-repository-16-lookup-source';

function MaskedPrompt(const pText: string): string;
begin
  Result:= #31 + pText;
end;

function FieldRepoGenArgs(const pCodeDir, pServerDir, pClientDir, pTables: string; pApply: Boolean): string;

  procedure Add(const pFlag, pValue: string);
  begin
    if pValue = '' then Exit;
    if Result <> '' then Result:= Result + ' ';
    Result:= Result + pFlag + ' "' + pValue + '"';
  end;

begin
  Result:= '';
  Add('--code-dir', pCodeDir);
  Add('--server-dir', pServerDir);
  Add('--client-dir', pClientDir);
  Add('--table', pTables);
  if pApply then Result:= Trim(Result + ' --apply');
end;

function FieldRepoIndexArgs(const pProjectDb, pLibraryDb: string): string;
begin
  Result:= if pProjectDb = '' then '' else '--db "' + pProjectDb + '"';
  if (Result <> '') and (pLibraryDb <> '') then Result:= Result + ' --library-db "' + pLibraryDb + '"';
end;

function OrmTwinScope(const pServerDir, pClientDir: string; out pNote: string): Boolean;
begin
  Result:= (pServerDir <> '') or (pClientDir <> '');
  pNote:= '';
  if not Result then pNote:= 'stopped: no folder chosen for the _SERVER units and none for the _CLIENT units. Nothing was changed.'
  else if pClientDir = '' then pNote:= '_SERVER units only: no folder chosen for the _CLIENT units'
  else if pServerDir = '' then pNote:= '_CLIENT units only: no folder chosen for the _SERVER units';
end;

function DataServiceScope(const pServerDir, pClientDir: string; out pNote: string): Boolean;
begin
  Result:= pServerDir <> '';
  pNote:= '';
  if not Result then pNote:= 'stopped: no folder chosen for the _SERVER units, which are written there. Nothing was changed.'
  else if pClientDir = '' then pNote:= '_SERVER units only: no folder chosen for the _CLIENT units';
end;

function TwinFolderCaption(const pKind: string; pNeeded: Boolean): string;
begin
  Result:= 'Folder of the ' + pKind + ' units ' + (if pNeeded then '(needed)' else '(Cancel: leave them out)');
end;

function FieldRepoRunSummary(const pOutput: string; pMaxLines: Integer): string;
var
  Lines, Kept: TStringList;
  Line: string;
  Dropped: Integer;
begin
  Lines:= TStringList.Create;
  Kept:= TStringList.Create;
  try
    Lines.Text:= pOutput;
    Dropped:= 0;
    for Line in Lines do
    begin
      if Line.StartsWith('-') or Line.StartsWith('+') or Line.StartsWith('@@') then Continue;
      if Kept.Count < pMaxLines then Kept.Add(Line) else Inc(Dropped);
    end;
    if Dropped > 0 then Kept.Add(Format('... %d more lines', [Dropped]));
    Result:= String.Join(sLineBreak, Kept.ToStringArray);
  finally
    Kept.Free;
    Lines.Free;
  end;
end;

function FieldRepoCalcGenArgs(const pDfm, pDataset: string; pApply: Boolean): string;
begin
  Result:= '--dfm "' + pDfm + '" --unit "' + ChangeFileExt(pDfm, '.pas') + '"';
  if pDataset <> '' then Result:= Result + ' --dataset "' + pDataset + '"';
  if pApply then Result:= Result + ' --apply';
end;

function FieldRepoEventGenArgs(const pDfm, pView: string; pApply: Boolean): string;
begin
  Result:= '--dfm "' + pDfm + '" --unit "' + ChangeFileExt(pDfm, '.pas') + '" --to "' + pView + '"';
  if pApply then Result:= Result + ' --apply';
end;

function FieldRepoFieldEventArgs(const pDfm, pDataset: string): string;
begin
  Result:= '--from-repository --to "' + pDfm + '"';
  if pDataset <> '' then Result:= Result + ' --dataset "' + pDataset + '"';
end;

function FieldRepoSuggestArgs(pDomain: Boolean; const pTables: string): string;
begin
  var Tables: string:= pTables.Replace(' ', '').Replace('"', '');
  if Tables = '' then Exit(if pDomain then '' else '--offers-only'); { suggest-by-domain prints the offers only anyway }
  Result:= '--table "' + Tables + '"' + (if pDomain then ' --all' else '');
end;

function InProcessApplyVerdict(pOutcome: TFaOutcome; const pTitle, pMessage: string; out pText: string): Boolean;
begin
  Result:= pOutcome <> faoFallback;
  case pOutcome of
    faoApplied: pText:= pTitle + ': applied to the open form (not saved; File > Revert undoes it)';
    faoFailed: pText:= pTitle + ': ' + pMessage;
  else
    pText:= 'in-process apply: ' + pMessage;
  end;
end;

function FieldRepoCommandLine(const pExe, pVerb, pProject, pExtra: string): string;
begin
  Result:= '"' + pExe + '" repo ' + pVerb + ' --project "' + pProject + '"';
  if pExtra <> '' then Result:= Result + ' ' + pExtra;
end;

{$IFNDEF CONSOLE}

{ The active project's file, or '' when no project is open. }
function ActiveProjectFile: string;
var
  Services: IOTAModuleServices;
  Group: IOTAProjectGroup;
begin
  Result:= '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, Services) then Exit;
  Group:= Services.MainProjectGroup;
  if (Group <> nil) and (Group.ActiveProject <> nil) then Result:= Group.ActiveProject.FileName;
end;

{ Engine exe and active project, or False after telling the user why not. }
function ResolveContext(out pExe, pProject: string): Boolean;
begin
  pProject:= '';
  Result:= RequireEngine(pExe);
  if not Result then
  begin
    ReportEngineMissing;
    Exit;
  end;
  pProject:= ActiveProjectFile;
  Result:= pProject <> '';
  if not Result then IdeShowMessage(NO_PROJECT_MSG);
end;

procedure ShowRunResult(const pTitle: string; pExitCode: Integer; const pOutput: string);
begin
  IdeShowMessage(pTitle + ' -- exit ' + IntToStr(pExitCode) + sLineBreak + sLineBreak + Trim(CliResultAsText(pOutput)));
end;

{ Starts the editor detached; the IDE does not wait for it. }
procedure LaunchEditor(const pEditorExe, pRepoPath: string);
var
  StartInfo: TStartupInfo;
  ProcInfo: TProcessInformation;
  CmdLine: string;
begin
  CmdLine:= '"' + pEditorExe + '" --repo "' + pRepoPath + '"' + ThemeLaunchArgs;
  ZeroMemory(@StartInfo, SizeOf(StartInfo));
  StartInfo.cb:= SizeOf(StartInfo);
  if CreateProcess(PChar(pEditorExe), PChar(CmdLine), nil, nil, False, 0, nil, nil, StartInfo, ProcInfo) then
  begin
    CloseHandle(ProcInfo.hThread);
    CloseHandle(ProcInfo.hProcess);
  end
  else IdeShowMessage('drag-lint: could not start ' + pEditorExe);
end;

procedure InvokeOpenEditor(Sender: TObject);
var
  Exe, Project, Output, RepoPath, EditorExe, PathValue: string;
  Json: TJSONValue;
  ExitCode: Integer;
begin
  if not ResolveContext(Exe, Project) then Exit;
  ExitCode:= RunCaptureStdout(FieldRepoCommandLine(Exe, 'info', Project, '--json'), Output, INFO_TIMEOUT_MS);
  if ExitCode <> 0 then
  begin
    IdeShowMessage('drag-lint: the field repository of this project could not be opened.' + sLineBreak + sLineBreak + Trim(CliResultAsText(Output)));
    Exit;
  end;
  RepoPath:= '';
  Json:= TJSONObject.ParseJSONValue(Output);
  try
    if (Json <> nil) and Json.TryGetValue<string>('path', PathValue) then RepoPath:= PathValue;
  finally
    Json.Free;
  end;
  EditorExe:= ExtractFilePath(Exe) + EDITOR_EXE;
  if not FileExists(EditorExe) then
  begin
    IdeShowMessage('drag-lint: ' + EDITOR_EXE + ' not found next to the engine (' + ExtractFilePath(Exe) + ').');
    Exit;
  end;
  LaunchEditor(EditorExe, RepoPath);
end;

{ pBaseCmd + pDryArgs (dry run), summary, the question pAsk, then pBaseCmd + pApplyArgs. }
procedure RunDryThenApply(const pTitle, pBaseCmd, pDryArgs, pApplyArgs: string; const pAsk: string = WRITE_FILES_ASK);
begin
  RunCliAsync(Trim(pBaseCmd + ' ' + pDryArgs),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      if pExitCode <> 0 then
      begin
        ShowRunResult(pTitle + ' (dry run)', pExitCode, FieldRepoRunSummary(pOutput, SUMMARY_LINES));
        Exit;
      end;
      if IdeMessageDlg(pTitle + ' -- dry run' + sLineBreak + sLineBreak + FieldRepoRunSummary(pOutput, SUMMARY_LINES) +
        sLineBreak + sLineBreak + pAsk, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
      var Before: TDiskStamps:= OpenFileStamps;
      RunCliAsync(pBaseCmd + ' ' + pApplyArgs,
        procedure(pApplyExit: Integer; const pApplyOutput: string)
        begin
          ReloadAfterRun(Before);
          ShowRunResult(pTitle, pApplyExit, FieldRepoRunSummary(pApplyOutput, SUMMARY_LINES));
        end, REPO_STALL_MS);
    end, REPO_STALL_MS);
end;

procedure InvokeRefreshSchema(Sender: TObject);
var
  Exe, Project, Connection: string;
begin
  if not ResolveContext(Exe, Project) then Exit;
  Connection:= '';
  if not IdeInputQuery('Refresh schema from database', MaskedPrompt('Firebird connection string (read-only, hidden):'), Connection) then Exit;
  Connection:= Trim(Connection);
  if (Connection = '') or Connection.Contains('"') then
  begin
    IdeShowMessage('drag-lint: give the connection string without double quotes');
    Exit;
  end;
  // 1.53: refresh-schema is a change set (dry run unless --apply); '--dry-run' keeps an older engine from writing here too.
  RunDryThenApply('repo refresh-schema',
    FieldRepoCommandLine(Exe, 'refresh-schema', Project, '--connection "' + Connection + '"'), '--dry-run', '--apply', REFRESH_ASK);
end;

procedure InvokeMemTableFromCsv(Sender: TObject);
var
  Exe, Csv, OutFile: string;
  Dlg: TOpenDialog;
begin
  if not RequireEngine(Exe) then
  begin
    ReportEngineMissing;
    Exit;
  end;
  Dlg:= TOpenDialog.Create(nil);
  try
    Dlg.Filter:= 'Field definition CSV (*.csv)|*.csv|All files (*.*)|*.*';
    if not Dlg.Execute then Exit;
    Csv:= Dlg.FileName;
  finally
    Dlg.Free;
  end;
  OutFile:= ChangeFileExt(Csv, '.memtable.pas');
  RunCliAsync('"' + Exe + '" repo gen-memtable --in "' + Csv + '" --output "' + OutFile + '"',
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      ShowRunResult('repo gen-memtable -> ' + OutFile, pExitCode, pOutput);
    end, REPO_STALL_MS);
end;

var
  { last folders picked in this IDE session (generator rows) }
  GCodeDir, GServerDir, GClientDir: string;

{ Lets the user pick a folder; starts in pStart (or the project folder). }
function PickFolder(const pCaption, pProject: string; var pDir: string): Boolean;
var
  Dir: string;
begin
  Dir:= if pDir <> '' then pDir else ExtractFileDir(pProject);
  Result:= SelectDirectory(pCaption, '', Dir, [sdNewUI], nil);
  if Result then pDir:= Dir;
end;

{ Asks for the folders of the _SERVER and _CLIENT units; a cancelled one stays '' and pTitle says so. pServerNeeded: the run stops
  without the first one. False = stopped, the user was told. }
function PickTwinFolders(const pCommand, pProject: string; pServerNeeded: Boolean; out pServerDir, pClientDir: string; var pTitle: string): Boolean;
var
  Note: string;
begin
  pServerDir:= '';
  pClientDir:= '';
  if PickFolder(TwinFolderCaption('_SERVER', pServerNeeded), pProject, GServerDir) then pServerDir:= GServerDir;
  if (not pServerNeeded or (pServerDir <> '')) and PickFolder(TwinFolderCaption('_CLIENT', False), pProject, GClientDir) then
    pClientDir:= GClientDir;
  Result:= if pServerNeeded then DataServiceScope(pServerDir, pClientDir, Note) else OrmTwinScope(pServerDir, pClientDir, Note);
  if not Result then IdeShowMessage(pCommand + ' ' + Note)
  else if Note <> '' then pTitle:= pTitle + ' (' + Note + ')';
end;

{ The index of the active project and its platform library, as far as the files exist. }
function ProjectIndexArgs: string;
begin
  var Db: string:= ResolvePrimaryIndexDb;
  if not FileExists(Db) then Db:= '';
  Result:= FieldRepoIndexArgs(Db, DLExistingLibraryDb);
end;

{ repo gen-orm (tables given) or update-orm (no tables: every existing unit). }
procedure InvokeOrmSource(Sender: TObject);
var
  Exe, Project, Tables, Sub, Title, ServerDir, ClientDir: string;
begin
  if not ResolveContext(Exe, Project) then Exit;
  if not PickFolder('Folder of the i<T>/u<T> ORM units (COMMON\OBJECTS)', Project, GCodeDir) then Exit;
  Tables:= '';
  if not IdeInputQuery('Generate / Update ORM Source', 'Tables for NEW units (comma-separated; empty = update the existing units of every table):', Tables) then Exit;
  Tables:= Trim(Tables);
  ServerDir:= '';
  ClientDir:= '';
  Title:= 'gen-orm';
  if Tables <> '' then Sub:= 'gen-orm'
  else
  begin
    Sub:= 'update-orm';
    Title:= Sub;
    if IdeMessageDlg('Also update the _SERVER and _CLIENT units?', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    begin
      if not PickTwinFolders('Generate / Update ORM Source', Project, False, ServerDir, ClientDir, Title) then Exit;
    end;
  end;
  RunDryThenApply('repo ' + Title,
    FieldRepoCommandLine(Exe, Sub, Project, Trim(FieldRepoGenArgs(GCodeDir, ServerDir, ClientDir, Tables, False) + ' ' + ProjectIndexArgs)), '', '--apply');
end;

{ repo gen-dataservice for the named tables. }
procedure InvokeDataService(Sender: TObject);
var
  Exe, Project, Tables, Title, ServerDir, ClientDir: string;
begin
  if not ResolveContext(Exe, Project) then Exit;
  Tables:= '';
  if not IdeInputQuery('Generate DataService Units', 'Tables (comma-separated):', Tables) then Exit;
  Tables:= Trim(Tables);
  if Tables = '' then
  begin
    IdeShowMessage('drag-lint: name at least one table');
    Exit;
  end;
  Title:= 'repo gen-dataservice';
  if not PickTwinFolders('Generate DataService Units', Project, True, ServerDir, ClientDir, Title) then Exit;
  RunDryThenApply(Title,
    FieldRepoCommandLine(Exe, 'gen-dataservice', Project, Trim(FieldRepoGenArgs('', ServerDir, ClientDir, Tables, False) + ' ' + ProjectIndexArgs)), '', '--apply');
end;

{ The unit in the active editor (.pas of a form), or ''. }
function ActiveUnitFile: string;
var
  Services: IOTAModuleServices;
  Module: IOTAModule;
begin
  Result:= '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, Services) then Exit;
  Module:= Services.CurrentModule;
  if Module <> nil then Result:= ChangeFileExt(Module.FileName, '.pas');
end;

{ repo gen-param-array on the active unit: --plan, confirm, --apply through the compile gate. }
procedure InvokeParamArray(Sender: TObject);
var
  Exe, Project, UnitFile, Prep, Base: string;
begin
  if not ResolveContext(Exe, Project) then Exit;
  UnitFile:= ActiveUnitFile;
  if (UnitFile = '') or not FileExists(UnitFile) then
  begin
    IdeShowMessage('drag-lint: open the form unit first (and save it); the assistant reads its .pas and .dfm from disk.');
    Exit;
  end;
  case IdeMessageDlg('Prepare the queries first (SELECT -> the update object''s INSERT SQL, update object / schema adapter renamed ZZZ*, persistent fields removed)?',
    mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes: Prep:= ' --prepare-queries';
    mrNo: Prep:= '';
  else
    Exit;
  end;
  Base:= '"' + Exe + '" repo gen-param-array --in "' + UnitFile + '"' + Prep;
  RunDryThenApply('repo gen-param-array', Base, '--plan', '--apply --project "' + Project + '"');
end;

{ ---- 1.54 TT-DIALOG: the form in the editor ---- }

type
  { The form a field command works on, read at the click. }
  TFormContext = record
    Title: string;
    Exe: string;
    Project: string;
    Dfm: string;
    Selected: TArray<string>; // components selected in the designer
    procedure Show(const pText: string);
    procedure Guarded(const pStep: TProc);
  end;

  TFormStep = reference to procedure(const pOutput: string);
  TDatasetStep = reference to procedure(const pForm: TFormContext; const pDataset: string);

procedure TFormContext.Show(const pText: string);
begin
  IdeShowMessage(Title + sLineBreak + sLineBreak + pText);
end;

{ Runs the answer to an engine run: the async runner would only log what it raises. }
procedure TFormContext.Guarded(const pStep: TProc);
begin
  try
    pStep();
  except
    on E: EAbort do DLT('field-repository', Title + ': ' + E.Message);
    on E: Exception do
    begin
      DLT('field-repository', Title + ': ' + E.ClassName + ': ' + E.Message);
      Show('this step failed: ' + E.ClassName + ': ' + E.Message);
    end;
  end;
end;

{ The open module of a form's unit, or nil. }
function OpenModuleOf(const pDfm: string): IOTAModule;
var
  Services: IOTAModuleServices;
begin
  Result:= nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, Services) then Result:= Services.FindModule(ChangeFileExt(pDfm, '.pas'));
end;

function ModuleIsDirty(const pModule: IOTAModule): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if pModule = nil then Exit;
  for I:= 0 to pModule.ModuleFileCount - 1 do
    if pModule.ModuleFileEditors[I].Modified then Exit(True);
end;

{ The engine reads the form from disk. }
function SavedOrClean(const pModule: IOTAModule): Boolean;
begin
  Result:= not ModuleIsDirty(pModule);
  if Result then Exit;
  if IdeMessageDlg(ExtractFileName(pModule.FileName) + ' has unsaved changes. Save it and continue?',
    mtConfirmation, [mbYes, mbCancel], 0) = mrYes then Result:= pModule.Save(False, True);
end;

{ The designer holds real components in this process, so the handle is the component. }
function SelectedComponents(const pModule: IOTAModule): TArray<string>;
var
  Designer: IOTAFormEditor;
  Obj: TObject;
  I, J: Integer;
begin
  Result:= nil;
  for I:= 0 to pModule.ModuleFileCount - 1 do
  begin
    if not Supports(pModule.ModuleFileEditors[I], IOTAFormEditor, Designer) then Continue;
    for J:= 0 to Designer.GetSelCount - 1 do
    begin
      Obj:= TObject(Designer.GetSelComponent(J).GetComponentHandle);
      if Obj is TComponent then Result:= Result + [TComponent(Obj).Name];
    end;
  end;
end;

{ Engine, project and the saved form in the editor, or False after telling the user why not. }
function ResolveForm(const pTitle: string; out pForm: TFormContext): Boolean;
var
  Services: IOTAModuleServices;
  Module: IOTAModule;
begin
  pForm:= Default(TFormContext);
  pForm.Title:= 'drag-lint: ' + pTitle;
  Result:= ResolveContext(pForm.Exe, pForm.Project);
  if not Result then Exit;
  Module:= nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, Services) then Module:= Services.CurrentModule;
  if Module <> nil then
  begin
    pForm.Dfm:= ChangeFileExt(Module.FileName, '.dfm');
    pForm.Selected:= SelectedComponents(Module);
    if FileExists(pForm.Dfm) then Exit(SavedOrClean(Module));
  end;
  Result:= False;
  pForm.Show('open the form first; its fields are read from the .dfm on disk.');
end;

{ One `repo` run off the main thread; pNext gets the output of a run that succeeded. }
procedure RunFormStep(const pForm: TFormContext; const pSub, pArgs: string; const pNext: TFormStep);
var
  Form: TFormContext;
  Next: TFormStep;
begin
  Form:= pForm;
  Next:= pNext;
  RunCliAsync(FieldRepoCommandLine(pForm.Exe, pSub, pForm.Project, pArgs),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      Form.Guarded(
        procedure
        begin
          if pExitCode = 0 then Next(pOutput) else ShowRunResult(Form.Title, pExitCode, ApplyLog(pOutput, SUMMARY_LINES));
        end);
    end, REPO_STALL_MS);
end;

{ Size and time of the form's two files on disk. }
function DiskStamp(const pDfm: string): string;

  function One(const pFile: string): string;
  begin
    Result:= if FileExists(pFile) then DateToISO8601(TFile.GetLastWriteTimeUtc(pFile)) + ' ' + IntToStr(TFile.GetSize(pFile)) else '-';
  end;

begin
  Result:= One(pDfm) + ' ' + One(ChangeFileExt(pDfm, '.pas'));
end;

{ Reloads the form; '' or why it failed. }
function ReloadModule(const pModule: IOTAModule): string;
begin
  Result:= '';
  try
    pModule.Refresh(True);
  except
    on E: Exception do
    begin
      Result:= E.ClassName + ': ' + E.Message;
      DLT('field-repository', 'reload ' + pModule.FileName + ': ' + Result);
    end;
  end;
end;

{ The form in the editor after a write run; pBefore = DiskStamp before it. Its edits since then are looked for now: the run
  was not on the main thread. Returns what the user must know, '' = the editor holds what is on disk. }
function AfterWrite(const pForm: TFormContext; pExitCode: Integer; const pBefore: string): string;
var
  Module: IOTAModule;
  Step: TFsReload;
  Error: string;
begin
  Module:= OpenModuleOf(pForm.Dfm);
  Step:= ReloadStep(pExitCode, Module <> nil, ModuleIsDirty(Module), DiskStamp(pForm.Dfm) <> pBefore);
  if (Step = frAsk) and (IdeMessageDlg(ExtractFileName(pForm.Dfm) + ': the run failed, but files on disk were changed. Reload the form from disk?',
    mtConfirmation, [mbYes, mbNo], 0) = mrYes) then Step:= frReload;
  Error:= if Step = frReload then ReloadModule(Module) else '';
  if Error <> '' then Step:= frFailed;
  Result:= ApplyNotice(Step, ExtractFileName(pForm.Dfm), Error);
end;

{ The run that writes exactly the checked changes. write-dfm (1.61 TTOTA) first tries the form open in the designer: applied or
  failed ends the run here, a fallback runs the disk path below. The callers refused a dirty form before this: the plan was made
  from the .dfm on disk. pDataset = the --dataset of a write-dfm run. }
procedure ApplySelection(const pForm: TFormContext; const pSub, pArgs: string; const pPlan: TFsPlan; const pDataset: string = '');
var
  SelectFile, SubVerb, Before, Msg, Text: string;
  Form: TFormContext;
  Outcome: TFaOutcome;
begin
  Form:= pForm;
  SubVerb:= pSub;
  if SubVerb = SUB_WRITE_DFM then
  begin
    Outcome:= ApplyPlanInProcess(OpenModuleOf(Form.Dfm), pDataset, pPlan, Msg); { fills Msg, which the next line reads }
    if InProcessApplyVerdict(Outcome, Form.Title, Msg, Text) then
    begin
      IdeShowMessage(Text);
      Exit;
    end;
    DLT('field-repository', Text);
  end;
  Before:= DiskStamp(Form.Dfm);
  SelectFile:= TPath.Combine(TPath.GetTempPath, 'drag-lint-select-' + TGUID.NewGuid.ToString + '.txt');
  TFile.WriteAllText(SelectFile, pPlan.SelectFileText);
  RunCliAsync(FieldRepoCommandLine(Form.Exe, SubVerb, Form.Project, SelectRunArgs(pArgs, SelectFile)),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      System.SysUtils.DeleteFile(SelectFile);
      Form.Guarded(
        procedure
        var
          Notice: string;
        begin
          Notice:= if (SubVerb = SUB_WRITE_DFM) or (SubVerb = SUB_WRITE_GRID) or (SubVerb = SUB_SETUP_LIKE) or (SubVerb = SUB_SYNC_EVENTS) then AfterWrite(Form, pExitCode, Before) else '';
          if Notice = '' then ShowRunResult(Form.Title, pExitCode, ApplyLog(pOutput, SUMMARY_LINES))
          else IdeShowMessage(Form.Title + (if pExitCode = 0 then '' else ' -- exit ' + IntToStr(pExitCode)) + sLineBreak + sLineBreak + Notice + sLineBreak + sLineBreak + ApplyLog(pOutput, SUMMARY_LINES));
        end);
    end, REPO_STALL_MS);
end;

{ The plan of a dry run, or False after showing why there is none. }
function PlanOf(const pForm: TFormContext; const pOutput: string; out pPlan: TFsPlan): Boolean;
var
  Error: string;
begin
  Result:= ParsePlan(pOutput, pPlan, Error);
  if not Result then pForm.Show(Error);
end;

{ Asks for the changes of a dry run; False = nothing to write. }
function Confirmed(const pForm: TFormContext; var pPlan: TFsPlan): Boolean;
begin
  Result:= Length(pPlan.Changes) > 0;
  if Result then Result:= ConfirmChanges(pForm.Title, pPlan, ApplyIdeTheme) and (pPlan.CheckedCount > 0)
  else pForm.Show('no difference' + sLineBreak + string.Join(sLineBreak, pPlan.Warnings));
end;

{ repo read-dfm: dry run, confirm, dry run again (its ids have no plan id), apply. }
procedure ReadFields(const pForm: TFormContext; const pDataset: string);
var
  Form: TFormContext;
  Args: string;
begin
  Form:= pForm;
  Args:= ReadDfmArgs(Form.Dfm, pDataset, '');
  RunFormStep(Form, SUB_READ_DFM, Args + JSON_FLAG,
    procedure(const pOutput: string)
    var
      Plan: TFsPlan;
    begin
      if not PlanOf(Form, pOutput, Plan) or not Confirmed(Form, Plan) then Exit;
      RunFormStep(Form, SUB_READ_DFM, Args + JSON_FLAG,
        procedure(const pAgain: string)
        var
          Newer: TFsPlan;
        begin
          if not PlanOf(Form, pAgain, Newer) then Exit;
          if ModuleIsDirty(OpenModuleOf(Form.Dfm)) then Form.Show(NOT_WRITTEN_DIRTY)
          else if Newer.Fingerprint = Plan.Fingerprint then ApplySelection(Form, SUB_READ_DFM, Args, Plan)
          else Form.Show('the form or the repository changed meanwhile: nothing written');
        end);
    end);
end;

{ repo write-dfm for the fields the user selected: dry run, confirm, apply with the plan id. }
procedure WriteSelection(const pForm: TFormContext; const pDataset: string; pSelection: TFieldSelection);
var
  Form: TFormContext;
  Args, Dataset: string;
  Removed: TArray<string>;
begin
  Form:= pForm;
  Dataset:= pDataset;
  Args:= WriteDfmArgs(Form.Dfm, pDataset, pSelection.Names, '');
  Removed:= pSelection.RemovedComponents;
  RunFormStep(Form, SUB_WRITE_DFM, Args + JSON_FLAG,
    procedure(const pOutput: string)
    var
      Plan: TFsPlan;
    begin
      if not PlanOf(Form, pOutput, Plan) then Exit;
      Plan.KeepAllBut(Removed);
      if not Confirmed(Form, Plan) then Exit;
      if ModuleIsDirty(OpenModuleOf(Form.Dfm)) then Form.Show(NOT_WRITTEN_DIRTY)
      else ApplySelection(Form, SUB_WRITE_DFM, Args, Plan, Dataset);
    end);
end;

{ 1.63 LK-MENU K7: the last quiet run before the dialog, `repo lookup-source --form --json`: the tier row and the source column. An
  engine without the verb, a form without lookups or a failed run only leaves the tier `unknown` and the column blank.
  Takes over pSelection and frees it. }
procedure ShowFieldsWithLookup(const pForm: TFormContext; const pDataset, pTitle: string; pSelection: TFieldSelection);
var
  Form: TFormContext;
  Selection: TFieldSelection;
  Dataset, Title: string;
begin
  Form:= pForm;
  Selection:= pSelection;
  Dataset:= pDataset;
  Title:= pTitle;
  RunCliAsync(FieldRepoCommandLine(Form.Exe, SUB_LOOKUP_SOURCE, Form.Project,
      '--form ' + AnsiQuotedStr(Form.Dfm, '"') + ' ' + JSON_FLAG),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      Form.Guarded(
        procedure
        begin
          try
            if pExitCode = 0 then Selection.ApplyLookupSource(pOutput, Dataset);
            if SelectFields(Title, Selection, ApplyIdeTheme) then WriteSelection(Form, Dataset, Selection);
          finally
            Selection.Free;
          end;
        end);
    end, REPO_STALL_MS);
end;

{ The dialog with the usage icons (UI-P): one `repo field-usage` run for the rows, quietly - an engine without that verb, or a
  project without an index, only leaves the icons blank. Takes over pSelection and frees it. }
procedure ShowFieldsWithUsage(const pForm: TFormContext; const pDataset, pTitle: string; pSelection: TFieldSelection);
var
  Form: TFormContext;
  Selection: TFieldSelection;
  Dataset, Title: string;
begin
  Form:= pForm;
  Selection:= pSelection;
  Dataset:= pDataset;
  Title:= pTitle;
  RunCliAsync(FieldRepoCommandLine(Form.Exe, SUB_FIELD_USAGE, Form.Project,
      '--fields ' + AnsiQuotedStr(Selection.FieldList, '"') + ' ' + JSON_FLAG),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      Form.Guarded(
        procedure
        begin
          try
            if pExitCode = 0 then Selection.ApplyUsage(pOutput);
          except
            Selection.Free;
            raise;
          end;
          ShowFieldsWithLookup(Form, Dataset, Title, Selection);
        end);
    end, REPO_STALL_MS);
end;

{ The field-selection dialog of one dataset (FR-2). }
procedure SelectDatasetFields(const pForm: TFormContext; const pDataset: string);
var
  Form: TFormContext;
begin
  Form:= pForm;
  RunFormStep(Form, SUB_READ_DFM, ReadDfmArgs(Form.Dfm, pDataset, JSON_FLAG),
    procedure(const pOutput: string)
    var
      Datasets: TArray<TFsDataset>;
      Selection: TFieldSelection;
      Error, Title: string;
    begin
      if not ParseDatasets(pOutput, Datasets, Error) or (Length(Datasets) = 0) then
      begin
        Form.Show(Error);
        Exit;
      end;
      Title:= Form.Title + ' -- ' + Datasets[0].Caption + ', table ' + Datasets[0].TableName;
      Selection:= TFieldSelection.Create(Datasets[0]);
      try
        if Selection.HasTable then
          ShowFieldsWithUsage(Form, Datasets[0].Name, Title, Selection)
        else
        begin
          Form.Show(Selection.Refusal);
          Selection.Free;
        end;
      except
        Selection.Free;
        raise;
      end;
    end);
end;

{ The dataset or grid of pDatasets selected in the designer, the only one, or the one the user picks; pNext gets its name. }
procedure ChooseOne(const pForm: TFormContext; const pDatasets: TArray<TFsDataset>; const pNext: TDatasetStep);
var
  Index: Integer;
begin
  Index:= DatasetToUse(pDatasets, pForm.Selected);
  if (Index < 0) and not PickDataset(pForm.Title, pDatasets, ApplyIdeTheme, Index) then Exit;
  if (Index >= 0) and (Index < Length(pDatasets)) then pNext(pForm, pDatasets[Index].Name);
end;

{ The dataset selected in the designer, the only one, or the one the user picks. }
procedure ForDataset(const pForm: TFormContext; const pNext: TDatasetStep);
var
  Form: TFormContext;
  Next: TDatasetStep;
begin
  Form:= pForm;
  Next:= pNext;
  RunFormStep(Form, SUB_READ_DFM, ReadDfmArgs(Form.Dfm, '', JSON_FLAG),
    procedure(const pOutput: string)
    var
      Datasets: TArray<TFsDataset>;
      Error: string;
    begin
      if ParseDatasets(pOutput, Datasets, Error) and (Length(Datasets) = 0) then Error:= 'the form has no dataset';
      if Error <> '' then
      begin
        Form.Show(Error);
        Exit;
      end;
      ChooseOne(Form, Datasets, Next);
    end);
end;

procedure InvokeReadDataset(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Read Field Info from Dataset', Form) then ForDataset(Form, ReadFields);
end;

procedure InvokeReadForm(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Read Field Info from All Datasets on Form', Form) then ReadFields(Form, '');
end;

procedure InvokeSelectFields(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Write Field Info into Dataset', Form) then ForDataset(Form, SelectDatasetFields);
end;

{ Asks for the changes of a write-grid dry run in the property diff dialog (1.62): the inserts and, with --columns, the
  differing properties of the chosen columns. False = nothing to write. }
function ConfirmedGridDiff(const pForm: TFormContext; const pOutput: string; var pPlan: TFsPlan): Boolean;
begin
  Result:= Length(pPlan.Changes) > 0;
  if Result then Result:= ConfirmGridPropDiff(pOutput, pPlan) and (pPlan.CheckedCount > 0)
  else pForm.Show('no difference' + sLineBreak + string.Join(sLineBreak, pPlan.Warnings));
end;

{ write-grid, last step: the property diff dialog over the dry run pOutput, then the apply run. pColumns ('' = none) is part
  of the plan id, so the dry run the dialog reads and the apply run both carry it. }
procedure ConfirmGridWrite(const pForm: TFormContext; const pView, pColumns, pOutput: string);
var
  Plan: TFsPlan;
begin
  if not PlanOf(pForm, pOutput, Plan) or not ConfirmedGridDiff(pForm, pOutput, Plan) then Exit;
  if ModuleIsDirty(OpenModuleOf(pForm.Dfm)) then pForm.Show(NOT_WRITTEN_DIRTY)
  else ApplySelection(pForm, SUB_WRITE_GRID, GridArgs(SUB_WRITE_GRID, pForm.Dfm, pView, False) + pColumns, Plan);
end;

{ write-grid with the columns compared (pColumns <> ''): the dry run is repeated with them, then ConfirmGridWrite. }
procedure WriteGridConfirm(const pForm: TFormContext; const pView, pColumns, pFirst: string);
var
  Form: TFormContext;
  View, Columns: string;
begin
  Form:= pForm;
  View:= pView;
  Columns:= pColumns;
  if Columns = '' then ConfirmGridWrite(Form, View, Columns, pFirst)
  else RunFormStep(Form, SUB_WRITE_GRID, GridArgs(SUB_WRITE_GRID, Form.Dfm, View, True) + Columns,
    procedure(const pOutput: string)
    begin
      ConfirmGridWrite(Form, View, Columns, pOutput);
    end);
end;
{ repo read-grid / write-grid on the view pView ('' = every grid, read only): dry run, confirm, apply with the plan id.
  write-grid (1.62): the columns selected in the designer, else the ones the user picks (over the dry run's existing
  columns), are compared with the repository; the dialog is the property diff. OK with none ticked is the 1.61 write:
  no --columns, the missing columns are inserted; only Cancel stops. }
procedure GridPlan(const pForm: TFormContext; const pSub, pView: string);
var
  Form: TFormContext;
  Sub, View: string;
begin
  Form:= pForm;
  Sub:= pSub;
  View:= pView;
  RunFormStep(Form, Sub, GridArgs(Sub, Form.Dfm, View, True),
    procedure(const pOutput: string)
    var
      Plan: TFsPlan;
      Existing, Chosen: TArray<string>;
    begin
      if Sub = SUB_WRITE_GRID then
      begin
        Existing:= GridExistingColumns(pOutput);
        Chosen:= GridColumnsOfSelection(Form.Selected, Existing);
        if (Length(Chosen) = 0) and (Length(Existing) > 0) and not PickGridColumns(Existing, Chosen) then Exit;
        WriteGridConfirm(Form, View, GridColumnsArg(Chosen), pOutput);
        Exit;
      end;
      if not PlanOf(Form, pOutput, Plan) or not Confirmed(Form, Plan) then Exit;
      if ModuleIsDirty(OpenModuleOf(Form.Dfm)) then Form.Show(NOT_WRITTEN_DIRTY)
      else ApplySelection(Form, Sub, GridArgs(Sub, Form.Dfm, View, False), Plan);
    end);
end;
procedure ReadGrid(const pForm: TFormContext; const pView: string);
begin
  GridPlan(pForm, SUB_READ_GRID, pView);
end;

procedure WriteGrid(const pForm: TFormContext; const pView: string);
begin
  GridPlan(pForm, SUB_WRITE_GRID, pView);
end;

{ The grid selected in the designer, the only one, or the one the user picks (the views come from a read-only dry run). }
procedure ForGridView(const pForm: TFormContext; const pNext: TDatasetStep);
var
  Form: TFormContext;
  Next: TDatasetStep;
begin
  Form:= pForm;
  Next:= pNext;
  RunFormStep(Form, SUB_READ_GRID, GridArgs(SUB_READ_GRID, Form.Dfm, '', True),
    procedure(const pOutput: string)
    var
      Views: TArray<TFsDataset>;
      Error: string;
    begin
      if ParseGridViews(pOutput, Views, Error) and (Length(Views) = 0) then Error:= 'the form has no grid';
      if Error <> '' then
      begin
        Form.Show(Error);
        Exit;
      end;
      ChooseOne(Form, Views, Next);
    end);
end;

{ 1.61 FR2-MENU: repo gen-calc / gen-events on the saved form: dry run, summary, question, then one --apply run; the module is
  reloaded as after a write-dfm run. pArgs(True) = the apply arguments. }
procedure GenerateIntoForm(const pForm: TFormContext; const pSub: string; const pArgs: TFunc<Boolean, string>);
var
  Form: TFormContext;
  Sub: string;
  Args: TFunc<Boolean, string>;
begin
  Form:= pForm;
  Sub:= pSub;
  Args:= pArgs;
  RunCliAsync(FieldRepoCommandLine(Form.Exe, Sub, Form.Project, Args(False)),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      Form.Guarded(
        procedure
        var
          Before: string;
        begin
          if pExitCode <> 0 then
          begin
            ShowRunResult(Form.Title + ' (dry run)', pExitCode, FieldRepoRunSummary(pOutput, SUMMARY_LINES));
            Exit;
          end;
          if IdeMessageDlg(Form.Title + ' -- dry run' + sLineBreak + sLineBreak + FieldRepoRunSummary(pOutput, SUMMARY_LINES) +
            sLineBreak + sLineBreak + WRITE_FILES_ASK, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
          if ModuleIsDirty(OpenModuleOf(Form.Dfm)) then
          begin
            Form.Show(NOT_WRITTEN_DIRTY);
            Exit;
          end;
          Before:= DiskStamp(Form.Dfm);
          RunCliAsync(FieldRepoCommandLine(Form.Exe, Sub, Form.Project, Args(True)),
            procedure(pApplyExit: Integer; const pApplyOutput: string)
            begin
              Form.Guarded(
                procedure
                var
                  Notice: string;
                begin
                  Notice:= AfterWrite(Form, pApplyExit, Before);
                  if Notice = '' then ShowRunResult(Form.Title, pApplyExit, FieldRepoRunSummary(pApplyOutput, SUMMARY_LINES))
                  else IdeShowMessage(Form.Title + sLineBreak + sLineBreak + Notice + sLineBreak + sLineBreak + FieldRepoRunSummary(pApplyOutput, SUMMARY_LINES));
                end);
            end, REPO_STALL_MS);
        end);
    end, REPO_STALL_MS);
end;

procedure InvokeGenCalc(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Generate Calculated-Field Handlers', Form) then
    ForDataset(Form,
      procedure(const pForm: TFormContext; const pDataset: string)
      var
        Dataset: string;
      begin
        Dataset:= pDataset;
        GenerateIntoForm(pForm, SUB_GEN_CALC,
          function(pApply: Boolean): string
          begin
            Result:= FieldRepoCalcGenArgs(pForm.Dfm, Dataset, pApply);
          end);
      end);
end;

procedure InvokeGenEvents(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Generate Grid Column Events', Form) then
    ForGridView(Form,
      procedure(const pForm: TFormContext; const pView: string)
      var
        View: string;
      begin
        View:= pView;
        GenerateIntoForm(pForm, SUB_GEN_EVENTS,
          function(pApply: Boolean): string
          begin
            Result:= FieldRepoEventGenArgs(pForm.Dfm, View, pApply);
          end);
      end);
end;

procedure InvokeReadGrid(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Read from Grid or Layout', Form) then ForGridView(Form, ReadGrid);
end;

procedure InvokeReadAllGrids(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Read from All Grids on This Form', Form) then ReadGrid(Form, '');
end;

procedure InvokeWriteGrid(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Write to Grid or Layout', Form) then ForGridView(Form, WriteGrid);
end;

{ 1.62 FR3-MENU: repo lookup-source on the saved form -- report only (nothing is written): per lookup field the dataset that
  holds the lookup table unfiltered (PROVED / ACCEPTED / RANKED), the generated fallback, or BLOCKED with the reason. }
procedure InvokeLookupSource(Sender: TObject);
var
  Form: TFormContext;
begin
  if not ResolveForm('Lookup Sources of This Form', Form) then Exit;
  RunFormStep(Form, SUB_LOOKUP_SOURCE, '--form "' + Form.Dfm + '"',
    procedure(const pOutput: string)
    begin
      ShowRunResult(Form.Title, 0, pOutput);
    end);
end;

{ ---- 2.14 LIKETHAT314: repo setup-like ---- }

{ Takes the last run of a verb on the form back and shows the form as it is on disk then. }
procedure UndoLastRun(const pForm: TFormContext; const pSub: string);
var
  Form: TFormContext;
  Before: string;
begin
  Form:= pForm;
  Before:= DiskStamp(Form.Dfm);
  RunCliAsync(FieldRepoCommandLine(Form.Exe, pSub, Form.Project, SlUndoArgs(Form.Dfm)),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      Form.Guarded(
        procedure
        var
          Notice: string;
        begin
          Notice:= AfterWrite(Form, pExitCode, Before);
          if Notice <> '' then Form.Show(Notice);
          ShowRunResult(Form.Title, pExitCode, ApplyLog(pOutput, SUMMARY_LINES));
        end);
    end, REPO_STALL_MS);
end;

{ The plan, the changes the user keeps, the run that writes them. }
procedure PlanSetupLike(const pForm: TFormContext; const pRequest: TSlRequest);
var
  Form: TFormContext;
  Args: string;
begin
  Form:= pForm;
  Args:= pRequest.Args;
  if ModuleIsDirty(OpenModuleOf(pRequest.Source.Dfm)) then
  begin
    Form.Show(ExtractFileName(pRequest.Source.Dfm) + ' has unsaved changes: save it first, it is read from disk.');
    Exit;
  end;
  RunFormStep(Form, SUB_SETUP_LIKE, Args + ' ' + JSON_FLAG,
    procedure(const pOutput: string)
    var
      Plan: TFsPlan;
    begin
      if not PlanOf(Form, pOutput, Plan) or not Confirmed(Form, Plan) then Exit;
      if ModuleIsDirty(OpenModuleOf(Form.Dfm)) then Form.Show(NOT_WRITTEN_DIRTY)
      else ApplySelection(Form, SUB_SETUP_LIKE, Args, Plan);
    end);
end;

{ ---- 2.16 FIELDREPO316: repo sync-events --from-repository ---- }

{ The field events the repository holds for a dataset of the form: handler, declaration, event and code as one plan. A form that
  is up to date gives an empty plan. }
procedure InvokeFieldEvents(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Write Field Events into Dataset', Form) then
    ForDataset(Form,
      procedure(const pForm: TFormContext; const pDataset: string)
      var
        Target: TFormContext;
        Args: string;
      begin
        Target:= pForm;
        Args:= FieldRepoFieldEventArgs(Target.Dfm, pDataset);
        RunFormStep(Target, SUB_SYNC_EVENTS, Args + ' ' + JSON_FLAG,
          procedure(const pOutput: string)
          var
            Plan: TFsPlan;
          begin
            if not PlanOf(Target, pOutput, Plan) or not Confirmed(Target, Plan) then Exit;
            if ModuleIsDirty(OpenModuleOf(Target.Dfm)) then Target.Show(NOT_WRITTEN_DIRTY)
            else ApplySelection(Target, SUB_SYNC_EVENTS, Args, Plan);
          end);
      end);
end;

procedure InvokeUndoFieldEvents(Sender: TObject);
var
  Form: TFormContext;
begin
  if ResolveForm('Undo Field Events of This Form', Form) then UndoLastRun(Form, SUB_SYNC_EVENTS);
end;

{ ---- 2.14 PREVIEW315: repo preview-change ---- }

var
  GLastPreview: TPreviewRequest; { shown again by the next dialog; the connection string is not kept }

{ Read only: the page is the whole result. A refusal leaves no page, and its reason is shown. }
procedure InvokePreviewChange(Sender: TObject);
var
  Exe, Project: string;
begin
  if not ResolveContext(Exe, Project) then Exit;
  var Request: TPreviewRequest:= GLastPreview;
  if not AskPreviewChange(ApplyIdeTheme, Request) then Exit;
  var Page: string:= PreviewPagePath(Project, Request.Field);
  try
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Page));
    if FileExists(Page) then TFile.Delete(Page); { an old page would pass for the new one }
  except
    on E: Exception do
    begin
      IdeShowMessage('drag-lint: the page cannot be written: ' + E.Message);
      Exit;
    end;
  end;
  var Title: string:= 'Change of ' + Request.Field;
  RunCliAsync(FieldRepoCommandLine(Exe, SUB_PREVIEW_CHANGE, Project, Request.Args(Page)),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      if (pExitCode <> 0) or not FileExists(Page) then ShowRunResult(Title, pExitCode, pOutput)
      else if ChartPanelAvailable then ShowChartBundle(Page, Title, ctmNew, '')
      else OpenPageInBrowser(Page);
    end, REPO_STALL_MS);
  Request.Connection:= '';
  GLastPreview:= Request;
end;

procedure InvokeSetupLike(Sender: TObject);
var
  Form: TFormContext;
  Request: TSlRequest;
  Lister: TSlLister;
begin
  if not ResolveForm('Set Up Dataset and Grid Like Another One', Form) then Exit;
  Lister:= function(const pDfm: string; out pDatasets: TArray<TSlDataset>): string
    var
      Output: string;
    begin
      pDatasets:= nil;
      if RunCaptureStdout(FieldRepoCommandLine(Form.Exe, SUB_SETUP_LIKE, Form.Project, SlListArgs(pDfm)), Output, INFO_TIMEOUT_MS) = 0 then
        Result:= ParseSlDatasets(Output, pDatasets)
      else Result:= 'the form cannot be read: ' + Trim(Output);
    end;
  case AskSetupLike(Form.Dfm, Form.Selected, Lister, ApplyIdeTheme, Request) of
    slaPlan: PlanSetupLike(Form, Request);
    slaUndo: UndoLastRun(Form, SUB_SETUP_LIKE);
  end;
end;
{ ---- 2.14 SUGGEST315: repo suggest-by-name; 2.20: repo suggest-by-domain ---- }

{ Values for fields that have none; nothing is checked until the user checks it. The empty form file is no form: ApplySelection
  then has nothing to reload. }
procedure Suggest(pDomain: Boolean; const pWhat, pPrompt: string);
var
  Form: TFormContext;
  Sub, Tables, Args: string;
begin
  Form:= Default(TFormContext);
  Form.Title:= 'drag-lint: ' + pWhat;
  if not ResolveContext(Form.Exe, Form.Project) then Exit;
  Tables:= '';
  if not IdeInputQuery(pWhat, pPrompt, Tables) then Exit;
  Sub:= if pDomain then SUB_SUGGEST_DOMAIN else SUB_SUGGEST;
  Args:= FieldRepoSuggestArgs(pDomain, Tables);
  RunFormStep(Form, Sub, Args + ' ' + JSON_FLAG,
    procedure(const pOutput: string)
    var
      Plan: TFsPlan;
    begin
      if PlanOf(Form, pOutput, Plan) and Confirmed(Form, Plan) then ApplySelection(Form, Sub, Args, Plan);
    end);
end;

{ Captions and widths other tables have for a column of the same name. }
procedure InvokeSuggestByName(Sender: TObject);
begin
  Suggest(False, 'Suggest Captions and Widths', 'Tables to fill, with commas (empty = all; only what other tables agree on):');
end;

{ Formats and alignment the other fields of the same database domain have. }
procedure InvokeSuggestByDomain(Sender: TObject);
begin
  Suggest(True, 'Suggest Formats and Alignment', 'Tables to fill, with commas (empty = all; only what the domain agrees on):');
end;
{$ELSE}

procedure InvokeSuggestByName(Sender: TObject);
begin
  Cmd152NotYetAvailable(SUGGEST_CMD_ID);
end;

procedure InvokeSuggestByDomain(Sender: TObject);
begin
  Cmd152NotYetAvailable(SUGGEST_DOMAIN_CMD_ID);
end;

procedure InvokeGenCalc(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-14-gen-calc');
end;

procedure InvokeGenEvents(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-15-gen-events');
end;

procedure InvokeReadGrid(Sender: TObject);
begin
  Cmd152NotYetAvailable(READ_GRID_CMD_ID);
end;

procedure InvokeReadAllGrids(Sender: TObject);
begin
  Cmd152NotYetAvailable(READ_ALL_GRIDS_CMD_ID);
end;

procedure InvokeWriteGrid(Sender: TObject);
begin
  Cmd152NotYetAvailable(WRITE_GRID_CMD_ID);
end;

procedure InvokeLookupSource(Sender: TObject);
begin
  Cmd152NotYetAvailable(LOOKUP_SOURCE_CMD_ID);
end;

procedure InvokeFieldEvents(Sender: TObject);
begin
  Cmd152NotYetAvailable(FIELD_EVENTS_CMD_ID);
end;

procedure InvokeUndoFieldEvents(Sender: TObject);
begin
  Cmd152NotYetAvailable(UNDO_FIELD_EVENTS_CMD_ID);
end;

procedure InvokePreviewChange(Sender: TObject);
begin
  Cmd152NotYetAvailable(PREVIEW_CHANGE_CMD_ID);
end;

procedure InvokeSetupLike(Sender: TObject);
begin
  Cmd152NotYetAvailable(SETUP_LIKE_CMD_ID);
end;

procedure InvokeReadDataset(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-07-read-dataset');
end;

procedure InvokeReadForm(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-08-read-form');
end;

procedure InvokeSelectFields(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-09-select-fields');
end;

procedure InvokeOpenEditor(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository');
end;

procedure InvokeRefreshSchema(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-02-refresh');
end;

procedure InvokeMemTableFromCsv(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-05-memtable');
end;

procedure InvokeOrmSource(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-03-orm');
end;

procedure InvokeDataService(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-04-dataservice');
end;

procedure InvokeParamArray(Sender: TObject);
begin
  Cmd152NotYetAvailable('field-repository-06-paramarray');
end;

{$ENDIF}

procedure RegisterRow(const pId, pCaption: string; pVisible: Boolean; pClick: TCmd152Click);
var
  Command: TCmd152Command;
begin
  Command.Id:= pId;
  Command.OwnerLane:= OWNER_LANE;
  Command.ParentPath:= PARENT_PATH;
  Command.AfterCaption:= '';
  Command.Caption:= pCaption;
  Command.Visible:= pVisible;
  Command.Click:= pClick;
  Command.Surfaces:= [csMainMenu];
  Command.Needs:= cnNothing;
  RegisterCmd152(Command);
end;

procedure RegisterCommands;
begin
  RegisterRow('field-repository', 'Open Field Repository Editor...', True, InvokeOpenEditor);
  RegisterRow('field-repository-02-refresh', 'Refresh Schema from Database...', True, InvokeRefreshSchema);
  RegisterRow('field-repository-03-orm', 'Generate / Update ORM Source...', True, InvokeOrmSource);
  RegisterRow('field-repository-04-dataservice', 'Generate DataService Units...', True, InvokeDataService);
  RegisterRow('field-repository-05-memtable', 'FDMemTable from CSV...', True, InvokeMemTableFromCsv);
  RegisterRow('field-repository-06-paramarray', 'Param Array Assistant...', True, InvokeParamArray);
  RegisterRow('field-repository-07-read-dataset', 'Read Field Info from Dataset', True, InvokeReadDataset);
  RegisterRow('field-repository-08-read-form', 'Read Field Info from All Datasets on Form', True, InvokeReadForm);
  RegisterRow('field-repository-09-select-fields', 'Write Field Info into Dataset...', True, InvokeSelectFields);
  RegisterRow('field-repository-10-grid-copy', 'Copy Grid Columns to Grid...', True, InvokeGridCopy);  { literal = GRID_COPY_CMD_ID: the docs / registry harvest reads RegisterRow('<id>', '<caption>' by literal }
  { v160 FR-MENU: the three grid rows, visible (literals = the *_CMD_ID constants, same harvest rule as above) }
  RegisterRow('field-repository-11-read-grid', 'Read from Grid or Layout', True, InvokeReadGrid);
  RegisterRow('field-repository-12-read-all-grids', 'Read from All Grids on This Form', True, InvokeReadAllGrids);
  RegisterRow('field-repository-13-write-grid', 'Write to Grid or Layout...', True, InvokeWriteGrid);
  { v161 FR2-MENU: gen-calc and gen-events (same literal rule) }
  RegisterRow('field-repository-14-gen-calc', 'Generate Calculated-Field Handlers...', True, InvokeGenCalc);
  RegisterRow('field-repository-15-gen-events', 'Generate Grid Column Events...', True, InvokeGenEvents);
  { v162 FR3-MENU: the lookup report (same literal rule) }
  RegisterRow('field-repository-16-lookup-source', 'Lookup Sources of This Form...', True, InvokeLookupSource);
  RegisterRow('field-repository-17-setup-like', 'Set Up Dataset and Grid Like Another One...', True, InvokeSetupLike);  { 2.14; same literal rule }
  RegisterRow('field-repository-18-suggest-by-name', 'Suggest Captions and Widths by Column Name...', True, InvokeSuggestByName);  { 2.14; same literal rule }
  RegisterRow('field-repository-19-preview-change', 'Preview a Change of a Field...', True, InvokePreviewChange);  { 2.14; same literal rule }
  RegisterRow('field-repository-20-field-events', 'Write Field Events into Dataset...', True, InvokeFieldEvents);  { 2.16; same literal rule }
  RegisterRow('field-repository-21-undo-field-events', 'Undo Field Events of This Form', True, InvokeUndoFieldEvents);  { 2.16; same literal rule }
  RegisterRow('field-repository-22-suggest-by-domain', 'Suggest Formats and Alignment by Domain...', True, InvokeSuggestByDomain);  { 2.20; same literal rule }
end;

initialization
  RegisterCommands;

end.
