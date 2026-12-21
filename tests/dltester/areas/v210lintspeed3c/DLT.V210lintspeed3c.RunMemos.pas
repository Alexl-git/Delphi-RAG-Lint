unit DLT.V210lintspeed3c.RunMemos;

/// <summary>2.1 lane N27 (LINTSPEED3C): the two memos that took time out of lint-all's ref-type rules and
/// doc-drift phases. (1) A ref-type scan reads each file's refs from the store ONCE, however often a thread
/// reach switches to a callee's file and back; the findings stay the ones the uncached scan gave. (2) Inside a
/// doc-drift run memo (TDocDrift.BeginRunMemo) NewUseDirections answers ONE classifier per store, so its source
/// lines, name lookups and verdicts are kept across declarations; outside a run every call is a new one.</summary>
/// <remarks>Fixture tests\fixtures\v210\lintspeed3c: lib (TThread / TLabel stand-ins) indexed as the library,
/// proj (uLs3Worker calls five routines of uLs3Helpers) as the project. The finding lines are the markers
/// UI-1, QUIT-1 and QUIT-2 of uLs3Worker.pas, which the base engine reported before the cache (positive
/// control: the rules fire). (3) Inside the same run memo TSharedUnit.IsShared reads each unit's dl:shared marker
/// once instead of once per declaration. Category v210lintspeed3c.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Ref-map cache and the run-shared use-direction classifier.</summary>
  [TestFixture]
  [Category('v210lintspeed3c')]
  TDLV210Lintspeed3cRunMemoTest = class
  strict private
    FDir: string;
    FDb : string;
    FLib: string;
  public
    /// <summary>Indexes the fixture library and project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The thread rules report exactly the marker lines, and the scan read each of the two files'
    /// refs once (the uncached scan read the worker's refs again after every callee).</summary>
    [Test] procedure RefMapsReadOncePerFile;
    /// <summary>Inside a run memo two NewUseDirections over one store are the same object and another store
    /// gets its own; after EndRunMemo, and with no run open, every call is a new object.</summary>
    [Test] procedure UseDirectionsSharedInsideARunOnly;
    /// <summary>Inside a run memo TSharedUnit.IsShared reads a unit once: a marker written after the first ask
    /// is not seen until EndRunMemo; with no run open the same write is seen at once (positive control).</summary>
    [Test] procedure SharedMarkerReadOncePerRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DRagLint.Lint.RefTypeRules,
  DRagLint.Query.Callers,
  DRagLint.Doc.Drift,
  DRagLint.Lint.SharedUnit,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v210\lintspeed3c';
  WORKER = 'uLs3Worker.pas';
  RULES: array[0..1] of string = ('ui-access-in-thread-typed', 'quit-from-thread');
  MARKER_UI = '// UI-';
  MARKER_QUIT = '// QUIT-';
  PROJECT_FILES = 2;

/// <summary>The 1-based lines of AFile that carry AMarker, as 'n,n,...'.</summary>
/// <param name="pFile">The source file.</param>
/// <param name="pMarker">The marker text.</param>
/// <returns>The lines joined by ','.</returns>
function MarkerLines(const pFile, pMarker: string): string;
begin
  Result:= '';
  var LLines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].Contains(pMarker) then
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(I + 1);
end;

/// <summary>The start lines of the findings of one rule in pFile, in report order, as 'n,n,...'.</summary>
/// <param name="pFindings">The findings.</param>
/// <param name="pRule">The rule id.</param>
/// <param name="pFile">The file name the findings must be in.</param>
/// <returns>The lines joined by ','.</returns>
function FindingLines(const pFindings: TArray<TLintFinding>; const pRule, pFile: string): string;
begin
  Result:= '';
  var LList: TStringList:= TStringList.Create;
  try
    for var LF: TLintFinding in pFindings do
      if SameText(LF.RuleId, pRule) and SameText(ExtractFileName(LF.FilePath), pFile) then
        LList.Add(Format('%.6d', [LF.StartLine]));
    LList.Sort;
    for var S: string in LList do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(StrToInt(S));
  finally
    LList.Free;
  end;
end;

