unit DLT.V220lsps4.TypedRules;

/// <summary>2.2 slice S4 of the typed-rules design: three shipped rules read the typefacts sidecar at the sites the index cannot type
/// (with-hides-outer-symbol, unsafe-typecast-without-is, assignment-narrows), and `typefacts --sites rules` lists those sites.</summary>
/// <remarks>Fixture tests\fixtures\v220\lsps4: Typed.pas marks each fact with a brace-F comment (type, kind, anchor, optionally stale) and
/// each finding with a trailing FIRE comment; the findings of a run must be exactly the FIRE lines, so every other typed site is a negative
/// control (an upcast, a guarded cast, a function, a type without the member, a stale fact, no fact). Reg.pas pins the shipped
/// di-impl-not-implementing for the Spring4D shape of the spec's candidate R10. The engine runs in-process. Category v220lsps4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The typed rules against the marked fixture.</summary>
  [TestFixture]
  [Category('v220lsps4')]
  TDLV220TypedRulesTest = class
  strict private
    FDir: string;
    FDb: string;
    function Run(const pArgs: array of string): TArray<string>;
    function Marked(const pRule: string; const pUnit: string): TArray<string>;
    function Sidecar: string;
    procedure WriteFacts;
    procedure CheckRule(const pRule: string);
  public
    /// <summary>Copies the fixture, indexes it and writes the facts its markers describe.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>with-hides-outer-symbol reports a with-target the index cannot type when a fresh fact types it.</summary>
    [Test] procedure WithHidesUsesFreshFacts;
    /// <summary>unsafe-typecast-without-is reports a cast of an operand the index cannot type when a fresh fact types it.</summary>
    [Test] procedure UnsafeCastUsesFreshFacts;
    /// <summary>assignment-narrows reports an Int64 property read into an Integer when a fresh fact types the property.</summary>
    [Test] procedure NarrowsUsesFreshFacts;
    /// <summary>No sidecar: the three rules are silent at those sites (the positive control ran first, with the sidecar).</summary>
    [Test] procedure NoSidecarIsSilent;
    /// <summary>A unit edited after the answer makes its facts stale: silent, never a guess.</summary>
    [Test] procedure EditedUnitMakesFactsStale;
    /// <summary>typefacts --sites rules lists every position a marker puts a fact on.</summary>
    [Test] procedure SitesRulesListsTheAnchors;
    /// <summary>--sites with an unknown class is a usage error that names the three classes.</summary>
    [Test] procedure SitesUnknownClassIsUsageError;
    /// <summary>R10 is the shipped di-impl-not-implementing: the non-implementing registration reports, the correct one is silent.</summary>
    [Test] procedure SpringImplementsIsShipped;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DRagLint.V220.TypeOnlyFacts;

const
  FIXTURES = 'tests\fixtures\v220\lsps4';
  F_FILES: array[0..3] of string = ('Typed.pas', 'Reg.pas', 'P.dpr', 'P.dproj');
  MARK = 'FIRE ';
  FACT_RX = '\{F (\w+) (\w+) (\w+)( stale)?\}';
  STALE_HASH = 'stale-hash';
  // positive-control: the three widened rules and the shipped Spring rule
  RULE_WITH = 'with-hides-outer-symbol';
  RULE_CAST = 'unsafe-typecast-without-is';
  RULE_NARROW = 'assignment-narrows';
  RULE_DI = 'di-impl-not-implementing';
  MIN_MARKS: Integer = 1;
  ALL_FACT_LINES: Integer = 11;

{ The 1-based column of the first whole-word pWord in pCode; 0 when there is none. }
function WordColumn(const pCode, pWord: string): Integer;
begin
  var LMatch: TMatch:= TRegEx.Match(pCode, '\b' + pWord + '\b');
  Result:= if LMatch.Success then LMatch.Index else 0;  { TMatch.Index is 1-based }
end;

function TDLV220TypedRulesTest.Sidecar: string;
begin
  Result:= TPath.Combine(FDir, '_D-RAG\P.typefacts.sqlite');
end;

procedure TDLV220TypedRulesTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220lsps4');
  for var LName: string in F_FILES do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, '_D-RAG\P.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
  WriteFacts;
end;

