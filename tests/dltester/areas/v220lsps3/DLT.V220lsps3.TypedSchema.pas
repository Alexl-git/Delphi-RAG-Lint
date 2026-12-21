unit DLT.V220lsps3.TypedSchema;

/// <summary>2.2 slice S3: schema-type-mismatch (widened), schema-precision-loss and nullable-read-as-value at the sites that need a
/// DelphiLSP fact (a FieldByName in a multi-target `with`, a variable that holds a field), on tests\fixtures\v220\lsps3 with a
/// typefacts sidecar written by the test.</summary>
/// <remarks>A fixture line that must report ends with "FIRE rule[,rule]"; NOFACT / STALE / WRONGTYPE lines get no row, a row with a
/// wrong file hash, or a fact of the wrong type. The findings of a run must be exactly the marked lines. The engine runs in-process.
/// Category v220lsps3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The reader, the three rules at typed sites, the coverage line and the rules site class.</summary>
  [TestFixture]
  [Category('v220lsps3')]
  TDLV220TypedSchemaTest = class
  strict private
    FDir : string;
    FDb  : string;
    FRepo: string;
    function RunIn(const pWork: string; const pArgs: array of string): TArray<string>;
    function Run(const pArgs: array of string): TArray<string>;
    function PlainMarked: TArray<string>;
    function Marked: TArray<string>;
    function ErrIn(const pWork: string; const pArgs: array of string): string;
  public
    /// <summary>Copies the fixture, seeds its repository, indexes it and writes the sidecar.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports exactly the marked lines (positive, negative, no-fact and stale-fact cases together).</summary>
    [Test] procedure LintAllMarkedLinesOnly;
    /// <summary>lint &lt;file&gt; reports the same lines.</summary>
    [Test] procedure LintFileMarkedLinesOnly;
    /// <summary>nullable-read-as-value is OFF by default (positive control: --enable turns it on).</summary>
    [Test] procedure NullableOffByDefault;
    /// <summary>The coverage line is asserted by its exact text: facts used, stale, sites without a fact.</summary>
    [Test] procedure CoverageLineExactText;
    /// <summary>No sidecar: the typed sites are silent, the line says so, the plain sites still report.</summary>
    [Test] procedure NoSidecarLine;
    /// <summary>A fact written under other settings, or by another DelphiLSP, is stale.</summary>
    [Test] procedure SettingsAndLspIdentityStale;
    /// <summary>A changed declaration file makes the fact stale.</summary>
    [Test] procedure DeclarationHashStale;
    /// <summary>typefacts --sites rules --dry-run lists the typed sites and no others.</summary>
    [Test] procedure RulesSiteClass;
    /// <summary>The schema banner is said once per run, not once per process.</summary>
    [Test] procedure BannerOncePerRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DRagLint.V220.TypedFacts,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Process,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v220\lsps3';
  F_UNIT = 'Typed.pas';
  F_FILES: array[0..3] of string = ('Typed.pas', 'P.dpr', 'P.dproj', 'db.ddl');
  REPO_NAME = 'P.dlrepo';
  MARK = '// FIRE ';
  RULE_TYPE = 'schema-type-mismatch';
  RULE_PRECISION = 'schema-precision-loss';
  // positive-control: nullable-read-as-value
  RULE_NULLABLE = 'nullable-read-as-value';
  TYPED_RULES: array[0..2] of string = (RULE_TYPE, RULE_PRECISION, RULE_NULLABLE);
  COVERAGE_ALL = 'typed rules: 17 facts, 1 stale, 2 sites without a fact';
  COVERAGE_NONE = 'typed rules: no facts (DelphiLSP not run)';
  COVERAGE_ALL_STALE = 'typed rules: 0 facts, 18 stale, 2 sites without a fact';
  EXPECTED_TYPED_SITES = 20;
  MIN_MARKED = 13;
  MIN_PLAIN_MARKED = 3;
  NO_SUCH_LINE = 9;

