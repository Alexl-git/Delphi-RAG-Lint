unit DLT.V220lsps5.TypedRules;

/// <summary>2.2 slice S5: enum-ord-out-of-domain and param-type-mismatch (new, OFF), and format-specifier-type-mismatch /
/// float-equality-comparison / interface-object-mixing at the operands the index cannot type, on tests\fixtures\v220\lsps5 with a typefacts
/// sidecar written by the test.</summary>
/// <remarks>A fixture line that must report ends with "FIRE rule"; "(plain)" says it reports without any fact. NOFACT / STALE lines get no
/// row / a row with a wrong file hash. The findings of the five rules in a run must be exactly the marked lines. Category v220lsps5.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rules at typed sites, the pure helpers and the site class.</summary>
  [TestFixture]
  [Category('v220lsps5')]
  TDLV220TypedRules2Test = class
  strict private
    FDir : string;
    FDb  : string;
    function Findings(const pWork: string; const pArgs: array of string): TArray<string>;
    function Marked(pPlainOnly: Boolean): TArray<string>;
  public
    /// <summary>Copies the fixture, seeds its repository (an enumeration column), indexes it and writes the sidecar.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all reports exactly the marked lines: positive, negative, no-fact and stale cases together.</summary>
    [Test] procedure LintAllMarkedLinesOnly;
    /// <summary>lint on the file reports the same lines.</summary>
    [Test] procedure LintFileMarkedLinesOnly;
    /// <summary>Without a sidecar only the (plain) lines report: a typed rule is silent without a fact.</summary>
    [Test] procedure NoSidecarOnlyPlainLines;
    /// <summary>The two new rules are OFF by default (positive control: the first test enables them).</summary>
    [Test] procedure NewRulesOffByDefault;
    /// <summary>typefacts --sites rules lists the sites of CollectTypedSites2, and the Format / operand / Ord / ParamByName ones are among them.</summary>
    [Test] procedure RulesSiteClass;
    /// <summary>The coverage line counts the stale rows and the sites without a fact.</summary>
    [Test] procedure CoverageLineCountsStaleAndMissing;
    /// <summary>FormatSpecRejects: the pairs that raise EConvertError, and the unknown kinds that never do.</summary>
    [Test] procedure FormatSpecTable;
    /// <summary>ParamNarrowing: a float or a wider integer into a narrower accessor, and nothing else.</summary>
    [Test] procedure ParamNarrowingTable;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore,
  DRagLint.V220.TypedRules2,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Process,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v220\lsps5';
  F_UNIT = 'Typed.pas';
  F_FILES: array[0..3] of string = ('Typed.pas', 'P.dpr', 'P.dproj', 'db.ddl');
  REPO_NAME = 'P.dlrepo';
  MARK = '// FIRE ';
  PLAIN = ' (plain)';
  // positive-control: enum-ord-out-of-domain
  // positive-control: param-type-mismatch
  RULES: array[0..4] of string = ('enum-ord-out-of-domain', 'param-type-mismatch', 'format-specifier-type-mismatch', 'float-equality-comparison',
    'interface-object-mixing');
  ENABLE = 'enum-ord-out-of-domain,param-type-mismatch,interface-object-mixing';
  MIN_MARKED = 10;
  NAME_TYPES: array[0..9] of string = ('AsFloat=Double', 'D=Double', 'AsInteger=Integer', 'I=Integer', 'AsString=string', 'L=Int64', 'Now=TDateTime', 'St=TLotState',
    'Ok=TOtherKind', 'Obj=TPlain');

{ The type DelphiLSP would answer for a name of the fixture. }
function TypeOfName(const pName: string): string;
begin
  Result:= 'TObject';
  for var LPair: string in NAME_TYPES do
    if SameText(LPair.Split(['='])[0], pName) then Result:= LPair.Split(['='])[1];
end;

