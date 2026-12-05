unit DLT.T2a3.CheckInitIntra;

/// <summary>check-init lane HBINTRA (1.52): must-analysis inside ONE routine. For every routine of the
/// IntraShapes fixture the exact truth row exit=&lt;T|F&gt; skipped=&lt;T|F&gt; q=&lt;one letter per query site&gt; (T / F, suffix c
/// for a site inside an anonymous-method body); controls: --entry-done turns StraightNoDom's query T, every query is
/// located (vacuity), and a table with one flipped letter is reported.</summary>
/// <remarks>Twin of tests\autotest\run_check_init_intra.ps1 (30 truth rows + 6 checks -> 36 tests). The runner compiled
/// tests\fixtures\happens-before\intra-driver\IntraDriver.dpr with dcc64; the twin runs the driver's logic in-process
/// (DRagLint.Query.HappensBefore.Intra.SolveRoutine with the {M} / {Q} marker sites) against the same fixture.
/// Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_check_init_intra.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@1eca -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2a3')]
  TDLT2a3CheckInitIntraTest = class
  strict private
    FWork: string;
    FDb: string;
    FUnit: string;
    FIndexCode: Integer;
    FRoutines: TArray<string>;
    FActual: TArray<string>;
    FFound: TArray<Boolean>;
    FUnlocated: string;
    FLocatedCount: Integer;
    FEntryDone: Boolean;
    function Solve(const pOnly: string; pEntryDone: Boolean; out pNames, pRows: TArray<string>; out pFound: TArray<Boolean>;
      out pUnlocated: string; out pLocated: Integer): Integer;
    function ActualOf(const pName: string): string;
    function Mismatches(const pExpected: TArray<string>): TArray<string>;
  public
    /// <summary>Indexes the fixture and solves every marked routine once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture indexes with exit 0.</summary>
    [Test] procedure FixtureIndexes;
    /// <summary>The truth row of one routine is exact.</summary>
    /// <param name="pIndex">Index into the truth table.</param>
    [Test]
    [TestCase('StraightDom', '0')]
    [TestCase('StraightNoDom', '1')]
    [TestCase('IfElseDom', '2')]
    [TestCase('IfNoElseNoDom', '3')]
    [TestCase('CaseElseDom', '4')]
    [TestCase('CaseNoElseNoDom', '5')]
    [TestCase('WhileDom', '6')]
    [TestCase('WhileNoDom', '7')]
    [TestCase('RepeatDom', '8')]
    [TestCase('RepeatNoDom', '9')]
    [TestCase('ForLiteralDom', '10')]
    [TestCase('ForNoDom', '11')]
    [TestCase('TryFinallyAfterDom', '12')]
    [TestCase('TryFinallyInFinallyNoDom', '13')]
    [TestCase('TryFinallyInFinallyDom', '14')]
    [TestCase('TryExceptAfterNoDom', '15')]
    [TestCase('TryExceptAfterDom', '16')]
    [TestCase('TryExceptInHandlerNoDom', '17')]
    [TestCase('TryExceptInHandlerDom', '18')]
    [TestCase('ExitBeforeMark', '19')]
    [TestCase('RaiseBeforeMark', '20')]
    [TestCase('AnonMarkInside', '21')]
    [TestCase('AnonMarkOutside', '22')]
    [TestCase('GotoRoutine', '23')]
    [TestCase('ShortCircuitNoDom', '24')]
    [TestCase('ShortCircuitDom', '25')]
    [TestCase('TernaryNoDom', '26')]
    [TestCase('TernaryCondDom', '27')]
    [TestCase('WithOpaqueNoDom', '28')]
    [TestCase('SameItemNoDom', '29')]
    procedure TruthRow(pIndex: Integer);
    /// <summary>No routine outside the truth table was solved.</summary>
    [Test] procedure NoUnlistedRoutines;
    /// <summary>Every routine is found (its definition located).</summary>
    [Test] procedure EveryRoutineFound;
    /// <summary>Vacuity control: every query site is located (a refused CFG excepted).</summary>
    [Test] procedure ControlEveryQueryLocated;
    /// <summary>Positive control: --entry-done makes StraightNoDom's query T.</summary>
    [Test] procedure ControlEntryDoneMakesQueryTrue;
    /// <summary>Comparator control: a flipped row is reported.</summary>
    [Test] procedure ControlComparatorReportsFlip;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Query.HappensBefore.Intra,
  DRagLint.Query.HappensBefore.Types,
  DRagLint.Storage.SQLite,
  DLT.Paths,
  DLT.T2a3.Util,
  DLT.WorkDir;

