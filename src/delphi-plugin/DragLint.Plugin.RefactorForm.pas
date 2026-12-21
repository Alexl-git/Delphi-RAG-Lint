unit DragLint.Plugin.RefactorForm;

{ Rename Symbol and Extract Method entry points of the IDE plugin. Since 2.1 (row F05) both run on the shared refactor
  dialog (DragLint.Plugin.RefactorDialog): a preview of every file the edit would change, then Apply.
  Call ShowRefactorDialog() / ShowExtractMethodDialog() from the main IDE
  thread only. }

interface

uses
  System.Classes
  , System.SysUtils
  , DragLint.Plugin.ApplyReload { TIsModified }
  , DragLint.Plugin.RefactorDialogModel { TRefactorDialogSpec }
  ;

type
  /// <summary>Receives one refactor CLI run's result on the MAIN thread.</summary>
  /// <param name="AExitCode">The child's exit code; ProcRun's PROCRUN_TIMED_OUT_EXIT_CODE
  /// when it was killed for making no progress; -1 when it could not start.</param>
  /// <param name="AOutput">stdout and stderr, interleaved (a CLI refusal included).</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.RefactorForm.pas), DragLint.Plugin.RefactorForm.RunRefactorCliAsync (DragLint.Plugin.RefactorForm.pas), DragLint.Plugin.RefactorForm.TCliDialogHandler.RunAsync (DragLint.Plugin.RefactorForm.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRefactorRunDone = reference to procedure(AExitCode: Integer; const AOutput: string);

const
  /// <summary>STALL budget of a refactor CLI run (ProcRun semantics): the child is
  /// killed only after this long with neither output nor CPU. A run that keeps
  /// working is never cut short -- its answer is always delivered.</summary>
  REFACTOR_STALL_MS = 60000;

  /// <summary>STALL budget of an APPLY run (Rename, Extract Method): the write goes through the compile gate, which
  /// builds the project before and after; a large project can sit idle for minutes on a link or a lock.</summary>
  REFACTOR_APPLY_STALL_MS = 300000;

/// <summary>Runs one drag-lint refactor command line on a worker thread and hands
/// the result to ADone on the main thread (IDE-HANG, 1.40; CliAsync since 1.42).</summary>
/// <param name="ACmdLine">Full command line, as CreateProcessW takes it.</param>
/// <param name="ADone">Called exactly once, on the main thread, however late.</param>
/// <param name="AStallMs">Stall budget; defaults to REFACTOR_STALL_MS.</param>
/// <remarks>
/// Never waits: returns before the child is spawned. The dialogs keep
/// pumping messages meanwhile and refuse to close until ADone has run.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.RefactorForm.TCliDialogHandler.RunAsync (DragLint.Plugin.RefactorForm.pas)</para>
/// <para>Calls: ADone, DragLint.Plugin.CliAsync.RunCliAsync, DragLint.Plugin.Telemetry.DLT</para>
/// <seealso cref="DragLint.Plugin.CliAsync.RunCliAsync"/>
/// <seealso cref="DragLint.Plugin.Telemetry.DLT"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RunRefactorCliAsync(const ACmdLine: string; const ADone: TRefactorRunDone; AStallMs: Integer = REFACTOR_STALL_MS);  // dl:ok unused-public-symbol@f8e3 -- public as the test seam: LspNonBlockingTests R1-R3 drive it (not in the plugin index)