{ One fact per site of CollectTypedSites2, as DelphiLSP would answer it, unless the line says otherwise. }
procedure WriteFacts(const pDb: string);
begin
  var LUnit: string:= TPath.Combine(ExtractFilePath(ExtractFilePath(pDb).TrimRight(['\'])), F_UNIT);
  var LLines: TArray<string>:= TFile.ReadAllLines(LUnit);
  var LStore: TTypeFactsStore:= TTypeFactsStore.Create(TypeFactsPathFor(pDb));
  try
    for var LSite: TTypedSite2 in CollectTypedSites2(LUnit) do
    begin
      var LText: string:= LLines[LSite.Line - 1].TrimRight;
      if LText.EndsWith('NOFACT') then Continue;
      var LFact: TTypeFact:= Default(TTypeFact);
      LFact.FilePath:= LUnit;
      LFact.FileHash:= if LText.EndsWith('STALE') then 'stale' else FileContentHash(LUnit);
      LFact.Line:= LSite.Line;
      LFact.Col:= LSite.Col;
      LFact.Name:= LSite.Name;
      LFact.Outcome:= tfoAnswered;
      LFact.DeclKind:= 'property';
      LFact.MemberName:= LSite.Name;
      LFact.LspTypeText:= TypeOfName(LSite.Name);
      LFact.Signature:= 'property ' + LSite.Name + ': ' + LFact.LspTypeText;
      LStore.Put(LFact);
    end;
  finally
    LStore.Free;
  end;
end;

{ The enumeration column of the fixture: LOTS.STATUSCODE holds TLotState (0, 1, 2). }
procedure SeedEnum(const pRepo: string);
begin
  var LConn: TFDConnection:= TFDConnection.Create(nil);
  try
    LConn.DriverName:= 'SQLite';
    LConn.Params.Database:= pRepo;
    LConn.Open;
    LConn.ExecSQL('UPDATE DL_FIELDS_INFO SET ISENUM = 1, ENUMTYPE = ''TLotState'' WHERE TABLE_NAME = ''LOTS'' AND FIELD_NAME = ''STATUSCODE''');
    for var LValue: Integer:= 0 to 2 do
      LConn.ExecSQL(Format('INSERT INTO DL_ENUMVALUES (ENUMTYPE, EORDER, NAME, ESTRING, EVALUE) VALUES (''TLotState'', %d, ''v%d'', ''%d'', %d)',
        [LValue, LValue, LValue, LValue]));
    LConn.Close;
  finally
    LConn.Free;
  end;
end;

procedure TDLV220TypedRules2Test.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220lsps5');
  for var LName: string in F_FILES do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  var LRepo: string:= TPath.Combine(FDir, REPO_NAME);
  var R: TDLRunResult:= TDLEngine.Run(['repo', 'init', '--repo', LRepo], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo init: ' + R.StdOut + R.StdErr);
  R:= TDLEngine.Run(['repo', 'seed-fb', '--ddl', TPath.Combine(FDir, 'db.ddl'), '--repo', LRepo, '--apply'], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo seed-fb: ' + R.StdOut + R.StdErr);
  SeedEnum(LRepo);
  TFile.WriteAllText(TPath.Combine(FDir, '_D-RAG\drag-lint-project.json'), '{"fieldRepository": "' + REPO_NAME + '"}', TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, '_D-RAG\P.sqlite');
  R:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
  WriteFacts(FDb);
end;

procedure TDLV220TypedRules2Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The findings of the five rules as 'file:line:rule'. }
function TDLV220TypedRules2Test.Findings(const pWork: string; const pArgs: array of string): TArray<string>;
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
      for var LWanted: string in RULES do
        if LRule = LWanted then
          Result:= Result + [Format('%s:%d:%s', [ExtractFileName(LItem.GetValue<string>('file_path')), LItem.GetValue<Integer>('start_line'), LRule])];
    end;
  finally
    LRoot.Free;
  end;
end;

{ The lines the fixture marks, one entry per rule. }
function TDLV220TypedRules2Test.Marked(pPlainOnly: Boolean): TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, F_UNIT));
  for var I: Integer:= 0 to High(LLines) do
  begin
    var P: Integer:= LLines[I].IndexOf(MARK);
    if P < 0 then Continue;
    var LRule: string:= LLines[I].Substring(P + Length(MARK)).Trim;
    var LIsPlain: Boolean:= LRule.EndsWith(PLAIN);
    if LIsPlain then LRule:= LRule.Substring(0, LRule.Length - Length(PLAIN));
    if (not pPlainOnly) or LIsPlain then Result:= Result + [Format('%s:%d:%s', [F_UNIT, I + 1, LRule])];
  end;
end;

function Sorted(const pLines: TArray<string>): string;
begin
  var LCopy: TArray<string>:= Copy(pLines);
  TArray.Sort<string>(LCopy);
  Result:= string.Join(' ', LCopy);
end;

procedure TDLV220TypedRules2Test.LintAllMarkedLinesOnly;
begin
  Assert.IsTrue(Length(Marked(False)) >= MIN_MARKED, 'the fixture marks lines');
  Assert.AreEqual(Sorted(Marked(False)), Sorted(Findings(FDir, ['lint-all', '--db', FDb, '--enable', ENABLE])));
end;

procedure TDLV220TypedRules2Test.LintFileMarkedLinesOnly;
begin
  Assert.AreEqual(Sorted(Marked(False)), Sorted(Findings(FDir, ['lint', TPath.Combine(FDir, F_UNIT), '--db', FDb, '--enable', ENABLE])));
end;

procedure TDLV220TypedRules2Test.NoSidecarOnlyPlainLines;
begin
  var LDir: string:= TPath.Combine(FDir, 'nofacts');
  TDirectory.CreateDirectory(TPath.Combine(LDir, '_D-RAG'));
  for var LName: string in [F_UNIT, 'P.dpr', 'P.dproj', 'db.ddl', REPO_NAME, '_D-RAG\drag-lint-project.json'] do
    TFile.Copy(TPath.Combine(FDir, LName), TPath.Combine(LDir, LName), True);
  var LDb: string:= TPath.Combine(LDir, '_D-RAG\P.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(LDir, 'P.dproj'), '--db', LDb], LDir);
  Assert.IsFalse(TFile.Exists(TypeFactsPathFor(LDb)), 'no sidecar here');
  Assert.AreEqual(Sorted(Marked(True)), Sorted(Findings(LDir, ['lint-all', '--db', LDb, '--enable', ENABLE])));
end;

procedure TDLV220TypedRules2Test.NewRulesOffByDefault;
begin
  for var LLine: string in Findings(FDir, ['lint-all', '--db', FDb]) do
    Assert.IsFalse(LLine.EndsWith(RULES[0]) or LLine.EndsWith(RULES[1]), 'OFF by default: ' + LLine);
end;

procedure TDLV220TypedRules2Test.RulesSiteClass;
begin
  var R: TDLRunResult:= TDLEngine.Run(['typefacts', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb, '--sites', 'rules', '--dry-run'], FDir);
  Assert.AreEqual(0, R.ExitCode, R.StdOut + R.StdErr);
  var LListed: Integer:= TRegEx.Matches(R.StdOut, '^.*typed\.pas\(\d+,\d+\) \w+', [roMultiLine, roIgnoreCase]).Count;
  var LExpected: Integer:= Length(CollectTypedSites2(TPath.Combine(FDir, F_UNIT)));
  Assert.IsTrue(LListed >= LExpected, 'every site of CollectTypedSites2 is listed (the run also lists the sites of the other typed rules, merged in 2.2 LSPS6): ' + R.StdOut);
  var LKinds: set of TTypedSite2Kind:= [];
  for var LSite: TTypedSite2 in CollectTypedSites2(TPath.Combine(FDir, F_UNIT)) do Include(LKinds, LSite.Kind);
  Assert.IsTrue(LKinds = [ts2Operand, ts2FormatArg, ts2OrdArg, ts2ParamValue, ts2AliasSource], 'every site class occurs in the fixture');
end;

procedure TDLV220TypedRules2Test.CoverageLineCountsStaleAndMissing;
begin
  var R: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', FDb, '--enable', ENABLE, '--json', '--config', TPath.Combine(FDir, 'empty.json'), '--output',
    TPath.Combine(FDir, 'cov.json')], FDir);
  var LMatch: TMatch:= TRegEx.Match(R.StdErr, 'typed rules: (\d+) facts, (\d+) stale, (\d+) sites without a fact');
  Assert.IsTrue(LMatch.Success, 'the coverage line: ' + R.StdErr);
  Assert.IsTrue(StrToInt(LMatch.Groups[1].Value) > 0, 'facts were used');
  Assert.IsTrue(StrToInt(LMatch.Groups[2].Value) > 0, 'stale rows were met');
  Assert.IsTrue(StrToInt(LMatch.Groups[3].Value) > 0, 'sites without a fact were met');
end;

procedure TDLV220TypedRules2Test.FormatSpecTable;
begin
  Assert.IsTrue(FormatSpecRejects('Double', 'd'), 'float into %d');
  Assert.IsTrue(FormatSpecRejects('string', 'D'), 'string into %D');
  Assert.IsTrue(FormatSpecRejects('Integer', 'f'), 'integer into %f');
  Assert.IsTrue(FormatSpecRejects('Int64', 's'), 'integer into %s');
  Assert.IsFalse(FormatSpecRejects('Double', 'f'), 'float into %f');
  Assert.IsFalse(FormatSpecRejects('Integer', 'x'), 'integer into %x');
  Assert.IsFalse(FormatSpecRejects('string', 's'), 'string into %s');
  Assert.IsFalse(FormatSpecRejects('TFoo', 'd'), 'unknown kind never rejected');
  Assert.IsFalse(FormatSpecRejects('System.Double', 'f'), 'unit prefix ignored');
end;

procedure TDLV220TypedRules2Test.ParamNarrowingTable;
begin
  Assert.AreNotEqual('', ParamNarrowing('AsInteger', 'Double'), 'float into AsInteger');
  Assert.AreNotEqual('', ParamNarrowing('AsInteger', 'Int64'), 'Int64 into AsInteger');
  Assert.AreNotEqual('', ParamNarrowing('AsSmallInt', 'Integer'), 'Integer into AsSmallInt');
  Assert.AreEqual('', ParamNarrowing('AsLargeInt', 'Int64'), 'Int64 into AsLargeInt');
  Assert.AreEqual('', ParamNarrowing('AsInteger', 'Integer'), 'Integer into AsInteger');
  Assert.AreEqual('', ParamNarrowing('AsString', 'Double'), 'AsString is not narrowing');
  Assert.AreEqual('', ParamNarrowing('AsInteger', 'TFoo'), 'unknown kind');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220TypedRules2Test);

end.
