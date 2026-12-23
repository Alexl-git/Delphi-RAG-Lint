unit DLT.V240dlonly24.DlOnlyRules;

/// <summary>2.4 DLONLY24 (owner ruling D6, 2026-12-22): --dl-only covers the lint rules and the charts. Under --dl-only no
/// DelphiLSP-origin data reaches a rule or a chart: neither the lsp call edges (LSPLINT, 2.2, pinned by v220lsplint) nor the
/// type facts of the typefacts sidecar that the typed rules read (TypeOnlyFacts.TypedFactAt, TypedFacts.TypedFactsFor).</summary>
/// <remarks>Fixture recipe: tests\fixtures\v220\lsps4 copied to a work folder, indexed, and a sidecar written from its brace-F
/// markers exactly as v220lsps4 does (11 answered facts, no DelphiLSP). The facts carry no declaration, so the lsp-edges stage
/// makes NO lsp call edge: every finding the facts make is a typed-rule finding, which is what 2.3 leaves uncovered.
/// RED on v2.3.0: T1-T5 and T7-T8 (the facts reach the rules under --dl-only; the attribution pass and the census look at
/// lsp edges only; findings-map starts its child lint-all without --dl-only and counts the lint-edges note row as a finding).
/// T6 compiles on v2.3.0 (SetDlOnlyEdges exists) and is RED by assert.
/// Positive controls: each test first shows the facts DO change the default answer. Category v240dlonly24.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>--dl-only against a typefacts sidecar that holds type facts and makes no lsp edge.</summary>
  [TestFixture]
  [Category('v240dlonly24')]
  TDLV240DlOnlyRulesTest = class
  strict private
    FDir: string;
    FDb : string;
    function Sidecar: string;
    procedure WriteFacts;
    function RunRaw(const pArgs: array of string): string;
    function RunNotices(const pArgs: array of string): string;
    function Run(const pArgs: array of string): TArray<string>;
    function Marked(const pRule: string): TArray<string>;
    function WithoutSidecar(const pArgs: array of string): TArray<string>;
    function MapCsv(const pOutRoot: string; const pExtra: array of string): string;
  public
    /// <summary>Copies the fixture, indexes it and writes the facts its markers describe.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Positive control then RED: the three typed rules report the FIRE lines from the facts; under --dl-only they are
    /// silent on lint-all and on lint &lt;file&gt; (the facts are not read).</summary>
    [Test] procedure T1_TypedRulesSilentUnderDlOnly;
    /// <summary>The whole --dl-only answer (every rule, lint-all and lint &lt;file&gt;) equals the answer with the sidecar moved
    /// away: --dl-only is the answer of a machine without DelphiLSP.</summary>
    [Test] procedure T2_DlOnlyEqualsNoSidecar;
    /// <summary>Guard 2 for facts: with a sidecar and no lsp edge, a finding only the facts make carries "via":"lsp"; a finding of
    /// any other rule carries no via.</summary>
    [Test] procedure T3_FactFindingsTaggedLsp;
    /// <summary>Guard 1 for facts: the JSON census row says mode "dl+lsp" when the run read type facts, mode "dl" plus
    /// "facts_not_used": 11 under --dl-only; the stderr banner says the typed rules read no type facts.</summary>
    [Test] procedure T4_CensusSaysFactsNotRead;
    /// <summary>Guard 3 for facts: a baseline written while the facts were read records "dl+lsp" and is refused by a --dl-only
    /// run (exit 2); a --dl-only baseline compares with a --dl-only run (positive control, exit 0).</summary>
    [Test] procedure T5_BaselineModeCountsFacts;
    /// <summary>White box: both choke points answer "no facts" while the run's --dl-only is on, and answer again once it is off.</summary>
    [Test] procedure T6_ChokePointsInProcess;
    /// <summary>Charts: ask findings-map --target project --dl-only draws the map of the index without facts (its CSV equals the
    /// CSV with the sidecar moved away); without --dl-only the facts change the CSV (positive control).</summary>
    [Test] procedure T7_FindingsMapDlOnly;
    /// <summary>Charts: the lint-edges note row of the child lint-all is not a finding -- no "files this index does not hold".</summary>
    [Test] procedure T8_FindingsMapSkipsEdgesRow;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DRagLint.V220.TypedFacts,
  DRagLint.CLI.EdgeMode;

