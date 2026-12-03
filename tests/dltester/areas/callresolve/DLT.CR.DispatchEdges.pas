unit DLT.CR.DispatchEdges;

/// <summary>dispatch_edges and classref_args (R1-R3): the EXACT override / implements edge set of
/// tests\fixtures\dispatch-forms, exactly one classref_args row (OpenChild(TfrmC)), the calls-stage
/// `dispatch:` log line, an identical set after `index --resolve-only`, and the positive control that
/// removing `override` from TPlanA removes its edge but keeps TPlanB's.</summary>
/// <remarks>Twin of tests\callresolve\run_dispatch_edges.ps1. The old runner has 14 Check lines executing
/// 15 times (the `index exits 0` check runs for the main fixture and for the mutated copy); this twin makes
/// 15 tests (15 checks -> 15 tests). The old runner's mutation replaced CRLF text and throws when the
/// checkout holds LF files; the twin normalises line ends before the replace (the mutation is the same).
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_dispatch_edges.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrDispatchEdgesTest = class
  strict private
    FWork: string;
    FMainDb: string;
    FMainExit: Integer;
    FMainLog: string;
    FWant: string;
    FNoOverrideExit: Integer;
    FNoOverrideSet: TArray<string>;
    FClassRef: TDLSqlResult;
    function EdgeSet(const pDb: string): TArray<string>;
    function Joined(const pSet: TArray<string>): string;
  public
    /// <summary>Indexes the main fixture and the no-override copy once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>main index exits 0.</summary>
    [Test] procedure MainIndexExitsZero;
    /// <summary>dispatch_edges is exactly the expected set.</summary>
    [Test] procedure DispatchEdgesExactSet;
    /// <summary>no edge names TPlanR (reintroduce).</summary>
    [Test] procedure NoEdgeNamesReintroduce;
    /// <summary>classref_args has exactly one row.</summary>
    [Test] procedure ClassRefArgsOneRow;
    /// <summary>CA site is OpenChild in btnOpenClick.</summary>
    [Test] procedure ClassRefSite;
    /// <summary>CA arg 0 -> param AClass.</summary>
    [Test] procedure ClassRefArgAndParam;
    /// <summary>CA class DF.FormC.TfrmC certain.</summary>
    [Test] procedure ClassRefClassCertain;
    /// <summary>calls-stage dispatch: line present once.</summary>
    [Test] procedure DispatchLogLineOnce;
    /// <summary>dispatch: line counts 2/1/1.</summary>
    [Test] procedure DispatchLogCounts;
    /// <summary>dispatch: line counts the variable argument as indirect.</summary>
    [Test] procedure DispatchLogIndirect;
    /// <summary>resolve-only exits 0.</summary>
    [Test] procedure ResolveOnlyExitsZero;
    /// <summary>resolve-only rebuilds the identical set (wipe + rewrite, no duplicates).</summary>
    [Test] procedure ResolveOnlyRebuildsIdenticalSet;
    /// <summary>nooverride index exits 0.</summary>
    [Test] procedure NoOverrideIndexExitsZero;
    /// <summary>PC: TPlanA edge is gone.</summary>
    [Test] procedure PcTPlanAEdgeGone;
    /// <summary>PC: TPlanB edge stays.</summary>
    [Test] procedure PcTPlanBEdgeStays;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  MAIN_SET: array[0..2] of string = (
    'implements DF.Base.IPlan.EditForm -> DF.Base.TPlanBase.EditForm certain',
    'override DF.Base.TPlanBase.EditForm -> DF.Plans.TPlanA.EditForm certain',
    'override DF.Base.TPlanBase.EditForm -> DF.Plans.TPlanB.EditForm certain');

function TDLCrDispatchEdgesTest.EdgeSet(const pDb: string): TArray<string>;
begin
  var R: TDLSqlResult:= TCR.Sql(pDb, FWork,
    'SELECT b.qualified_name AS b, i.qualified_name AS i, d.kind AS k, d.confidence AS c FROM dispatch_edges d ' +
    'JOIN symbols b ON b.id = d.base_symbol_id JOIN symbols i ON i.id = d.impl_symbol_id');
  var L: TList<string>:= TList<string>.Create;
  try
    for var I: Integer:= 0 to R.RowCount - 1 do
      L.Add(R.Cell(I, 'k') + ' ' + R.Cell(I, 'b') + ' -> ' + R.Cell(I, 'i') + ' ' + R.Cell(I, 'c'));
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function TDLCrDispatchEdgesTest.Joined(const pSet: TArray<string>): string;
begin
  Result:= string.Join('|', pSet);
