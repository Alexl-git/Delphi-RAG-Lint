unit DLT.V1691cycapply.Engine;

/// <summary>1.69.1 CYCAPPLY, engine: `cycles --fix --apply` is verified while the platform library is pending, and the dry run's
/// edits[] names every existing file the apply writes, for recipe R3 (hub-surface) and for the planner's recipes.</summary>
/// <remarks>Fixture: two copies of the Shop demo (tests\cyclefix\shop) with a manifest that asks for a library which does not
/// exist, so every read of the index prints the pending note (live IDE case, 2026-12-16). Spawned engine (the apply starts child
/// engines); one dcc slot per run. SKIP without rsvars. Category v1691cycapply.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>One copy of Shop: its dry run and its apply.</summary>
  TShopRun = record
    /// <summary>The project folder.</summary>
    Dir: string;
    /// <summary>The dry run's document (owned by the fixture) and text.</summary>
    Dry: TJSONObject;
    DryText: string;
    /// <summary>The apply's document (owned by the fixture), text and exit code.</summary>
    Applied: TJSONObject;
    AppliedText: string;
    ExitCode: Integer;
  end;

  /// <summary>The two engine defects, RED on the base engine and GREEN on the fix.</summary>
  [TestFixture]
  [Category('v1691cycapply')]
  TDLV1691CycApplyEngineTest = class
  strict private
    FSkip: string;
    FWork: string;
    FR3: TShopRun;
    FPlanner: TShopRun;
    FOldManifest: string;
    FTextOut: string;
    function Shop(const pName: string; const pExtra: TArray<string>): TShopRun;
    class procedure Prepare(const pDir: string);
    class function Cycles(const pDir: string; const pArgs: TArray<string>; out pExit: Integer): string;
    class procedure CheckListed(const pRun: TShopRun; pMinFiles: Integer);
  public
    /// <summary>Copies, indexes, dry-runs and applies both projects once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores DRAGLINT_MANIFEST and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: the library of the fixture really is pending.</summary>
    [Test] procedure TheLibraryIsPending;
    /// <summary>The correct fix is verified and ends with exit 0.</summary>
    [Test] procedure ApplyIsVerifiedWhileTheLibraryIsPending;
    /// <summary>The note is still reported: JSON `actual`, and the text output after "Verified".</summary>
    [Test] procedure TheNoteIsStillReported;
    /// <summary>R3: edits[] of the dry run = the existing files the apply wrote.</summary>
    [Test] procedure DryRunListsEveryFileOfR3;
    /// <summary>The planner's recipe: the same.</summary>
    [Test] procedure DryRunListsEveryFileOfThePlanner;
    /// <summary>The IDE's confirm question and its unsaved-buffer list, built from the R3 dry run, name the four files.</summary>
    [Test] procedure TheIdeQuestionCountsTheFiles;
    /// <summary>SameCyclesOutput drops the pending note only; another note or another group still differs.</summary>
    [Test] procedure OnlyThePendingNoteIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  Winapi.Windows,
  DRagLint.CLI.CycleFix,
  DRagLint.CLI.LibraryMarker,
  DragLint.Plugin.DiagList,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T4e.Dcc;

const
  ENV_MANIFEST = 'DRAGLINT_MANIFEST';
  PENDING = 'library-bound edges pending';
  DB_NAME = 'Shop.sqlite';
  SHOP_FILES = 4; { AppMain, Orders, Reports, Stock }
  NONE_FOUND = 'No circular unit dependencies found.';

function DocOf(const pText: string): TJSONObject;
begin
  var A: Integer:= pText.IndexOf('{"schema"');
  var B: Integer:= pText.LastIndexOf('}');
  Result:= nil;
  if (A < 0) or (B < A) then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(A, B - A + 1));
  if V is TJSONObject then Result:= TJSONObject(V) else V.Free;
end;

function Cycle0(const pDoc: TJSONObject): TJSONObject;
begin
  Assert.IsNotNull(pDoc, 'no cycle-fix/1 document');
  Result:= pDoc.FindValue('cycles[0]') as TJSONObject;
  Assert.IsNotNull(Result, pDoc.ToJSON);
end;