procedure TDLV210Lintspeed3cRunMemoTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v210lintspeed3c-memos');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FLib:= TPath.Combine(FDir, 'lib.sqlite');
  FDb := TPath.Combine(FDir, 'proj.sqlite');
  var LRun: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\lib'), '--db', FLib], FDir);
  Assert.IsTrue(TFile.Exists(FLib), 'library index built no DB: ' + LRun.Both);
  LRun:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\proj'), '--db', FDb, '--library-db', FLib], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'project index built no DB: ' + LRun.Both);
end;

procedure TDLV210Lintspeed3cRunMemoTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV210Lintspeed3cRunMemoTest.RefMapsReadOncePerFile;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var LLib  : ISymbolStore:= TSQLiteSymbolStore.Create(FLib, True);
  var LSrc  : string:= TPath.Combine(FDir, 'fx\proj\' + WORKER);
  ResetRefTypeRefLoads;
  var LFindings: TArray<TLintFinding>:= CollectRefTypeRules(LStore, LLib, [RULES[0], RULES[1]], 0);
  var LLoads: Integer:= RefTypeRefLoads;
  var LWantUi  : string:= MarkerLines(LSrc, MARKER_UI);
  var LWantQuit: string:= MarkerLines(LSrc, MARKER_QUIT);
  Assert.IsTrue((LWantUi <> '') and (LWantQuit <> ''), 'fixture carries no markers');
  Assert.AreEqual(LWantUi, FindingLines(LFindings, RULES[0], WORKER), 'ui-access-in-thread-typed lines');
  Assert.AreEqual(LWantQuit, FindingLines(LFindings, RULES[1], WORKER), 'quit-from-thread lines');
  Assert.AreEqual(PROJECT_FILES, LLoads, 'store reads of a file''s refs: one per project file');
end;

procedure TDLV210Lintspeed3cRunMemoTest.UseDirectionsSharedInsideARunOnly;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var LOther: ISymbolStore:= TSQLiteSymbolStore.Create(FLib, True);
  var LOut1: IUseDirections:= NewUseDirections(LStore);
  var LOut2: IUseDirections:= NewUseDirections(LStore);
  Assert.IsTrue(LOut1 <> LOut2, 'control: no run open, two calls give two classifiers');
  var LIn1, LIn2, LInOther: IUseDirections;
  TDocDrift.BeginRunMemo;
  try
    LIn1    := NewUseDirections(LStore);
    LIn2    := NewUseDirections(LStore);
    LInOther:= NewUseDirections(LOther);
  finally
    TDocDrift.EndRunMemo;
  end;
  Assert.IsTrue(LIn1 = LIn2, 'inside a run one store gets one classifier');
  Assert.IsTrue(LIn1 <> LInOther, 'inside a run another store gets its own classifier');
  var LAfter: IUseDirections:= NewUseDirections(LStore);
  Assert.IsTrue(LAfter <> LIn1, 'after EndRunMemo a call gives a new classifier');
end;

procedure TDLV210Lintspeed3cRunMemoTest.SharedMarkerReadOncePerRun;
var
  LMarked: string;
begin
  var LUnit : string:= TPath.Combine(FDir, 'uLs3Marker.pas');
  var LPlain: string:= 'unit uLs3Marker;' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak +
    'implementation' + sLineBreak + sLineBreak + 'end.' + sLineBreak;
  Assert.IsTrue(TSharedUnit.AddProjectToText(LPlain, 'Ls3Peer', LMarked), 'the marker could not be added');
  TFile.WriteAllText(LUnit, LPlain);
  Assert.IsFalse(TSharedUnit.IsShared(LUnit), 'control: the plain unit is not shared');
  TFile.WriteAllText(LUnit, LMarked);
  Assert.IsTrue(TSharedUnit.IsShared(LUnit), 'control: no run open, the marker is seen at once');
  TFile.WriteAllText(LUnit, LPlain);
  TDocDrift.BeginRunMemo;
  try
    Assert.IsFalse(TSharedUnit.IsShared(LUnit), 'inside a run: first ask reads the plain unit');
    TFile.WriteAllText(LUnit, LMarked);
    Assert.IsFalse(TSharedUnit.IsShared(LUnit), 'inside a run: the unit is not read again');
  finally
    TDocDrift.EndRunMemo;
  end;
  Assert.IsTrue(TSharedUnit.IsShared(LUnit), 'after EndRunMemo the unit is read again');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210Lintspeed3cRunMemoTest);

end.