const
  FIXTURES = 'tests\fixtures\v220\lsps4';
  F_FILES: array[0..3] of string = ('Typed.pas', 'Reg.pas', 'P.dpr', 'P.dproj');
  F_UNIT = 'Typed.pas';
  MARK = 'FIRE ';
  FACT_RX = '\{F (\w+) (\w+) (\w+)( stale)?\}';
  STALE_HASH = 'stale-hash';
  EDGES_RULE = 'lint-edges';
  RULE_WITH = 'with-hides-outer-symbol';
  RULE_CAST = 'unsafe-typecast-without-is';
  RULE_NARROW = 'assignment-narrows';
  TYPED_RULES: array[0..2] of string = (RULE_WITH, RULE_CAST, RULE_NARROW);
  ON_TYPED_RULES: array[0..1] of string = (RULE_WITH, RULE_NARROW);  { ON by default: a plain lint-all runs them }
  ALL_FACT_LINES: Integer = 11;
  EXIT_REFUSED = 2;
  BANNER_FACTS_OFF = 'typed rules read no type facts';
  MAP_CSV = 'findings_map.csv';
  MAP_DOT = 'graph.dot';
  MAP_META = 'meta.json';
  OUTSIDE_NONE = '"OutsideIndex": 0,';
  OUTSIDE_TEXT = 'this index does not hold';

function WordColumn(const pCode, pWord: string): Integer;
begin
  var LMatch: TMatch:= TRegEx.Match(pCode, '\b' + pWord + '\b');
  Result:= if LMatch.Success then LMatch.Index else 0;
end;

function Sorted(const pLines: TArray<string>): string;
begin
  var LCopy: TArray<string>:= Copy(pLines);
  TArray.Sort<string>(LCopy);
  Result:= string.Join(' ', LCopy);
end;

{ The entries of pLines whose rule (third field) is pRule. }
function OfRule(const pLines: TArray<string>; const pRule: string): string;
begin
  var LKept: TArray<string>:= nil;
  for var LLine: string in pLines do
  begin
    var LParts: TArray<string>:= LLine.Split([':']);
    if SameStr(LParts[2], pRule) then
    begin
      LKept:= LKept + [LParts[0] + ':' + LParts[1] + ':' + pRule];
    end;
  end;
  Result:= Sorted(LKept);
end;

{ pLines without the via field: 'file:line:rule'. }
function Plain(const pLines: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var LLine: string in pLines do
  begin
    var LParts: TArray<string>:= LLine.Split([':']);
    Result:= Result + [LParts[0] + ':' + LParts[1] + ':' + LParts[2]];
  end;
end;

function TDLV240DlOnlyRulesTest.Sidecar: string;
begin
  Result:= TPath.Combine(FDir, '_D-RAG\P.typefacts.sqlite');
end;

procedure TDLV240DlOnlyRulesTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v240dlonly24');
  for var LName: string in F_FILES do
  begin
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  end;
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, '_D-RAG\P.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
  WriteFacts;
  { the recipe's premise: type facts only, no lsp call edge -- the lsp-edges stage finds no declaration to bind }
  var LEdges: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb], FDir);
  Assert.AreEqual(0, LEdges.ExitCode, 'reindex with the sidecar: ' + LEdges.StdErr);
  var LCensus: string:= TDLEngine.Run(['lint-all', '--db', FDb, '--config', TPath.Combine(FDir, 'empty.json')], FDir).StdErr;
  Assert.Contains(LCensus, ', lsp 0, ', 'premise: no lsp call edge; ' + LCensus);
end;

procedure TDLV240DlOnlyRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The facts the brace-F markers of Typed.pas describe, written the way `typefacts` writes them (v220lsps4 WriteFacts). }
procedure TDLV240DlOnlyRulesTest.WriteFacts;
begin
  var LUnit: string:= TPath.Combine(FDir, F_UNIT);
  var LHash: string:= FileContentHash(LUnit);
  var LLines: TArray<string>:= TFile.ReadAllLines(LUnit);
  var LFactRx: TRegEx:= TRegEx.Create(FACT_RX);
  var LStore: TTypeFactsStore:= TTypeFactsStore.Create(Sidecar);
  try
    for var I: Integer:= 0 to High(LLines) do
    begin
      var LMatch: TMatch:= LFactRx.Match(LLines[I]);
      if not LMatch.Success or LLines[I].Trim.StartsWith('//') then Continue;
      var LCol: Integer:= WordColumn(LLines[I].Substring(0, LMatch.Index), LMatch.Groups[3].Value);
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
end;