end;

procedure TDLCrDispatchEdgesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('dispatchedges');
  var Fix: string:= TDLPaths.Repo('tests\fixtures\dispatch-forms');
  var MainDir: string:= TPath.Combine(FWork, 'main');
  TDirectory.CreateDirectory(MainDir);
  for var F: string in TDirectory.GetFiles(Fix) do
    TDLWorkDir.CopyInto(F, MainDir);
  FMainDb:= TPath.Combine(MainDir, 'main.sqlite');
  var Res: TDLRunResult:= TCR.Index(MainDir, FMainDb, FWork);
  FMainExit:= Res.ExitCode;
  FMainLog:= Res.Both;
  FWant:= string.Join('|', MAIN_SET);
  FClassRef:= TCR.Sql(FMainDb, FWork,
    'SELECT c.arg_index AS ai, p.qualified_name AS p, k.qualified_name AS k, c.confidence AS c, r.name_text AS n, e.qualified_name AS e ' +
    'FROM classref_args c JOIN symbols p ON p.id = c.param_symbol_id JOIN symbols k ON k.id = c.class_symbol_id ' +
    'JOIN refs r ON r.id = c.ref_id LEFT JOIN symbols e ON e.id = r.enclosing_symbol_id');
  var NoDir: string:= TPath.Combine(FWork, 'nooverride');
  TDirectory.CreateDirectory(NoDir);
  for var F: string in TDirectory.GetFiles(Fix) do
    TDLWorkDir.CopyInto(F, NoDir);
  var P: string:= TPath.Combine(NoDir, 'DF.Plans.pas');
  var T: string:= TFile.ReadAllText(P).Replace(#13#10, #10);
  var T2: string:= T.Replace('  TPlanA = class(TPlanBase)'#10'  public'#10'    procedure EditForm; override;',
    '  TPlanA = class(TPlanBase)'#10'  public'#10'    procedure EditForm;');
  if T2 = T then
    raise EInvalidOpException.Create('positive-control mutation did not apply');
  TDLWorkDir.WriteAsciiCrlf(P, T2);
  var NoDb: string:= TPath.Combine(NoDir, 'nooverride.sqlite');
  FNoOverrideExit:= TCR.Index(NoDir, NoDb, FWork).ExitCode;
  FNoOverrideSet:= EdgeSet(NoDb);
end;

procedure TDLCrDispatchEdgesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrDispatchEdgesTest.MainIndexExitsZero;
begin
  Assert.AreEqual(0, FMainExit, 'exit');
end;

procedure TDLCrDispatchEdgesTest.DispatchEdgesExactSet;
begin
  var Got: TArray<string>:= EdgeSet(FMainDb);
  Assert.IsTrue(Joined(Got) = FWant, 'got=[' + string.Join('; ', Got) + ']');
end;

procedure TDLCrDispatchEdgesTest.NoEdgeNamesReintroduce;
begin
  var Got: TArray<string>:= EdgeSet(FMainDb);
  Assert.IsTrue(Length(Got) > 0, 'positive control: edges were read');
  for var S: string in Got do
    Assert.IsFalse(S.Contains('TPlanR'), S);
end;

procedure TDLCrDispatchEdgesTest.ClassRefArgsOneRow;
begin
  Assert.AreEqual(1, FClassRef.RowCount, 'rows');
end;

procedure TDLCrDispatchEdgesTest.ClassRefSite;
begin
  Assert.AreEqual(1, FClassRef.RowCount, 'rows');
  Assert.IsTrue((FClassRef.Cell(0, 'n') = 'OpenChild') and (FClassRef.Cell(0, 'e') = 'DF.Main.TfrmMain.btnOpenClick'),
    'n=' + FClassRef.Cell(0, 'n') + ' e=' + FClassRef.Cell(0, 'e'));
end;

procedure TDLCrDispatchEdgesTest.ClassRefArgAndParam;
begin
  Assert.AreEqual(1, FClassRef.RowCount, 'rows');
  Assert.IsTrue((FClassRef.Cell(0, 'ai') = '0') and (FClassRef.Cell(0, 'p') = 'DF.Main.TfrmMain.OpenChild.AClass'),
    'ai=' + FClassRef.Cell(0, 'ai') + ' p=' + FClassRef.Cell(0, 'p'));
end;

procedure TDLCrDispatchEdgesTest.ClassRefClassCertain;
begin
  Assert.AreEqual(1, FClassRef.RowCount, 'rows');
  Assert.IsTrue((FClassRef.Cell(0, 'k') = 'DF.FormC.TfrmC') and (FClassRef.Cell(0, 'c') = 'certain'),
    'k=' + FClassRef.Cell(0, 'k') + ' c=' + FClassRef.Cell(0, 'c'));
end;

procedure TDLCrDispatchEdgesTest.DispatchLogLineOnce;
begin
  var N: Integer:= 0;
  for var L: string in FMainLog.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, 'dispatch: overrides=(\d+) implements=(\d+) classref-args=(\d+)') then
      Inc(N);
  Assert.AreEqual(1, N, 'lines');
end;

procedure TDLCrDispatchEdgesTest.DispatchLogCounts;
begin
  var Line: string:= '';
  for var L: string in FMainLog.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, 'dispatch: overrides=(\d+) implements=(\d+) classref-args=(\d+)') then
      Line:= L;
  var M: TMatch:= TRegEx.Match(Line, 'overrides=(\d+) implements=(\d+) classref-args=(\d+)');
  Assert.IsTrue(M.Success and (M.Groups[1].Value = '2') and (M.Groups[2].Value = '1') and (M.Groups[3].Value = '1'), Line.Trim);