/// <summary>Shows the drag-lint Rename Symbol preview dialog (modal).</summary>
/// <param name="ASuggestedQName">Initial symbol qname (the Symbol field). The
/// rename verb needs the QUALIFIED name; callers pass DLRenamePrefill's answer
/// for the symbol under the caret, or '' to let the user type it.</param>
/// <param name="AProjectDb">Project database ('' = the exe's default resolution).</param>
/// <param name="AExePath">Path to drag-lint.exe.</param>
/// <param name="ASuggestedNewName">Initial text of the New name field ('' = empty);
/// the caller passes the bare identifier under the caret so the user edits it.</param>
/// <param name="AFromFile">File the symbol was picked from ('' = unknown); passed to the rename verb as --in so a not-found answer ranks candidates from that file first.</param>
/// <param name="ALibraryDb">The platform library index ('' = none); passed as --library-db, without which Apply refuses every symbol that is not local to a routine.</param>
/// <param name="ANotice">Shown in the output box when the dialog opens ('' = nothing): why the Symbol field is not filled in.</param>
/// <param name="AIsModified">Whether an editor of a file holds unsaved changes (nil = never). Apply refuses while a
/// file the preview names is unsaved: the rename rewrites it on disk and the editor's next save would undo it.</param>
/// <remarks>
/// Main thread only. Preview / Apply run the CLI off the main thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeRename (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.RefactorForm.TRefactorHandler.Create</para>
/// <para>UI thread only -- touches Form</para>
/// <seealso cref="DragLint.Plugin.RefactorForm.TRefactorHandler.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowRefactorDialog(const ASuggestedQName: string; const AProjectDb: string; const AExePath: string; const ASuggestedNewName: string = ''; const AFromFile: string = '';
  const ALibraryDb: string = ''; const ANotice: string = ''; const AIsModified: TIsModified = nil);

/// <summary>Builds the rename command line the dialog runs.</summary>
/// <param name="AExePath">drag-lint.exe.</param>
/// <param name="AQName">Qualified symbol name.</param>
/// <param name="ANewName">New identifier.</param>
/// <param name="ADb">Project DB ('' = omit --db).</param>
/// <param name="AFromFile">Active file ('' = omit --in).</param>
/// <param name="ADryRun">Append --dry-run.</param>
/// <param name="ABackup">False appends --no-backup.</param>
/// <param name="ALibraryDb">Platform library index ('' = omit --library-db). Passed to the dry run and the apply
/// alike: the engine reads a library for a WRITE only when it is named.</param>
/// <returns>The full command line.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.RefactorForm.TRefactorHandler.RenameCmdLine (DragLint.Plugin.RefactorForm.pas)</para>
/// <para>Calls: Format</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DLRenameCmdLine(const AExePath, AQName, ANewName, ADb, AFromFile: string; ADryRun, ABackup: Boolean; const ALibraryDb: string = ''): string;  // dl:ok unused-public-symbol@c0c4 -- public as the test seam: LspNonBlockingTests T8/T9 drive it (not in the plugin index)

/// <summary>Counts the occurrences a rename dry run could NOT prove.</summary>
/// <param name="AOutput">The dry run's stdout and stderr, interleaved.</param>
/// <returns>The number of `drag-lint: note: ... refused [kind]: ...` lines. A note
/// without `refused [` (the stale-index note, a reach note) is not counted.</returns>
/// <remarks>
/// Pure. The dry run exits 0 with refusals; the apply refuses with exit 2
/// and writes nothing whenever one is printed (DRagLint.CLI FinishRename), so
/// DoPreview enables Apply only when this is 0. Test seam: tests\RenamePreviewTests.dpr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.RefactorForm.TRefactorHandler.DoPreview (DragLint.Plugin.RefactorForm.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DLRenamePreviewRefusals(const AOutput: string): Integer;  // dl:ok unused-public-symbol@6a7e -- public as the test seam: tests\RenamePreviewTests.dpr (outside the plugin project) drives it

/// <summary>The files a rename dry run says the apply will rewrite.</summary>
/// <param name="AOutput">The dry run's stdout and stderr, interleaved.</param>
/// <returns>The path of every `File: &lt;path&gt;` line, in order; empty when there is none.</returns>
/// <remarks>Pure. DoApply refuses while one of them has unsaved editor text (UnsavedTargetRefusal):
/// the rename rewrites the file on disk and the editor's next save would undo it.</remarks>
function DLRenameTargetFiles(const AOutput: string): TArray<string>;  // dl:ok unused-public-symbol@1cb3 -- REVIEWED 2026-12-18 v170b PLUGIN: public as the test seam: DLTester area v170bplugin (not in the plugin index) drives it

