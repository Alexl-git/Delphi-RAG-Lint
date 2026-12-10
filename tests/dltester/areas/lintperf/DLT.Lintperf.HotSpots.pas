unit DLT.Lintperf.HotSpots;

/// <summary>lint-all's measured hot spots stay fixed (1.68 LINTPERF + LINTPERF2): every sibling-ref
/// and store read that used to run once per suspect / per visit runs once per run, and the cache that
/// replaced the per-name sibling scan returns exactly the rows the per-name scan returned.</summary>
/// <remarks>Twin of tests\autotest\run_v168_LINTPERF.ps1 (deleted with this port; its fixture-suite check (4) is the
/// tls-verification-disabled lint fixtures, which the battery's lint runner already runs) plus the LINTPERF2
/// read-never-assigned and member-could-be-private checks. Each shape check has a POSITIVE CONTROL: the same counter over a copy of the
/// source with one offending call put back must see it -- a check that cannot fail is not a guard.
/// Category lintperf.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_v168_LINTPERF.ps1 twin plus the TSiblingRefsByName equivalence.</summary>
  [TestFixture]
  [Category('lintperf')]
  TDLLintperfHotSpotsTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexCode: Integer;
    class function Src(const pRel: string): string; static;
    class function Count(const pText, pPattern: string): Integer; static;
  public
    /// <summary>Indexes the generated sibling fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>taint: the walker reads the store directly only inside its seven cache helpers.</summary>
    [Test] procedure TaintDirectReadsOnlyInCacheHelpers;
    /// <summary>taint control: a direct GetTransitiveAncestors put back is counted.</summary>
    [Test] procedure TaintControlSeesDirectRead;
    /// <summary>taint: Resolve is memoised (FResolvedAt).</summary>
    [Test] procedure TaintResolveMemoised;
    /// <summary>unused-global: no FindRefsNamingInFiles call of its own (TSiblingRefIndex reads through TSiblingRefsByName), asked from the Judge callback.</summary>
    [Test] procedure UnusedGlobalOneSiblingScan;
    /// <summary>unused-global control: a per-suspect scan put back is counted.</summary>
    [Test] procedure UnusedGlobalControlSeesPerSuspectScan;
    /// <summary>read-never-assigned: no FindRefsNamingInFiles call; the sibling check asks TSiblingRefsByName.</summary>
    [Test] procedure ReadNeverAssignedNoPerSuspectScan;
    /// <summary>read-never-assigned control: the 1.67 per-suspect scan put back is counted.</summary>
    [Test] procedure ReadNeverAssignedControlSeesPerSuspectScan;
    /// <summary>member-could-be-private (V152.ATLB): no FindRefsNamingInFiles call; the sibling check asks TSiblingRefsByName.</summary>
    [Test] procedure MemberPrivateNoPerSuspectScan;
    /// <summary>member-could-be-private control: the 1.67 per-suspect scan put back is counted.</summary>
    [Test] procedure MemberPrivateControlSeesPerSuspectScan;
    /// <summary>tls-verification-disabled: no per-routine TRegEx class-function call on HEADER_RE / CERT_WORDS_RE, and the certificate-word pre-filter is in place.</summary>
    [Test] procedure TlsRegexHoisted;
    /// <summary>tls control: a per-routine TRegEx.Match put back is counted.</summary>
    [Test] procedure TlsControlSeesPerRoutineRegex;
    /// <summary>parameter-type-too-wide: one IsFileCurrent call site, inside the per-planner memo.</summary>
    [Test] procedure ParamTooWideOneStampRead;
    /// <summary>parameter-type-too-wide control: a per-parameter IsFileCurrent put back is counted.</summary>
    [Test] procedure ParamTooWideControlSeesPerParamRead;
    /// <summary>The generated sibling fixture indexes with exit 0.</summary>
    [Test] procedure FixtureIndexes;
    /// <summary>TSiblingRefsByName.RefsNaming returns, per name and in order, the rows of a one-name
    /// FindRefsNamingInFiles call -- name_text and receiver matches alike, across several name chunks.</summary>
    [Test] procedure SiblingRefsByNameMatchesPerNameScan;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Lint.SharedScope,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  TAINT_UNIT = 'src\lint\DRagLint.Lint.TaintRules.pas';
  UG_UNIT    = 'src\lint\DRagLint.Lint.UnusedGlobal.pas';
  RNA_UNIT   = 'src\lint\DRagLint.Lint.ReadNeverAssigned.pas';
  ATLB_UNIT  = 'src\lint\v152\DRagLint.V152.ATLB.pas';
  TLS_UNIT   = 'src\lint\v151\DRagLint.V151.APP.Support.pas';
  NP_UNIT    = 'src\refactor\DRagLint.Refactor.NarrowParam.pas';
  TAINT_READS_RE = 'FStores\[\w+\]\.(?:FindChildSymbolByName|GetTransitiveAncestors|FindDescendantNames|' +
    'FindSymbolsByExactName|FindResolvedCallers|GetFieldWriters|GetGlobalWriters)\(';
  REF_SCAN_RE = '\.FindRefsNamingInFiles\(';
  TLS_RE = 'TRegEx\.(?:Match|IsMatch)\((?:Header|H\.Groups\[1\]\.Value), (?:HEADER_RE|CERT_WORDS_RE)';
  STAMP_RE = '\bIsFileCurrent\(FStore,';
  TAINT_CACHE_HELPERS = 7;
  { more names than one SIBLING_REF_NAME_CHUNK (20000), so the equivalence crosses a chunk boundary }
  PAD_NAMES = 20050;
  FIXTURE_UNIT =
    'unit LpSib;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TFoo = class'#13#10 +
    '    Bar: Integer;'#13#10 +
    '    Items: TArray<Integer>;'#13#10 +
    '  end;'#13#10 +
    'var'#13#10 +
    '  Foo: TFoo;'#13#10 +
    '  Baz: Integer;'#13#10 +
    'procedure P;'#13#10 +
    'implementation'#13#10 +
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  Foo.Bar:= 1;'#13#10 +
    '  Baz:= Foo.Bar + Baz;'#13#10 +
    '  Foo.Items[0]:= Baz;'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;