{ The lower-case file names of an array of strings, or of its objects' `file`; sorted, distinct, joined. }
function Names(const pArr: TJSONValue; const pExcept: string = ''): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupIgnore;
    if pArr is TJSONArray then
      for var V in TJSONArray(pArr) do
      begin
        var Path: string:= V.Value;
        if V is TJSONObject then Path:= TJSONObject(V).GetValue<string>('file', '');
        var N: string:= LowerCase(ExtractFileName(Path));
        if not SameText(N, pExcept) then L.Add(N);
      end;
    Result:= string.Join(' ', L.ToStringArray);
  finally
    L.Free;
  end;
end;

class function TDLV1691CycApplyEngineTest.Cycles(const pDir: string; const pArgs: TArray<string>; out pExit: Integer): string;
begin
  var Args: TArray<string>:= ['cycles', '--db', TPath.Combine(pDir, DB_NAME)];
  Args:= Args + pArgs;
  var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Args, pDir);
  pExit := R.ExitCode;
  Result:= R.Both;
end;

class procedure TDLV1691CycApplyEngineTest.Prepare(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var F in TDirectory.GetFiles(TDLPaths.Repo('tests\cyclefix\shop')) do TDLWorkDir.CopyInto(F, pDir);
  var Dproj: string:= TPath.Combine(pDir, 'Shop.dproj');
  var Manifest: string:= TPath.Combine(pDir, 'drag-lint.json');
  TDLWorkDir.WriteAsciiCrlf(Manifest, Format('{ "indexes": { "outDir": "%s", "sections": [' +
    '{ "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win64"] },' +
    '{ "name": "Shop", "db": "%s", "include": ["%s"], "libraryResolve": true } ] } }',
    [pDir.Replace('\', '/'), DB_NAME, Dproj.Replace('\', '/')]));
  SetEnvironmentVariable(ENV_MANIFEST, PChar(Manifest));
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Dproj, '--db', TPath.Combine(pDir, DB_NAME)], pDir);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

function FixArgs(const pDir: string; const pExtra: TArray<string>): TArray<string>;
begin
  Result:= ['--fix', '--project', TPath.Combine(pDir, 'Shop.dproj'), '--unit', 'appmain', '--platform', 'win64', '--build-timeout', '600'];
  Result:= Result + pExtra;
end;

function TDLV1691CycApplyEngineTest.Shop(const pName: string; const pExtra: TArray<string>): TShopRun;
var
  DryExit: Integer;
begin
  Result:= Default(TShopRun);
  Result.Dir:= TPath.Combine(FWork, pName);
  Prepare(Result.Dir);
  Result.DryText:= Cycles(Result.Dir, FixArgs(Result.Dir, pExtra + ['--format', 'json']), DryExit);
  Result.Dry:= DocOf(Result.DryText);
  Assert.AreEqual(0, DryExit, Result.DryText);
  Result.AppliedText:= Cycles(Result.Dir, FixArgs(Result.Dir, pExtra + ['--format', 'json', '--apply']), Result.ExitCode);
  Result.Applied:= DocOf(Result.AppliedText);
end;

procedure TDLV1691CycApplyEngineTest.SetupFixture;
var
  Code: Integer;
begin
  FOldManifest:= GetEnvironmentVariable(ENV_MANIFEST);
  FSkip:= if TT4eDcc.Available then '' else 'SKIP: no rsvars';
  if FSkip <> '' then Exit;
  FWork:= TDLWorkDir.New('v1691-cycapply');
  FR3:= Shop('r3', nil);
  FPlanner:= Shop('planner', ['--no-hub-surface']);
  var TextDir: string:= TPath.Combine(FWork, 'text');
  Prepare(TextDir);
  FTextOut:= Cycles(TextDir, FixArgs(TextDir, ['--apply']), Code);
end;

procedure TDLV1691CycApplyEngineTest.TearDownFixture;
begin
  SetEnvironmentVariable(ENV_MANIFEST, if FOldManifest = '' then nil else PChar(FOldManifest));
  FR3.Dry.Free;
  FR3.Applied.Free;
  FPlanner.Dry.Free;
  FPlanner.Applied.Free;
  if FWork <> '' then TDLWorkDir.Drop(FWork);
end;

procedure TDLV1691CycApplyEngineTest.TheLibraryIsPending;
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  Assert.IsTrue(FR3.DryText.Contains(PENDING), FR3.DryText);
end;

procedure TDLV1691CycApplyEngineTest.ApplyIsVerifiedWhileTheLibraryIsPending;
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  var C: TJSONObject:= Cycle0(FR3.Applied);
  Assert.AreEqual('done', C.FindValue('reindex.status').Value, FR3.AppliedText);
  Assert.AreEqual('', C.GetValue<string>('verify_reason', '?'));
  Assert.IsTrue(C.GetValue<Boolean>('verified', False), FR3.AppliedText);
  Assert.AreEqual(0, FR3.ExitCode, FR3.AppliedText);
  Assert.AreEqual(0, FPlanner.ExitCode, FPlanner.AppliedText);
end;

procedure TDLV1691CycApplyEngineTest.TheNoteIsStillReported;
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  Assert.IsTrue(Cycle0(FR3.Applied).GetValue<string>('actual', '').Contains(PENDING), FR3.AppliedText);
  var At: Integer:= FTextOut.IndexOf('Verified: the re-indexed');
  Assert.IsTrue(At >= 0, FTextOut);
  Assert.IsTrue(FTextOut.IndexOf(PENDING, At) > At, FTextOut);
end;

class procedure TDLV1691CycApplyEngineTest.CheckListed(const pRun: TShopRun; pMinFiles: Integer);
begin
  var Listed: string:= Names(Cycle0(pRun.Dry).FindValue('edits'));
  var C: TJSONObject:= Cycle0(pRun.Applied);
  var NewFile: string:= Names(C.FindValue('new_files'));
  Assert.AreEqual(Names(C.FindValue('written'), NewFile), Listed, pRun.DryText);
  Assert.IsTrue(Length(Listed.Split([' '])) >= pMinFiles, Listed);
end;

procedure TDLV1691CycApplyEngineTest.DryRunListsEveryFileOfR3;
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  Assert.AreEqual('hub-surface', Cycle0(FR3.Dry).GetValue<string>('recipe', ''));
  CheckListed(FR3, SHOP_FILES);
end;

procedure TDLV1691CycApplyEngineTest.DryRunListsEveryFileOfThePlanner;
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  Assert.AreNotEqual('hub-surface', Cycle0(FPlanner.Dry).GetValue<string>('recipe', ''));
  CheckListed(FPlanner, 1);
end;

procedure TDLV1691CycApplyEngineTest.TheIdeQuestionCountsTheFiles;
begin
  if FSkip <> '' then Assert.Pass(FSkip);
  Assert.IsTrue(CycleFixCanApply(FR3.DryText), FR3.DryText);
  var Question: string:= CycleFixConfirmText(FR3.DryText);
  Assert.IsTrue(Question.Contains('Files edited: ' + IntToStr(SHOP_FILES)), Question);
  var Targets: TArray<string>:= CycleFixTargetFiles(FR3.DryText);
  Assert.AreEqual(SHOP_FILES + 1, Integer(Length(Targets)), string.Join(' ', Targets));
  for var N in ['AppMain.pas', 'Orders.pas', 'Reports.pas', 'Stock.pas', 'AppMain.Hub.pas'] do
  begin
    var Found: Boolean:= False;
    for var T in Targets do Found:= Found or SameText(T, TPath.Combine(FR3.Dir, N));
    Assert.IsTrue(Found, N + ' in ' + string.Join(' ', Targets));
  end;
end;

procedure TDLV1691CycApplyEngineTest.OnlyThePendingNoteIsIgnored;
var
  M: TLibraryMarker;
begin
  M:= Default(TLibraryMarker);
  M.Reason:= 'missing: no library index file';
  var Note: string:= LibraryPendingNote(M, 'x.sqlite', 'drag-lint index');
  Assert.IsTrue(IsLibraryPendingNote(Note), Note);
  Assert.IsTrue(SameCyclesOutput(NONE_FOUND, Note + #10 + NONE_FOUND), 'the pending note');
  Assert.IsFalse(SameCyclesOutput(NONE_FOUND, 'NOTE: x.sqlite is INCOMPLETE -- an index run was stopped'#10 + NONE_FOUND), 'an incomplete index');
  Assert.IsFalse(SameCyclesOutput(NONE_FOUND, Note + #10'Found 1 circular unit group(s):'#10'  [2 units]  a <-> b'), 'a group that is left');
  Assert.IsFalse(SameCyclesOutput(NONE_FOUND, Note), 'the note alone');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV1691CycApplyEngineTest);

end.