/// <summary>Reads what typeat says Rename may act on from its JSON answer.</summary>
/// <param name="AOutput">Captured text of `typeat ... --format json` (stderr may
/// be merged in, so text before the first `{` and after the last `}` is ignored).</param>
/// <param name="AToken">Receives the bare identifier under the caret ('' when absent).</param>
/// <param name="AReason">Receives why there is no certain target ('' when there is one, or when the engine gave no reason).</param>
/// <returns>The `rename_target` qualified name, or '' when the output is not JSON or
/// names no target. Never `resolved`: that may be the TYPE of a parameter, or a lookup by name.</returns>
/// <remarks>Pure; never raises.</remarks>
function DLParseRenameTarget(const AOutput: string; out AToken, AReason: string): string;  // dl:ok unused-public-symbol@6c8a -- public as the test seam: RenamePreviewTests / LspNonBlockingTests and their DLTester twins drive it

/// <summary>What the Rename dialog's Symbol field opens with.</summary>
/// <param name="AOutput">Captured text of `typeat ... --format json`; '' when there was no run.</param>
/// <param name="ABare">The identifier under the caret in the editor ('' = unknown).</param>
/// <param name="ANotice">Receives '' when the returned name is certain; else one text saying why not and what to type.</param>
/// <returns>The certain qualified name, else ABare: the rename verb finds nothing under a bare name and lists the
/// candidates, so it never renames a guess.</returns>
/// <remarks>Pure. A target whose token differs from ABare is refused: typeat reads the saved file, the editor holds another text.</remarks>
function DLRenamePrefill(const AOutput, ABare: string; out ANotice: string): string;

/// <summary>Shows the drag-lint Extract Method preview dialog for a fixed
/// source range [AFromLine..AToLine] in AFilePath. Prompts for the new
/// method name, runs "extract-method --dry-run" for a preview, and lets
/// the user Apply (re-runs with --apply, honoring the backup checkbox).
/// A refuse reason from the CLI (stderr, exit 2) surfaces in the preview
/// memo exactly like a successful dry-run render.</summary>
/// <param name="AFilePath">Absolute path of the file to modify; must be the
/// on-disk (saved) content the CLI will read -- caller must save first.</param>
/// <param name="AFromLine">1-based inclusive start line of the selection.</param>
/// <param name="AToLine">1-based inclusive end line of the selection.</param>
/// <param name="AExePath">Path to drag-lint.exe (caller resolves it).</param>
/// <returns>True iff Apply completed successfully (exit 0), signalling the
/// caller should reload the buffer from disk. False if the user cancelled
/// or Apply did not succeed.</returns>
/// <remarks>
/// Call from the main IDE thread only (creates/shows a TForm).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Keyboard.InvokeExtractMethod (DragLint.Plugin.Keyboard.pas)</para>
/// <para>Calls: DragLint.Plugin.RefactorForm.TExtractMethodHandler.Create, ExtractFileName, Format</para>
/// <para>Returns: Handler.Applied</para>
/// <para>UI thread only -- touches Form</para>
/// <seealso cref="DragLint.Plugin.RefactorForm.TExtractMethodHandler.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ShowExtractMethodDialog(const AFilePath: string; AFromLine, AToLine: Integer; const AExePath: string): Boolean;

/// <summary>The shared-dialog spec of Rename Symbol: the `rename` verb with its fields.</summary>
/// <param name="pExePath">drag-lint.exe.</param>
/// <param name="pQName">Initial Symbol qname ('' = type it).</param>
/// <param name="pNewName">Initial New name.</param>
/// <param name="pDb">Project index ('' = no --db).</param>
/// <param name="pFromFile">File the symbol was picked from ('' = no --in).</param>
/// <param name="pLibraryDb">Platform library index ('' = no --library-db); without it the engine refuses every symbol that is not local to a routine.</param>
/// <returns>Fields: Symbol qname and New name (both required), and a Write .bak backup check box (checked; unchecked adds --no-backup).</returns>
/// <remarks>Pure. The caption stays 'drag-lint Rename Symbol'. DLTester area v210f05.</remarks>
function BuildRenameSpec(const pExePath, pQName, pNewName, pDb, pFromFile, pLibraryDb: string): TRefactorDialogSpec;