{ The --json document of a lint verb (stdout), as written. }
function TDLV240DlOnlyRulesTest.RunRaw(const pArgs: array of string): string;
begin
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do
  begin
    LArgs:= LArgs + [LA];
  end;
  LArgs:= LArgs + ['--json', '--config', TPath.Combine(FDir, 'empty.json')];
  Result:= TDLEngine.Run(LArgs, FDir).StdOut;
end;

{ 2.4 run notices: the --notices-file document of a lint verb (the lint-edges note row lives there, not in --json). }
function TDLV240DlOnlyRulesTest.RunNotices(const pArgs: array of string): string;
begin
  var LFile: string:= TPath.Combine(FDir, 'notices-' + TGUID.NewGuid.ToString + '.json');
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do
  begin
    LArgs:= LArgs + [LA];
  end;
  LArgs:= LArgs + ['--json', '--config', TPath.Combine(FDir, 'empty.json'), '--notices-file', LFile];
  TDLEngine.Run(LArgs, FDir);
  Result:= if TFile.Exists(LFile) then TFile.ReadAllText(LFile) else '';
end;

{ The findings as 'file:line:rule:via' (via '' for a DL finding); the lint-edges note row is left out. }
function TDLV240DlOnlyRulesTest.Run(const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(RunRaw(pArgs));
  try
    Assert.IsTrue(LRoot is TJSONArray, 'a bare JSON array of findings');
    for var LItem: TJSONValue in TJSONArray(LRoot) do
    begin
      var LRule: string:= LItem.GetValue<string>('rule', '');
      if SameStr(LRule, EDGES_RULE) then
      begin
        Continue;
      end;
      Result:= Result + [Format('%s:%d:%s:%s', [ExtractFileName(LItem.GetValue<string>('file_path', '')),
        LItem.GetValue<Integer>('start_line', 0), LRule, LItem.GetValue<string>('via', '')])];
    end;
  finally
    LRoot.Free;
  end;
end;

function TDLV240DlOnlyRulesTest.Marked(const pRule: string): TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, F_UNIT));
  for var I: Integer:= 0 to High(LLines) do
  begin
    if LLines[I].TrimRight.EndsWith(MARK + pRule) then
    begin
      Result:= Result + [Format('%s:%d:%s', [F_UNIT, I + 1, pRule])];
    end;
  end;
end;

{ Run with the sidecar moved away: the answer of a machine that never ran typefacts. }
function TDLV240DlOnlyRulesTest.WithoutSidecar(const pArgs: array of string): TArray<string>;
begin
  var LAway: string:= Sidecar + '.away';
  TFile.Move(Sidecar, LAway);
  try
    Result:= Run(pArgs);
  finally
    TFile.Move(LAway, Sidecar);
  end;
end;

procedure TDLV240DlOnlyRulesTest.T1_TypedRulesSilentUnderDlOnly;
begin
  var LUnit: string:= TPath.Combine(FDir, F_UNIT);
  for var LRule: string in TYPED_RULES do
  begin
    var LWant: string:= Sorted(Marked(LRule));
    Assert.IsTrue(LWant <> '', 'the fixture marks the positive control of ' + LRule);
    Assert.AreEqual(LWant, OfRule(Run(['lint-all', '--db', FDb, '--rule', LRule]), LRule), 'positive control: lint-all ' + LRule);
    Assert.AreEqual('', OfRule(Run(['lint-all', '--db', FDb, '--rule', LRule, '--dl-only']), LRule),
      'lint-all --dl-only: ' + LRule + ' reads no type fact');
    Assert.AreEqual('', OfRule(Run(['lint', LUnit, '--db', FDb, '--rule', LRule, '--dl-only']), LRule),
      'lint <file> --dl-only: ' + LRule + ' reads no type fact');
  end;
end;

procedure TDLV240DlOnlyRulesTest.T2_DlOnlyEqualsNoSidecar;
begin
  var LUnit: string:= TPath.Combine(FDir, F_UNIT);
  var LEnable: string:= RULE_CAST;
  var LWith: TArray<string>:= Plain(Run(['lint-all', '--db', FDb, '--enable', LEnable]));
  var LBare: TArray<string>:= Plain(WithoutSidecar(['lint-all', '--db', FDb, '--enable', LEnable]));
  Assert.AreNotEqual(Sorted(LBare), Sorted(LWith), 'positive control: the facts change the default answer');
  Assert.AreEqual(Sorted(LBare), Sorted(Plain(Run(['lint-all', '--db', FDb, '--enable', LEnable, '--dl-only']))),
    'lint-all --dl-only = the answer without a sidecar');
  Assert.AreEqual(Sorted(Plain(WithoutSidecar(['lint', LUnit, '--db', FDb, '--enable', LEnable]))),
    Sorted(Plain(Run(['lint', LUnit, '--db', FDb, '--enable', LEnable, '--dl-only']))),
    'lint <file> --dl-only = the answer without a sidecar');