{ One fact per typed site of the fixture, as DelphiLSP would answer it, unless the line says otherwise. }
procedure WriteFacts(const pDb: string; pFlags: Boolean);
begin
  var LUnit: string:= TPath.Combine(ExtractFilePath(ExtractFilePath(pDb).TrimRight(['\'])), F_UNIT);
  var LLines: TArray<string>:= TFile.ReadAllLines(LUnit);
  var LSites: TArray<TTypedSite>:= CollectTypedSites(LUnit);
  var LStore: TTypeFactsStore:= TTypeFactsStore.Create(TypeFactsPathFor(pDb));
  try
    for var LSite: TTypedSite in LSites do
    begin
      var LText: string:= LLines[LSite.Line - 1];
      if pFlags and LText.TrimRight.EndsWith('NOFACT') then Continue;
      var LFact: TTypeFact:= Default(TTypeFact);
      LFact.FilePath:= LUnit;
      LFact.FileHash:= if pFlags and LText.TrimRight.EndsWith('STALE') then 'stale' else FileContentHash(LUnit);
      LFact.Line:= LSite.Line;
      LFact.Col:= LSite.Col;
      LFact.Name:= LSite.Name;
      LFact.Outcome:= tfoAnswered;
      if LSite.Kind = tskWithCall then
      begin
        LFact.Signature:= 'function TDataSet.FieldByName(const FieldName: string): TField';
        LFact.DeclKind:= 'function';
        LFact.OwnerQName:= 'TDataSet';
        LFact.MemberName:= 'FieldByName';
        LFact.LspTypeText:= 'TField';
      end
      else
      begin
        LFact.DeclKind:= 'var';
        LFact.MemberName:= LSite.Name;
        LFact.LspTypeText:= if pFlags and LText.TrimRight.EndsWith('WRONGTYPE') then 'TStringList' else 'TField';
        LFact.Signature:= 'var ' + LSite.Name + ': ' + LFact.LspTypeText;
      end;
      LStore.Put(LFact);
    end;
  finally
    LStore.Free;
  end;
end;

procedure TDLV220TypedSchemaTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220lsps3');
  for var LName: string in F_FILES do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  FRepo:= TPath.Combine(FDir, REPO_NAME);
  var R: TDLRunResult:= TDLEngine.Run(['repo', 'init', '--repo', FRepo], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo init: ' + R.StdOut + R.StdErr);
  R:= TDLEngine.Run(['repo', 'seed-fb', '--ddl', TPath.Combine(FDir, 'db.ddl'), '--repo', FRepo, '--apply'], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo seed-fb: ' + R.StdOut + R.StdErr);
  TFile.WriteAllText(TPath.Combine(FDir, '_D-RAG\drag-lint-project.json'), '{"fieldRepository": "' + REPO_NAME + '"}', TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, '_D-RAG\P.sqlite');
  R:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
  WriteFacts(FDb, True);
end;

procedure TDLV220TypedSchemaTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The findings of the three typed rules as 'file:line:rule'. }
function TDLV220TypedSchemaTest.RunIn(const pWork: string; const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  LArgs:= LArgs + ['--json', '--config', TPath.Combine(FDir, 'empty.json')];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, pWork);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsNotNull(LRoot, 'no JSON (exit ' + R.ExitCode.ToString + '); stderr: ' + R.StdErr);
    var LItems: TJSONArray:= if LRoot is TJSONArray then TJSONArray(LRoot) else LRoot.GetValue<TJSONArray>('findings');
    for var LItem: TJSONValue in LItems do
    begin
      var LRule: string:= LItem.GetValue<string>('rule');
      for var LWanted: string in TYPED_RULES do
        if LRule = LWanted then
          Result:= Result + [Format('%s:%d:%s', [ExtractFileName(LItem.GetValue<string>('file_path')), LItem.GetValue<Integer>('start_line'), LRule])];
    end;
  finally
    LRoot.Free;
  end;
end;

function TDLV220TypedSchemaTest.Run(const pArgs: array of string): TArray<string>;
begin
  Result:= RunIn(FDir, pArgs);
end;

function TDLV220TypedSchemaTest.ErrIn(const pWork: string; const pArgs: array of string): string;
begin
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  LArgs:= LArgs + ['--json', '--config', TPath.Combine(FDir, 'empty.json'), '--output', TPath.Combine(pWork, 'out.json')];
  Result:= TDLEngine.Run(LArgs, pWork).StdErr;
end;
{ The lines the fixture marks, one entry per rule. }
function TDLV220TypedSchemaTest.Marked: TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, F_UNIT));
  for var I: Integer:= 0 to High(LLines) do
  begin
    var P: Integer:= LLines[I].IndexOf(MARK);
    if P < 0 then Continue;
    for var LRule: string in LLines[I].Substring(P + Length(MARK)).Trim.Split([',']) do
      Result:= Result + [Format('%s:%d:%s', [F_UNIT, I + 1, LRule.Trim])];
  end;
end;

{ The marked lines of the procedure Plain: the sites that need no fact. }
function TDLV220TypedSchemaTest.PlainMarked: TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, F_UNIT));
  var LFrom: Integer:= 0;
  var LTo: Integer:= High(LLines);
  for var I: Integer:= 0 to High(LLines) do
  begin
    if LLines[I].StartsWith('procedure Plain;') then LFrom:= I + 1;
    if LLines[I].StartsWith('procedure Guarded;') then LTo:= I + 1;
  end;
  for var LMark: string in Marked do
  begin
    var LNo: Integer:= StrToInt(LMark.Split([':'])[1]);
    if (LNo > LFrom) and (LNo < LTo) then Result:= Result + [LMark];
  end;
end;
function Sorted(const pLines: TArray<string>): string;
begin
  var LCopy: TArray<string>:= Copy(pLines);
  TArray.Sort<string>(LCopy);
  Result:= string.Join(' ', LCopy);
end;

procedure TDLV220TypedSchemaTest.LintAllMarkedLinesOnly;
begin
  Assert.IsTrue(Length(Marked) >= MIN_MARKED, 'the fixture marks lines');
  Assert.AreEqual(Sorted(Marked), Sorted(Run(['lint-all', '--db', FDb, '--enable', RULE_PRECISION + ',' + RULE_NULLABLE])));
end;

procedure TDLV220TypedSchemaTest.LintFileMarkedLinesOnly;
begin
  Assert.AreEqual(Sorted(Marked), Sorted(Run(['lint', TPath.Combine(FDir, F_UNIT), '--db', FDb, '--enable', RULE_PRECISION + ',' + RULE_NULLABLE])));
end;

procedure TDLV220TypedSchemaTest.NullableOffByDefault;
begin
  for var LLine: string in Run(['lint-all', '--db', FDb]) do
    Assert.IsFalse(LLine.EndsWith(RULE_NULLABLE) or LLine.EndsWith(RULE_PRECISION), 'OFF by default: ' + LLine);
end;

procedure TDLV220TypedSchemaTest.CoverageLineExactText;
begin
  var LErr: string:= ErrIn(FDir, ['lint-all', '--db', FDb, '--enable', RULE_PRECISION + ',' + RULE_NULLABLE]);
  Assert.IsTrue(LErr.Contains(COVERAGE_ALL), 'exact coverage text: ' + LErr);
end;

procedure TDLV220TypedSchemaTest.NoSidecarLine;
begin
  var LDir: string:= TPath.Combine(FDir, 'nofacts');
  TDirectory.CreateDirectory(TPath.Combine(LDir, '_D-RAG'));
  for var LName: string in ['Typed.pas', 'P.dpr', 'P.dproj', 'db.ddl', REPO_NAME, '_D-RAG\drag-lint-project.json'] do
    TFile.Copy(TPath.Combine(FDir, LName), TPath.Combine(LDir, LName), True);
  var LDb: string:= TPath.Combine(LDir, '_D-RAG\P.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(LDir, 'P.dproj'), '--db', LDb], LDir);
  var LEnable: string:= RULE_PRECISION + ',' + RULE_NULLABLE;
  Assert.IsTrue(ErrIn(LDir, ['lint-all', '--db', LDb, '--enable', LEnable]).Contains(COVERAGE_NONE), 'no sidecar says so');
  { the plain sites need no fact (positive control); the typed ones are silent }
  Assert.AreEqual(Sorted(PlainMarked), Sorted(RunIn(LDir, ['lint-all', '--db', LDb, '--enable', LEnable])));
  Assert.IsTrue(Length(PlainMarked) >= MIN_PLAIN_MARKED, 'the plain procedure marks lines');
end;

procedure TDLV220TypedSchemaTest.SettingsAndLspIdentityStale;
begin
  var LCfg: string:= TPath.Combine(FDir, 'x.delphilsp.json');
  TFile.WriteAllText(LCfg, '{"settings":{"project":"other"}}', TEncoding.ASCII);
  var LStore: TTypeFactsStore:= TTypeFactsStore.Create(TypeFactsPathFor(FDb));
  try
    LStore.SetMeta('config_path', LCfg);
    LStore.SetMeta('lsp_exe', TDLPaths.EngineExe);
  finally
    LStore.Free;
  end;
  try
    { the facts carry no settings hash and no DelphiLSP identity: both differ from the recorded files }
    var LEnable: string:= RULE_PRECISION + ',' + RULE_NULLABLE;
    var LErr: string:= ErrIn(FDir, ['lint-all', '--db', FDb, '--enable', LEnable]);
    Assert.IsTrue(LErr.Contains(COVERAGE_ALL_STALE), 'settings and DelphiLSP identity: ' + LErr);
    Assert.AreEqual(Sorted(PlainMarked), Sorted(Run(['lint-all', '--db', FDb, '--enable', LEnable])), 'stale facts: typed sites silent');
  finally
    LStore:= TTypeFactsStore.Create(TypeFactsPathFor(FDb));
    try
      LStore.SetMeta('config_path', '');
      LStore.SetMeta('lsp_exe', '');
    finally
      LStore.Free;
    end;
  end;
end;

procedure TDLV220TypedSchemaTest.DeclarationHashStale;
begin
  var LDecl: string:= TPath.Combine(FDir, 'Decl.pas');
  var LUnit: string:= TPath.Combine(FDir, F_UNIT);
  var LSide: string:= TPath.Combine(FDir, 'decl.typefacts.sqlite');
  TFile.WriteAllText(LDecl, 'unit Decl; interface implementation end.', TEncoding.ASCII);
  var LStore: TTypeFactsStore:= TTypeFactsStore.Create(LSide);
  try
    var LFact: TTypeFact:= Default(TTypeFact);
    LFact.FilePath:= LUnit;
    LFact.FileHash:= FileContentHash(LUnit);
    LFact.Line:= 1;
    LFact.Col:= 1;
    LFact.Outcome:= tfoAnswered;
    LFact.DeclPath:= LDecl;
    LFact.DeclHash:= FileContentHash(LDecl);
    LStore.Put(LFact);
    LFact.Col:= 2;
    LFact.Outcome:= tfoError;
    LStore.Put(LFact);
  finally
    LStore.Free;
  end;
  var LOut: TTypeFact;
  var LReader: TTypedFacts:= TTypedFacts.Create(LSide);
  try
    Assert.IsTrue(LReader.Lookup(LUnit, 1, 1, LOut) = tlFound, 'unchanged files: valid');
    Assert.IsTrue(LReader.Lookup(LUnit, 1, 2, LOut) = tlNone, 'a failed question is never a fact');
    Assert.IsTrue(LReader.Lookup(LUnit, NO_SUCH_LINE, NO_SUCH_LINE, LOut) = tlNone, 'no row');
  finally
    LReader.Free;
  end;
  TFile.WriteAllText(LDecl, 'unit Decl; interface type TX = class end; implementation end.', TEncoding.ASCII);
  LReader:= TTypedFacts.Create(LSide);
  try
    Assert.IsTrue(LReader.Lookup(LUnit, 1, 1, LOut) = tlStale, 'the declaration file changed: stale');
  finally
    LReader.Free;
  end;
end;
procedure TDLV220TypedSchemaTest.RulesSiteClass;
begin
  var R: TDLRunResult:= TDLEngine.Run(['typefacts', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb, '--sites', 'rules', '--dry-run'], FDir);
  Assert.AreEqual(0, R.ExitCode, R.StdOut + R.StdErr);
  var LCount: Integer:= TRegEx.Matches(R.StdOut, '^.*typed\.pas\(\d+,\d+\) \w+', [roMultiLine, roIgnoreCase]).Count;
  Assert.IsTrue(LCount >= EXPECTED_TYPED_SITES, 'every schema site is listed (the run also lists the sites of the other typed rules, merged in 2.2 LSPS6): ' + R.StdOut);
  Assert.IsTrue(R.StdOut.Contains('FieldByName'), 'with-body call listed');
end;

procedure TDLV220TypedSchemaTest.BannerOncePerRun;
begin
  var LArgs: TArray<string>:= ['lint-all', '--db', FDb, '--rule', RULE_PRECISION, '--json', '--config', TPath.Combine(FDir, 'empty.json'),
    '--output', TPath.Combine(FDir, 'b.json')];
  var LFirst: string:= TDLEngine.Run(LArgs, FDir).StdErr;
  var LSecond: string:= TDLEngine.Run(LArgs, FDir).StdErr;
  Assert.IsTrue(LFirst.Contains('schema facts '), 'the first run says it (positive control): ' + LFirst);
  Assert.IsTrue(LSecond.Contains('schema facts '), 'the second run in the same process says it again: ' + LSecond);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220TypedSchemaTest);

end.