/// <summary>The shared-dialog spec of Extract Method for one fixed source range.</summary>
/// <param name="pExePath">drag-lint.exe.</param>
/// <param name="pFilePath">The saved file the engine reads.</param>
/// <param name="pFromLine">1-based first line of the selection.</param>
/// <param name="pToLine">1-based last line of the selection.</param>
/// <returns>The `extract-method` verb with --in / --from-line / --to-line fixed; fields: Method name (required) and the backup check box. No --db.</returns>
/// <remarks>Pure. The caption stays 'drag-lint Extract Method'. DLTester area v210f05.</remarks>
function BuildExtractMethodSpec(const pExePath, pFilePath: string; pFromLine, pToLine: Integer): TRefactorDialogSpec;

implementation

uses
  System.JSON
  , DragLint.Plugin.Telemetry { DLT }
  , DragLint.Plugin.CliAsync { RunCliAsync }
  , DragLint.Plugin.RefactorDialog { the shared dialog }
  ;

procedure RunRefactorCliAsync(const ACmdLine: string; const ADone: TRefactorRunDone; AStallMs: Integer);
begin
  RunCliAsync(ACmdLine,
    procedure(AExitCode: Integer; const AOutput: string)
    begin
      if AExitCode = -1 then DLT('refactor', 'refactor run failed: ' + AOutput);
      ADone(AExitCode, AOutput);
    end, AStallMs);
end;

function DLRenameCmdLine(const AExePath, AQName, ANewName, ADb, AFromFile: string; ADryRun, ABackup: Boolean; const ALibraryDb: string): string;  // dl:ok too-many-parameters@b5d7 -- REVIEWED 2026-12-15 RENAME-FIX: one parameter per optional part of one command line; pure builder, the call reads as the line it makes
begin
  Result:= Format('"%s" rename --qname "%s" --to "%s"', [AExePath, AQName, ANewName]);
  if ADb <> '' then Result:= Result + Format(' --db "%s"', [ADb]);
  if AFromFile <> '' then Result:= Result + Format(' --in "%s"', [AFromFile]);
  if ALibraryDb <> '' then Result:= Result + Format(' --library-db "%s"', [ALibraryDb]);
  if ADryRun then Result:= Result + ' --dry-run';
  if not ABackup then Result:= Result + ' --no-backup';
end;

function DLRenamePreviewRefusals(const AOutput: string): Integer;
const
  NOTE_PREFIX = 'drag-lint: note: ';
  REFUSED_TAG = 'refused [';