procedure TDLV220TypedRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The facts the brace-F markers of Typed.pas describe, written the way `typefacts` writes them (fresh hash unless marked stale). }
procedure TDLV220TypedRulesTest.WriteFacts;
begin
  var LUnit: string:= TPath.Combine(FDir, 'Typed.pas');
  var LHash: string:= FileContentHash(LUnit);
  var LLines: TArray<string>:= TFile.ReadAllLines(LUnit);
  DeleteFile(Sidecar);  { False for a missing file: not an error }  // dl:ok ignored-must-use-result@3760 -- REVIEWED 2026-12-21 LZ22-7: test setup, a failed call surfaces at the next read or write
  var LFactRx: TRegEx:= TRegEx.Create(FACT_RX);
  var LStore: TTypeFactsStore:= TTypeFactsStore.Create(Sidecar);
  try
    for var I: Integer:= 0 to High(LLines) do
    begin
      var LMatch: TMatch:= LFactRx.Match(LLines[I]);
      if not LMatch.Success or LLines[I].Trim.StartsWith('//') then Continue;
      var LCode: string:= LLines[I].Substring(0, LMatch.Index);
      var LCol: Integer:= WordColumn(LCode, LMatch.Groups[3].Value);
      Assert.IsTrue(LCol > 0, 'anchor on line ' + (I + 1).ToString);
      var LFact: TTypeFact:= Default(TTypeFact);
      LFact.FilePath:= LUnit;
      LFact.FileHash:= if LMatch.Value.EndsWith(' stale}') then STALE_HASH else LHash;
      LFact.Line:= I + 1;
      LFact.Col:= LCol;
      LFact.Name:= LMatch.Groups[3].Value;
      LFact.DeclKind:= LMatch.Groups[2].Value;
      LFact.LspTypeText:= LMatch.Groups[1].Value;
      LFact.Outcome:= tfoAnswered;
      LStore.Put(LFact);
    end;
    Assert.AreEqual(ALL_FACT_LINES, LStore.Count, 'the fixture marks this many facts');
  finally
    LStore.Free;
  end;
  TypedFactsReset;
end;

{ The findings as 'file:line:rule'. }
function TDLV220TypedRulesTest.Run(const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  LArgs:= LArgs + ['--json', '--config', TPath.Combine(FDir, 'empty.json')];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsNotNull(LRoot, 'no JSON (exit ' + R.ExitCode.ToString + '); stderr: ' + R.StdErr);
    var LItems: TJSONArray:= if LRoot is TJSONArray then TJSONArray(LRoot) else LRoot.GetValue<TJSONArray>('findings');
    for var LItem: TJSONValue in LItems do
      Result:= Result + [Format('%s:%d:%s', [ExtractFileName(LItem.GetValue<string>('file_path')),
        LItem.GetValue<Integer>('start_line'), LItem.GetValue<string>('rule')])];
  finally
    LRoot.Free;
  end;
end;

function TDLV220TypedRulesTest.Marked(const pRule, pUnit: string): TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, pUnit));
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].TrimRight.EndsWith(MARK + pRule) then Result:= Result + [Format('%s:%d:%s', [pUnit, I + 1, pRule])];
end;

function OfRule(const pLines: TArray<string>; const pRule: string): string;
begin
  var LKept: TArray<string>:= nil;
  for var LLine: string in pLines do
    if LLine.EndsWith(':' + pRule) then LKept:= LKept + [LLine];
  TArray.Sort<string>(LKept);
  Result:= string.Join(' ', LKept);
end;

function Joined(const pLines: TArray<string>): string;
begin
  var LCopy: TArray<string>:= Copy(pLines);
  TArray.Sort<string>(LCopy);
  Result:= string.Join(' ', LCopy);
end;

{ Exactly the FIRE lines of the rule, in lint-all and in lint <file>. }
procedure TDLV220TypedRulesTest.CheckRule(const pRule: string);
begin
  var LWant: TArray<string>:= Marked(pRule, 'Typed.pas');
  Assert.AreEqual(MIN_MARKS, Integer(Length(LWant)), 'the fixture marks the positive control of ' + pRule);
  Assert.AreEqual(Joined(LWant), OfRule(Run(['lint-all', '--db', FDb, '--rule', pRule]), pRule), 'lint-all ' + pRule);
  Assert.AreEqual(Joined(LWant), OfRule(Run(['lint', TPath.Combine(FDir, 'Typed.pas'), '--db', FDb, '--rule', pRule]), pRule),
    'lint <file> ' + pRule);
end;

procedure TDLV220TypedRulesTest.WithHidesUsesFreshFacts;
begin
  CheckRule(RULE_WITH);
end;

procedure TDLV220TypedRulesTest.UnsafeCastUsesFreshFacts;
begin
  CheckRule(RULE_CAST);