end;

procedure TDLV240DlOnlyRulesTest.T3_FactFindingsTaggedLsp;
begin
  var LRows: TArray<string>:= Run(['lint-all', '--db', FDb]);
  var LFactMade: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LRule: string in ON_TYPED_RULES do
    begin
      for var LKey: string in Marked(LRule) do
      begin
        LFactMade.AddOrSetValue(LKey, True);
      end;
    end;
    Assert.IsTrue(LFactMade.Count > 0, 'positive control: the fixture marks fact-made findings');
    var LTagged: Integer:= 0;
    var LOthers: Integer:= 0;
    for var LRow: string in LRows do
    begin
      var LParts: TArray<string>:= LRow.Split([':']);
      var LKey: string:= LParts[0] + ':' + LParts[1] + ':' + LParts[2];
      if LFactMade.ContainsKey(LKey) then
      begin
        Assert.AreEqual('lsp', LParts[3], 'a finding only the type facts make carries via lsp: ' + LRow);
        Inc(LTagged);
      end
      else
      begin
        Assert.AreEqual('', LParts[3], 'a finding the facts do not make carries no via: ' + LRow);
        Inc(LOthers);
      end;
    end;
    Assert.AreEqual(Integer(LFactMade.Count), LTagged, 'every fact-made finding is reported and tagged');
    Assert.IsTrue(LOthers > 0, 'control: the run has findings the facts do not make (DESIGN.md R3: confirm on the first run)');
  finally
    LFactMade.Free;
  end;
end;

procedure TDLV240DlOnlyRulesTest.T4_CensusSaysFactsNotRead;
begin
  var LMixed: string:= RunNotices(['lint-all', '--db', FDb]);
  Assert.Contains(LMixed, '"mode": "dl+lsp"', 'the run read type facts: mode dl+lsp; ' + LMixed);
  var LDl: string:= RunNotices(['lint-all', '--db', FDb, '--dl-only']);
  Assert.Contains(LDl, '"mode": "dl"', '--dl-only: mode dl; ' + LDl);
  Assert.Contains(LDl, Format('"facts_not_used": %d', [ALL_FACT_LINES]), '--dl-only: the facts it left unread; ' + LDl);
  var LErr: string:= TDLEngine.Run(['lint-all', '--db', FDb, '--dl-only', '--config', TPath.Combine(FDir, 'empty.json')], FDir).StdErr;
  Assert.Contains(LErr, BANNER_FACTS_OFF, 'the banner says so; ' + LErr);
  var LErrMixed: string:= TDLEngine.Run(['lint-all', '--db', FDb, '--config', TPath.Combine(FDir, 'empty.json')], FDir).StdErr;
  Assert.IsFalse(LErrMixed.Contains(BANNER_FACTS_OFF), 'control: not said when the facts are read; ' + LErrMixed);
end;

procedure TDLV240DlOnlyRulesTest.T5_BaselineModeCountsFacts;
begin
  var LCfg: string:= TPath.Combine(FDir, 'empty.json');
  var LMixBase: string:= TPath.Combine(FDir, 'mix-base.json');
  var LDlBase: string:= TPath.Combine(FDir, 'dl-base.json');
  TDLEngine.Run(['lint-all', '--db', FDb, '--config', LCfg, '--write-baseline', LMixBase], FDir);
  Assert.Contains(TFile.ReadAllText(LMixBase), '"mode": "dl+lsp"', 'a baseline that read type facts records dl+lsp');
  var LRefused: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', FDb, '--config', LCfg, '--dl-only', '--baseline', LMixBase], FDir);
  Assert.AreEqual(EXIT_REFUSED, LRefused.ExitCode, 'a facts baseline against a --dl-only run is refused; ' + LRefused.StdErr);
  TDLEngine.Run(['lint-all', '--db', FDb, '--config', LCfg, '--dl-only', '--write-baseline', LDlBase], FDir);
  var LSame: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', FDb, '--config', LCfg, '--dl-only', '--baseline', LDlBase], FDir);
  Assert.AreEqual(0, LSame.ExitCode, 'positive control: --dl-only against a --dl-only baseline; ' + LSame.StdErr);