const
  MARK_TAG = '{M}';
  QUERY_TAG = '{Q}';
  // routine|expected row: exit=<bit at normal exit> skipped=<cfg refused> q=<one letter per query site, suffix c inside an anonymous method>
  TRUTH: array[0..29] of string = (
    'StraightDom|exit=T skipped=F q=T',
    'StraightNoDom|exit=T skipped=F q=F',
    'IfElseDom|exit=T skipped=F q=T',
    'IfNoElseNoDom|exit=F skipped=F q=F',
    'CaseElseDom|exit=T skipped=F q=T',
    'CaseNoElseNoDom|exit=F skipped=F q=F',
    'WhileDom|exit=F skipped=F q=T',
    'WhileNoDom|exit=F skipped=F q=F',
    'RepeatDom|exit=T skipped=F q=T',
    'RepeatNoDom|exit=F skipped=F q=F',
    'ForLiteralDom|exit=T skipped=F q=T',
    'ForNoDom|exit=F skipped=F q=F',
    'TryFinallyAfterDom|exit=T skipped=F q=T',
    'TryFinallyInFinallyNoDom|exit=T skipped=F q=F',
    'TryFinallyInFinallyDom|exit=T skipped=F q=T',
    'TryExceptAfterNoDom|exit=F skipped=F q=F',
    'TryExceptAfterDom|exit=T skipped=F q=T',
    'TryExceptInHandlerNoDom|exit=F skipped=F q=F',
    'TryExceptInHandlerDom|exit=T skipped=F q=T',
    'ExitBeforeMark|exit=F skipped=F q=T',
    'RaiseBeforeMark|exit=T skipped=F q=T',
    'AnonMarkInside|exit=F skipped=F q=F',
    'AnonMarkOutside|exit=T skipped=F q=Fc,T',
    'GotoRoutine|exit=F skipped=T q=F',
    'ShortCircuitNoDom|exit=F skipped=F q=F',
    'ShortCircuitDom|exit=T skipped=F q=T',
    'TernaryNoDom|exit=F skipped=F q=F',
    'TernaryCondDom|exit=T skipped=F q=T',
    'WithOpaqueNoDom|exit=F skipped=F q=F',
    'SameItemNoDom|exit=T skipped=F q=F');

function TF(pValue: Boolean): string;
begin
  Result:= (if pValue then 'T' else 'F');
end;

procedure CollectSites(const pLines: TArray<string>; pFirst, pLast: Integer; const pTag: string; pList: TList<THbSite>);
begin
  for var L: Integer:= pFirst to pLast do
  begin
    if (L < 1) or (L > Length(pLines)) then
      Continue;
    var P: Integer:= Pos(pTag, pLines[L - 1]);
    while P > 0 do
    begin
      var S: THbSite:= Default(THbSite);
      S.Line:= L;
      S.Col:= P + Length(pTag);
      pList.Add(S);
      P:= Pos(pTag, pLines[L - 1], P + Length(pTag));
    end;
  end;
end;

function TDLT2a3CheckInitIntraTest.Solve(const pOnly: string; pEntryDone: Boolean; out pNames, pRows: TArray<string>;
  out pFound: TArray<Boolean>; out pUnlocated: string; out pLocated: Integer): Integer;
begin
  // The IntraDriver.dpr logic: every routine of the unit that carries {Q} query sites is solved with its {M} marks.
  pNames:= nil;
  pRows:= nil;
  pFound:= nil;
  pUnlocated:= '';
  pLocated:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(FUnit);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var Syms: TList<TSymbol>:= TList<TSymbol>.Create;
  var Marks: TList<THbSite>:= TList<THbSite>.Create;
  var Queries: TList<THbSite>:= TList<THbSite>.Create;
  try
    for var S: TSymbol in Store.FindSymbolsByFile(FUnit) do
      if (S.Kind in [skProcedure, skFunction]) and ((pOnly = '') or SameText(S.Name, pOnly)) then
        Syms.Add(S);
    Syms.Sort(TComparer<TSymbol>.Construct(
      function(const pLeft, pRight: TSymbol): Integer
      begin
        Result:= pLeft.StartLine - pRight.StartLine;
      end));
    for var S: TSymbol in Syms do
    begin
      var First: Integer:= (if S.ImplStartLine > 0 then S.ImplStartLine else S.StartLine);
      var Last: Integer:= (if S.ImplEndLine > 0 then S.ImplEndLine else S.EndLine);
      Marks.Clear;
      Queries.Clear;
      CollectSites(Lines, First, Last, MARK_TAG, Marks);
      CollectSites(Lines, First, Last, QUERY_TAG, Queries);
      if Queries.Count = 0 then
        Continue;
      var St:= SolveRoutine(Store, S.Id, Marks.ToArray, Queries.ToArray, pEntryDone);
      var Letters: string:= '';
      for var Q: Integer:= 0 to High(St.Queries) do
      begin
        Letters:= Letters + (if Letters = '' then '' else ',') + TF(St.Queries[Q].Done) + (if St.Queries[Q].InClosure then 'c' else '');
        Inc(pLocated);
        // A refused CFG (skipped) answers F without matching items; every other query must match one.
        if not St.Queries[Q].Located and not St.CfgSkipped then
          pUnlocated:= pUnlocated + S.Name + '#' + (Q + 1).ToString + ',';
      end;
      pNames:= pNames + [S.Name];
      pFound:= pFound + [St.Found];
      pRows:= pRows + [Format('exit=%s skipped=%s q=%s', [TF(St.ExitDone), TF(St.CfgSkipped), Letters])];
    end;
    Result:= Length(pNames);
  finally
    Queries.Free;
    Marks.Free;
    Syms.Free;
    TAstParseCache.Clear;
  end;