end;

procedure TDLCrDispatchEdgesTest.DispatchLogIndirect;
begin
  var Line: string:= '';
  for var L: string in FMainLog.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, 'dispatch: overrides=(\d+) implements=(\d+) classref-args=(\d+)') then
      Line:= L;
  Assert.IsTrue(TRegEx.IsMatch(Line, 'indirect=1\b'), Line.Trim);
end;

procedure TDLCrDispatchEdgesTest.ResolveOnlyExitsZero;
begin
  var R: TDLRunResult:= TDLEngine.Run(['index', TPath.GetDirectoryName(FMainDb), '--db', FMainDb, '--resolve-only'], FWork);
  Assert.AreEqual(0, R.ExitCode, 'exit');
end;

procedure TDLCrDispatchEdgesTest.ResolveOnlyRebuildsIdenticalSet;
begin
  TDLEngine.Run(['index', TPath.GetDirectoryName(FMainDb), '--db', FMainDb, '--resolve-only'], FWork);
  var Got: TArray<string>:= EdgeSet(FMainDb);
  Assert.IsTrue(Joined(Got) = FWant, 'got=[' + string.Join('; ', Got) + ']');
end;

procedure TDLCrDispatchEdgesTest.NoOverrideIndexExitsZero;
begin
  Assert.AreEqual(0, FNoOverrideExit, 'exit');
end;

procedure TDLCrDispatchEdgesTest.PcTPlanAEdgeGone;
begin
  Assert.IsTrue(Length(FNoOverrideSet) > 0, 'positive control: the mutated copy still has edges');
  for var S: string in FNoOverrideSet do
    Assert.IsFalse(S.Contains('TPlanA'), 'got=[' + string.Join('; ', FNoOverrideSet) + ']');
end;

procedure TDLCrDispatchEdgesTest.PcTPlanBEdgeStays;
begin
  var N: Integer:= 0;
  for var S: string in FNoOverrideSet do
    if TRegEx.IsMatch(S, 'override .*TPlanB\.EditForm') then
      Inc(N);
  Assert.AreEqual(1, N, 'got=[' + string.Join('; ', FNoOverrideSet) + ']');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrDispatchEdgesTest);

end.