end;

procedure TDLV240DlOnlyRulesTest.T6_ChokePointsInProcess;
begin
  { a copy: the in-process cache keeps its sidecar open, and T2 / T7 move the fixture's own sidecar away }
  var LCopyDir: string:= TPath.Combine(FDir, 't6\_D-RAG');
  TDirectory.CreateDirectory(LCopyDir);
  var LDb: string:= TPath.Combine(LCopyDir, ExtractFileName(FDb));
  TFile.Copy(FDb, LDb, True);
  TFile.Copy(Sidecar, TPath.Combine(LCopyDir, ExtractFileName(Sidecar)), True);
  SetDlOnlyEdges(False);  { an in-process --dl-only verb of an earlier test leaves the flag set until the next parse }
  Assert.IsNotNull(TypedFactsFor(LDb), 'positive control: the sidecar is read');
  SetDlOnlyEdges(True);
  try
    Assert.IsNull(TypedFactsFor(LDb), '--dl-only: TypedFactsFor answers no facts');
  finally
    SetDlOnlyEdges(False);
  end;
  Assert.IsNotNull(TypedFactsFor(LDb), 'off again: the sidecar is read again (the gate is not cached)');
end;

{ The findings_map.csv of one ask findings-map --target project run; the child lint-all is the engine exe. }
function TDLV240DlOnlyRulesTest.MapCsv(const pOutRoot: string; const pExtra: array of string): string;
begin
  var LArgs: TArray<string>:= ['ask', 'findings-map', '--target', 'project', '--db', FDb, '--plain', '--out-root', pOutRoot];
  for var LA: string in pExtra do
  begin
    LArgs:= LArgs + [LA];
  end;
  TDLEngine.SetEngineHome(TDLPaths.EngineExe);  { the child is ParamStr(0) lint-all: it must be drag-lint, not the tester }
  try
    var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
    Assert.AreEqual(0, R.ExitCode, 'ask findings-map answered; ' + R.StdOut + R.StdErr);
  finally
    TDLEngine.SetEngineHome('');
  end;
  var LFiles: TArray<string>:= TDirectory.GetFiles(pOutRoot, MAP_CSV, TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(LFiles)), 'one ' + MAP_CSV + ' under ' + pOutRoot);
  Result:= TFile.ReadAllText(LFiles[0]);
end;

procedure TDLV240DlOnlyRulesTest.T7_FindingsMapDlOnly;
begin
  var LMixed: string:= MapCsv(TPath.Combine(FDir, 'map-mixed'), []);
  var LAway: string:= Sidecar + '.away';
  var LBare: string;
  TFile.Move(Sidecar, LAway);
  try
    LBare:= MapCsv(TPath.Combine(FDir, 'map-bare'), []);
  finally
    TFile.Move(LAway, Sidecar);
  end;
  Assert.AreNotEqual(LBare, LMixed, 'positive control: the facts change the findings map');
  Assert.AreEqual(LBare, MapCsv(TPath.Combine(FDir, 'map-dlonly'), ['--dl-only']), 'ask findings-map --dl-only = the map without facts');
end;

procedure TDLV240DlOnlyRulesTest.T8_FindingsMapSkipsEdgesRow;
begin
  var LRoot: string:= TPath.Combine(FDir, 'map-edges');
  Assert.IsNotEmpty(MapCsv(LRoot, []), 'the map was drawn');
  Assert.Contains(RunNotices(['lint-all', '--db', FDb]), '"' + EDGES_RULE + '"', 'premise: the run carries the note row (2.4: in --notices-file)');
  Assert.IsFalse(RunRaw(['lint-all', '--db', FDb]).Contains('"' + EDGES_RULE + '"'), '2.4: the note row is not in the --json findings array');
  var LDots: TArray<string>:= TDirectory.GetFiles(LRoot, MAP_DOT, TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(LDots)), 'one ' + MAP_DOT);
  Assert.IsFalse(TFile.ReadAllText(LDots[0]).Contains(OUTSIDE_TEXT), 'the lint-edges note row is not a finding outside the index');
  Assert.Contains(TFile.ReadAllText(TPath.Combine(ExtractFilePath(LDots[0]), MAP_META)), OUTSIDE_NONE,
    'meta: no finding counted outside the index');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240DlOnlyRulesTest);

end.