begin
  Result:= 0;
  for var Line in AOutput.Split([#10]) do
    if Line.TrimLeft.StartsWith(NOTE_PREFIX) and Line.Contains(REFUSED_TAG) then Inc(Result);
end;

function DLRenameTargetFiles(const AOutput: string): TArray<string>;
const
  FILE_PREFIX = 'File: ';
begin
  Result:= nil;
  for var Line in AOutput.Split([#10]) do
    if Line.StartsWith(FILE_PREFIX) then Result:= Result + [Line.Substring(Length(FILE_PREFIX)).Trim];
end;


function DLParseRenameTarget(const AOutput: string; out AToken, AReason: string): string;
var
  Start : Integer;
  Finish: Integer;
  Obj   : TJSONValue;
begin
  Result:= '';
  AToken:= '';
  AReason:= '';
  Start := Pos('{', AOutput);
  Finish:= AOutput.LastIndexOf('}') + 1; { 1-based; 0 when absent. Stderr merged AFTER the object must not reach the parser (as BookmarksCore.JsonFrom) }
  if (Start = 0) or (Finish < Start) then Exit;
  Obj:= TJSONObject.ParseJSONValue(Copy(AOutput, Start, Finish - Start + 1)); { nil on malformed text -- does not raise }
  if Obj = nil then Exit;
  try
    if Obj is not TJSONObject then Exit;
    AToken:= TJSONObject(Obj).GetValue<string>('token', '');
    AReason:= TJSONObject(Obj).GetValue<string>('rename_refusal', '');
    Result:= TJSONObject(Obj).GetValue<string>('rename_target', '');
  finally
    Obj.Free;
  end;
end;

function DLRenamePrefill(const AOutput, ABare: string; out ANotice: string): string;
const
  NOTICE_FMT = 'The symbol under the caret is not certain: %s.' + sLineBreak +
    'Type its qualified name in "Symbol qname", for example UnitName.TClassName.MemberName.' + sLineBreak +
    'Preview with the bare name lists the candidates and changes nothing.';
var
  Token : string;
  Reason: string;
begin
  ANotice:= '';
  Result:= DLParseRenameTarget(AOutput, Token, Reason);
  if (Result <> '') and ((ABare = '') or SameText(ABare, Token)) then Exit;
  if Result <> '' then Reason:= Format('the saved file has "%s" at this position; save the file and retry', [Token])
  else if Reason = '' then Reason:= 'the index gave no answer for this position';
  ANotice:= Format(NOTICE_FMT, [Reason]);
  Result:= if ABare <> '' then ABare else Token;
end;

function BuildRenameSpec(const pExePath, pQName, pNewName, pDb, pFromFile, pLibraryDb: string): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint Rename Symbol';
  Result.What:= 'Rename';
  Result.ExePath:= pExePath;
  Result.Verb:= 'rename';
  Result.FixedArgs:= nil;
  if pDb <> '' then Result.FixedArgs:= Result.FixedArgs + ['--db', pDb];
  if pFromFile <> '' then Result.FixedArgs:= Result.FixedArgs + ['--in', pFromFile];
  if pLibraryDb <> '' then Result.FixedArgs:= Result.FixedArgs + ['--library-db', pLibraryDb];
  Result.Fields:= [
    TRefactorField.Edit('Symbol qname', '--qname', pQName, True),
    TRefactorField.Edit('New name', '--to', pNewName, True),
    TRefactorField.Check('Write .bak backup before applying', '--no-backup', True, True)];
end;

function BuildExtractMethodSpec(const pExePath, pFilePath: string; pFromLine, pToLine: Integer): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint Extract Method';
  Result.What:= 'Extract Method';
  Result.ExePath:= pExePath;
  Result.Verb:= 'extract-method';
  Result.FixedArgs:= ['--in', pFilePath, '--from-line', IntToStr(pFromLine), '--to-line', IntToStr(pToLine)];
  Result.Notice:= Format('Selection: %s, lines %d-%d. Enter the method name, then Preview.', [ExtractFileName(pFilePath), pFromLine, pToLine]);
  Result.Fields:= [
    TRefactorField.Edit('Method name', '--name', '', True),
    TRefactorField.Check('Write .bak backup before applying', '--no-backup', True, True)];
end;

procedure ShowRefactorDialog(const ASuggestedQName: string; const AProjectDb: string; const AExePath: string; const ASuggestedNewName: string; const AFromFile: string;
  const ALibraryDb: string; const ANotice: string; const AIsModified: TIsModified);
begin
  var Spec: TRefactorDialogSpec:= BuildRenameSpec(AExePath, ASuggestedQName, ASuggestedNewName, AProjectDb, AFromFile, ALibraryDb);
  if ANotice <> '' then Spec.Notice:= ANotice;
  ShowSharedRefactorDialog(Spec, DefaultRefactorRunner(), AIsModified, nil, nil);
end;

function ShowExtractMethodDialog(const AFilePath: string; AFromLine, AToLine: Integer; const AExePath: string): Boolean;
begin
  var Applied: Boolean:= False;
  ShowSharedRefactorDialog(BuildExtractMethodSpec(AExePath, AFilePath, AFromLine, AToLine), DefaultRefactorRunner(), nil, nil,
    function(pExitCode: Integer; const pOutput: string; const pFiles: TArray<string>): string
    begin
      if pExitCode = 0 then Applied:= True;
      Result:= '';
    end);
  Result:= Applied;
end;

end.