end;

procedure TDLV220TypedRulesTest.NarrowsUsesFreshFacts;
begin
  CheckRule(RULE_NARROW);
end;

procedure TDLV220TypedRulesTest.NoSidecarIsSilent;
begin
  var LAway: string:= Sidecar + '.away';
  Assert.AreEqual(MIN_MARKS, Integer(Length(Marked(RULE_NARROW, 'Typed.pas'))), 'positive control');
  Assert.AreEqual(Joined(Marked(RULE_NARROW, 'Typed.pas')), OfRule(Run(['lint-all', '--db', FDb, '--rule', RULE_NARROW]), RULE_NARROW),
    'positive control: with the sidecar the rule reports');
  TFile.Move(Sidecar, LAway);
  try
    for var LRule: string in [RULE_WITH, RULE_CAST, RULE_NARROW] do
      Assert.AreEqual('', OfRule(Run(['lint-all', '--db', FDb, '--rule', LRule]), LRule), 'no sidecar: ' + LRule + ' is silent');
  finally
    TFile.Move(LAway, Sidecar);
  end;
end;

procedure TDLV220TypedRulesTest.EditedUnitMakesFactsStale;
begin
  var LUnit: string:= TPath.Combine(FDir, 'Typed.pas');
  var LOriginal: string:= TFile.ReadAllText(LUnit);
  Assert.AreEqual(Joined(Marked(RULE_CAST, 'Typed.pas')), OfRule(Run(['lint-all', '--db', FDb, '--rule', RULE_CAST]), RULE_CAST),
    'positive control: unedited, the rule reports');
  TFile.WriteAllText(LUnit, LOriginal + '// edited after the answer' + sLineBreak, TEncoding.ASCII);  { no line moves: only the hash does }
  try
    for var LRule: string in [RULE_WITH, RULE_CAST, RULE_NARROW] do
      Assert.AreEqual('', OfRule(Run(['lint-all', '--db', FDb, '--rule', LRule]), LRule), 'edited unit: ' + LRule + ' is silent');
  finally
    TFile.WriteAllText(LUnit, LOriginal, TEncoding.ASCII);
  end;
end;

procedure TDLV220TypedRulesTest.SitesRulesListsTheAnchors;
begin
  var R: TDLRunResult:= TDLEngine.Run(['typefacts', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb, '--sites', 'rules',
    '--dry-run'], FDir);
  Assert.AreEqual(0, R.ExitCode, R.StdOut + R.StdErr);
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, 'Typed.pas'));
  var LSeen: Integer:= 0;
  var LFactRx: TRegEx:= TRegEx.Create(FACT_RX);
  for var I: Integer:= 0 to High(LLines) do
  begin
    var LMatch: TMatch:= LFactRx.Match(LLines[I]);
    if not LMatch.Success or LLines[I].Trim.StartsWith('//') then Continue;
    var LCol: Integer:= WordColumn(LLines[I].Substring(0, LMatch.Index), LMatch.Groups[3].Value);
    Assert.IsTrue(R.StdOut.ToLower.Contains(Format('typed.pas(%d,%d) %s', [I + 1, LCol, LMatch.Groups[3].Value]).ToLower),
      Format('site Typed.pas(%d,%d) %s is asked: %s', [I + 1, LCol, LMatch.Groups[3].Value, R.StdOut]));
    Inc(LSeen);
  end;
  Assert.AreEqual(ALL_FACT_LINES, LSeen);
end;

procedure TDLV220TypedRulesTest.SitesUnknownClassIsUsageError;
begin
  var R: TDLRunResult:= TDLEngine.Run(['typefacts', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb, '--sites', 'everything',
    '--dry-run'], FDir);
  Assert.AreNotEqual(0, R.ExitCode);
  Assert.IsTrue((R.StdOut + R.StdErr).Contains('doubtful, rules or all'), R.StdOut + R.StdErr);
end;

procedure TDLV220TypedRulesTest.SpringImplementsIsShipped;
begin
  var LWant: TArray<string>:= Marked(RULE_DI, 'Reg.pas');
  Assert.AreEqual(MIN_MARKS, Integer(Length(LWant)), 'the fixture marks the non-implementing registration');
  Assert.AreEqual(Joined(LWant), OfRule(Run(['lint-all', '--db', FDb, '--rule', RULE_DI]), RULE_DI),
    'the shipped rule reports exactly the non-implementing RegisterType; the correct one is silent');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220TypedRulesTest);

end.