class function TDLLintperfHotSpotsTest.Src(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel), TEncoding.ANSI);
end;

class function TDLLintperfHotSpotsTest.Count(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

procedure TDLLintperfHotSpotsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('lintperf');
  var Fix: string:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(Fix);
  TFile.WriteAllText(TPath.Combine(Fix, 'LpSib.pas'), FIXTURE_UNIT, TEncoding.ANSI);
  FDb:= TPath.Combine(FWork, 'lpsib.sqlite');
  FIndexCode:= TDLEngine.Run(['index', Fix, '--db', FDb], FWork).ExitCode;
end;

procedure TDLLintperfHotSpotsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLLintperfHotSpotsTest.TaintDirectReadsOnlyInCacheHelpers;
begin
  Assert.AreEqual(TAINT_CACHE_HELPERS, Count(Src(TAINT_UNIT), TAINT_READS_RE), 'direct store reads in the taint walker');
end;

procedure TDLLintperfHotSpotsTest.TaintControlSeesDirectRead;
begin
  var Bad: string:= TRegEx.Create('for Anc in AncestorsOf\(AStore, P\.Id\) do').Replace(Src(TAINT_UNIT),
    'for Anc in FStores[AStore].GetTransitiveAncestors(P.Id) do', 1);
  Assert.AreEqual(TAINT_CACHE_HELPERS + 1, Count(Bad, TAINT_READS_RE), 'control: the put-back read is counted');
end;

procedure TDLLintperfHotSpotsTest.TaintResolveMemoised;
begin
  var S: string:= Src(TAINT_UNIT);
  Assert.IsTrue(S.Contains('function TTaintWalker.Resolve(') and S.Contains('FResolvedAt.TryGetValue'), 'Resolve memo');
end;

procedure TDLLintperfHotSpotsTest.UnusedGlobalOneSiblingScan;
begin
  var S: string:= Src(UG_UNIT);
  Assert.AreEqual(0, Count(S, REF_SCAN_RE), 'FindRefsNamingInFiles call sites (the sibling pass is TSiblingRefsByName)');
  Assert.IsTrue(S.Contains('SibRefs.NamedElsewhere(S, Low, Path, DeclLine)'), 'the Judge callback asks the sibling index');
end;

procedure TDLLintperfHotSpotsTest.UnusedGlobalControlSeesPerSuspectScan;
begin
  var Bad: string:= Src(UG_UNIT).Replace('Result:= SibRefs.NamedElsewhere(S, Low, Path, DeclLine);',
    'for var R in S.FindRefsNamingInFiles(S.GetAllFileIds, [Low]) do Exit(True);');
  Assert.AreEqual(1, Count(Bad, REF_SCAN_RE), 'control: the per-suspect scan is counted');
end;

procedure TDLLintperfHotSpotsTest.ReadNeverAssignedNoPerSuspectScan;
begin
  var S: string:= Src(RNA_UNIT);
  Assert.AreEqual(0, Count(S, REF_SCAN_RE), 'FindRefsNamingInFiles call sites in read-never-assigned');
  Assert.IsTrue(S.Contains('SibRefs.RefsNaming(S, Low)'), 'the Judge callback asks TSiblingRefsByName');
end;

procedure TDLLintperfHotSpotsTest.ReadNeverAssignedControlSeesPerSuspectScan;
begin
  var Bad: string:= Src(RNA_UNIT).Replace('SibRefs.RefsNaming(S, Low)', 'S.FindRefsNamingInFiles(S.GetAllFileIds, [Low])');
  Assert.AreEqual(1, Count(Bad, REF_SCAN_RE), 'control: the per-suspect scan is counted');
end;

procedure TDLLintperfHotSpotsTest.MemberPrivateNoPerSuspectScan;
begin
  var S: string:= Src(ATLB_UNIT);
  Assert.AreEqual(0, Count(S, REF_SCAN_RE), 'FindRefsNamingInFiles call sites in member-could-be-private');
  Assert.IsTrue(S.Contains('SibRefs.RefsNaming(S, Low)'), 'the Judge callback asks TSiblingRefsByName');
end;

procedure TDLLintperfHotSpotsTest.MemberPrivateControlSeesPerSuspectScan;
begin
  var Bad: string:= Src(ATLB_UNIT).Replace('SibRefs.RefsNaming(S, Low)', 'S.FindRefsNamingInFiles(S.GetAllFileIds, [Low])');
  Assert.AreEqual(1, Count(Bad, REF_SCAN_RE), 'control: the per-suspect scan is counted');
end;

procedure TDLLintperfHotSpotsTest.TlsRegexHoisted;
begin
  var S: string:= Src(TLS_UNIT);
  Assert.AreEqual(0, Count(S, TLS_RE), 'per-routine TRegEx class-function calls');
  Assert.IsTrue(S.Contains('if not CertRx.IsMatch(Header) then Continue;'), 'certificate-word pre-filter');
end;

procedure TDLLintperfHotSpotsTest.TlsControlSeesPerRoutineRegex;
begin
  var Bad: string:= Src(TLS_UNIT).Replace('H:= HeaderRx.Match(Header);', 'H:= TRegEx.Match(Header, HEADER_RE, [roIgnoreCase]);');
  Assert.AreEqual(1, Count(Bad, TLS_RE), 'control: the per-routine regex is counted');
end;

procedure TDLLintperfHotSpotsTest.ParamTooWideOneStampRead;
begin
  Assert.AreEqual(1, Count(Src(NP_UNIT), STAMP_RE), 'IsFileCurrent call sites in the planner');
end;

procedure TDLLintperfHotSpotsTest.ParamTooWideControlSeesPerParamRead;
begin
  var Bad: string:= Src(NP_UNIT).Replace('if not FileCurrent(pR.Path) then',
    'if not TFile.Exists(pR.Path) or not IsFileCurrent(FStore, pR.Path) then');
  Assert.AreEqual(2, Count(Bad, STAMP_RE), 'control: the per-parameter stamp read is counted');
end;

procedure TDLLintperfHotSpotsTest.FixtureIndexes;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLLintperfHotSpotsTest.SiblingRefsByNameMatchesPerNameScan;
const
  ASKED: array[0..4] of string = ('foo', 'bar', 'baz', 'items', 'nosuchname');
var
  Names: TArray<string>;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
  { the asked names last, so at least 'items' and 'nosuchname' fall in the second chunk }
  for var I:= 1 to PAD_NAMES do Names:= Names + ['pad' + IntToStr(I)];
  for var N in ASKED do Names:= Names + [N];
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var Cache: TSiblingRefsByName:= TSiblingRefsByName.Create(Names);
  try
    var Total: Integer:= 0;
    for var N in ASKED do
    begin
      var Want: TArray<TReference>:= Store.FindRefsNamingInFiles(Store.GetAllFileIds, [N]);
      var Got : TArray<TReference>:= Cache.RefsNaming(Store, N);
      Assert.AreEqual(Length(Want), Length(Got), 'row count for ' + N);
      for var K:= 0 to High(Want) do
        Assert.AreEqual(Want[K].Id, Got[K].Id, Format('row %d of %s', [K, N]));
      Inc(Total, Length(Want));
    end;
    { vacuity: the fixture really has rows, and a name in the second chunk is answered }
    Assert.IsTrue(Total > 0, 'no rows at all -- the equivalence would be vacuous');
    Assert.IsTrue(Length(Cache.RefsNaming(Store, 'items')) > 0, 'items (second chunk) has rows');
  finally
    Cache.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLLintperfHotSpotsTest);

end.