end;

function TDLT2a3CheckInitIntraTest.ActualOf(const pName: string): string;
begin
  Result:= '<missing>';
  for var I: Integer:= 0 to Min(High(FRoutines), High(FActual)) do
    if FRoutines[I] = pName then
      Exit(FActual[I]);
end;

function TDLT2a3CheckInitIntraTest.Mismatches(const pExpected: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var E: string in pExpected do
  begin
    var P: Integer:= E.IndexOf('|');
    var Got: string:= ActualOf(E.Substring(0, P));
    if Got <> E.Substring(P + 1) then
      Result:= Result + [Format('%s expected [%s] got [%s]', [E.Substring(0, P), E.Substring(P + 1), Got])];
  end;
end;

procedure TDLT2a3CheckInitIntraTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-hbintra');
  var Fix: string:= TPath.Combine(FWork, 'fixture');
  TDirectory.CreateDirectory(Fix);
  FUnit:= TDLWorkDir.CopyInto(TDLPaths.Repo('tests\fixtures\happens-before\intra-shapes\IntraShapes.pas'), Fix);
  FDb:= TPath.Combine(FWork, 'intra.sqlite');
  TT2a3.Verb(['index', Fix, '--db', FDb], FWork, FIndexCode);
  var Located: Integer;
  Solve('', False, FRoutines, FActual, FFound, FUnlocated, Located);
  FLocatedCount:= Located;
  var Names, Rows: TArray<string>;
  var Found: TArray<Boolean>;
  var Unlocated: string;
  Solve('StraightNoDom', True, Names, Rows, Found, Unlocated, Located);
  FEntryDone:= (Length(Rows) = 1) and Rows[0].EndsWith('q=T');
end;

procedure TDLT2a3CheckInitIntraTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CheckInitIntraTest.FixtureIndexes;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit');
end;

procedure TDLT2a3CheckInitIntraTest.TruthRow(pIndex: Integer);
begin
  if not InRange(pIndex, 0, High(TRUTH)) then
    raise ERangeError.Create('truth row index');
  Assert.AreEqual('', string.Join(' ;; ', Mismatches([TRUTH[pIndex]])), 'truth row');
end;

procedure TDLT2a3CheckInitIntraTest.NoUnlistedRoutines;
begin
  var Extra: string:= '';
  for var R: string in FRoutines do
  begin
    var Listed: Boolean:= False;
    for var T: string in TRUTH do
      Listed:= Listed or T.StartsWith(R + '|');
    if not Listed then
      Extra:= Extra + R + ',';
  end;
  Assert.AreEqual('', Extra, 'routines not in the truth table');
  Assert.AreEqual<Integer>(Length(TRUTH), Length(FRoutines), 'solved routine count');
end;

procedure TDLT2a3CheckInitIntraTest.EveryRoutineFound;
begin
  var NotFound: string:= '';
  for var I: Integer:= 0 to Min(High(FFound), High(FRoutines)) do
    if not FFound[I] then
      NotFound:= NotFound + FRoutines[I] + ',';
  Assert.AreEqual('', NotFound, 'routines whose definition was not located');
end;

procedure TDLT2a3CheckInitIntraTest.ControlEveryQueryLocated;
begin
  Assert.IsTrue((FLocatedCount > 0) and (FUnlocated = ''), 'unlocated: ' + FUnlocated);
end;

procedure TDLT2a3CheckInitIntraTest.ControlEntryDoneMakesQueryTrue;
begin
  Assert.IsTrue(FEntryDone, '--entry-done did not make StraightNoDom q=T');
end;

procedure TDLT2a3CheckInitIntraTest.ControlComparatorReportsFlip;
begin
  Assert.IsTrue(Length(Mismatches(['StraightDom|exit=T skipped=F q=F'])) >= 1, 'a flipped row was not reported');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CheckInitIntraTest);

end.