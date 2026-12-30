unit DLT.V314repoquery.Rules;

/// <summary>The rules of 2.14 about the keys and indexes a query uses, the stored code of events and the generated units, on
/// tests\fixtures\v314\repoqueries with a field repository read from its db.ddl.</summary>
/// <remarks>Every line of code that must report ends with "// FIRE", and the findings of a unit must be exactly those lines. A form has no
/// comments: there the test names the components. Category v314repoquery.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rules through the engine, and the reader of the queries alone.</summary>
  [TestFixture]
  [Category('v314repoquery')]
  TDLTV314RepoQueryTest = class
  strict private
    FDir: string;
    FBare: string;
    FAll: string;
    class function LintAll(const pDir: string; const pMore: TArray<string>): string; static;
    class function Build(const pName: string; pWithRepo: Boolean): string; static;
    procedure CheckUnit(const pRule, pUnit: string);
    procedure CheckForm(const pRule, pComponents: string);
    class function LintOne(const pDir, pUnit, pRule: string): string; static;
    class procedure Repo(const pDir: string; const pArguments: TArray<string>); static;
  public
    /// <summary>Builds the project once with and once without a field repository, and runs both rules on the first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>schema-join-not-on-key in code: other columns, a part of a key; silent on a key, on a unique key, between two details of one
    /// master, without a foreign key, for unknown tables and for a text the program completes.</summary>
    [Test] procedure JoinsInCode;
    /// <summary>schema-join-not-on-key in a form.</summary>
    [Test] procedure JoinsInForm;
    /// <summary>The message names the columns of the join, the key and what is missing.</summary>
    [Test] procedure JoinMessages;
    /// <summary>schema-search-without-index in code: WHERE of a SELECT, UPDATE and DELETE, ORDER BY of first rows; silent when any condition
    /// has an index, when none can serve it, and for unknown tables.</summary>
    [Test] procedure SearchesInCode;
    /// <summary>schema-search-without-index in a form.</summary>
    [Test] procedure SearchesInForm;
    /// <summary>The message names the table and the columns.</summary>
    [Test] procedure SearchMessages;
    /// <summary>A repository that was read before it held indexes says nothing about a missing one.</summary>
    [Test] procedure SilentWithoutIndexFacts;
    /// <summary>A row of DL_EXCEPTIONS for the rule and the table takes its queries out.</summary>
    [Test] procedure AcceptedTable;
    /// <summary>Without a field repository both rules are silent.</summary>
    [Test] procedure SilentWithoutRepository;
    /// <summary>The rules are off unless they are asked for.</summary>
    [Test] procedure DefaultsOfTheRules;
    /// <summary>lint on one unit gives the same lines as lint-all.</summary>
    [Test] procedure OneUnitAlone;
    /// <summary>repo-handler-drift: a handler with other code than the stored one, a generated region that is old and one changed by hand;
    /// silent for the same code by hand, for an event without stored code and after repo gen-handlers.</summary>
    [Test] procedure Handlers;
    /// <summary>repo-orm-unit-drift: a property less, one of another type, one without a column; silent on a fresh unit, on a type that also
    /// fits, for a table the repository does not have and for a unit without generated regions.</summary>
    [Test] procedure OrmUnits;
    /// <summary>MissingAssignments: the same assignments count in any order, under any condition and by any name of the field.</summary>
    [Test] procedure AssignmentsOfHandlers;
    /// <summary>SqlQueriesOf: tables, joins, searches and the certainty of a query.</summary>
    [Test] procedure QueryTexts;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DRagLint.V200.SqlShape,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.V314.HandlerCode,
  DRagLint.V314.SqlSearch,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  AREA = 'v314repoquery';
  FIXTURE = 'tests\fixtures\v314\repoqueries';
  MARK = '// FIRE';
  REPO_NAME = 'P.dlrepo';
  RULE_JOIN = 'schema-join-not-on-key';
  RULE_INDEX = 'schema-search-without-index';
  UNIT_JOINS = 'uJoins';
  UNIT_SEARCH = 'uSearch';
  UNIT_FORM = 'uLists';
  UNIT_EVENTS = 'uEvents';
  RULE_HANDLER = 'repo-handler-drift';
  RULE_ORM = 'repo-orm-unit-drift';
  ALL_RULES: array[0..3] of string = (RULE_JOIN, RULE_INDEX, RULE_HANDLER, RULE_ORM);
  ALL_UNITS: array[0..1] of string = (UNIT_JOINS, UNIT_SEARCH);
  SQL_SWITCH_OFF = 'UPDATE DL_INDICES SET INACTIVE = 1 WHERE INDEX_NAME = ''IX_ORDERS_CLOSED''';

procedure ExecuteOn(const pRepo: string; const pStatements: TArray<string>);
begin
  var LConn: TFDConnection:= TFDConnection.Create(nil);
  try
    LConn.DriverName:= 'SQLite';
    LConn.Params.Database:= pRepo;
    LConn.Open;
    for var LSql: string in pStatements do LConn.ExecSQL(LSql);
    LConn.Close;
  finally
    LConn.Free;
  end;
end;

{ The findings of one rule in one file as sorted 4-digit lines; pTexts gets their messages. }
function FindingLines(const pJson, pRule, pFile: string; out pTexts: string): string;
begin
  pTexts:= '';
  var LLines: TStringList:= TStringList.Create;
  var LDoc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsNotNull(LDoc, 'JSON expected, got: ' + pJson.Substring(0, 400));
    var LItems: TJSONArray:= if LDoc is TJSONArray then TJSONArray(LDoc) else LDoc.GetValue<TJSONArray>('findings');
    for var LItem: TJSONValue in LItems do
    begin
      if (LItem.GetValue<string>('rule') <> pRule) or not SameText(ExtractFileName(LItem.GetValue<string>('file_path')), pFile) then Continue;
      LLines.Add(Format('%.4d', [LItem.GetValue<Integer>('start_line')]));
      pTexts:= pTexts + LItem.GetValue<string>('message') + sLineBreak;  // dl:ok concat-in-loop@5100 -- a handful of findings
    end;
    LLines.Sort;
    Result:= string.Join(' ', LLines.ToStringArray);
  finally
    LDoc.Free;
    LLines.Free;
  end;
end;

function MarkedLines(const pUnit: string): string;
begin
  Result:= '';
  var LText: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(LText) do
  begin
    if LText[I].EndsWith(MARK) then Result:= Trim(Format('%s %.4d', [Result, I + 1]));
  end;
  Assert.IsTrue(Result <> '', pUnit + ' has marks');
end;

{ The component whose block a line of the form stands in. }
function ComponentAt(const pForm: TArray<string>; pLine: Integer): string;
begin
  Result:= '';
  for var I: Integer:= pLine - 1 downto 0 do
  begin
    if pForm[I].TrimLeft.StartsWith('object ') then Exit(pForm[I].Trim.Split([' ', ':'])[1]);
  end;
end;

class function TDLTV314RepoQueryTest.Build(const pName: string; pWithRepo: Boolean): string;
begin
  Result:= TDLWorkDir.New(pName);
  for var LFile: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do TFile.Copy(LFile, TPath.Combine(Result, ExtractFileName(LFile)));
  TDirectory.CreateDirectory(TPath.Combine(Result, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(Result, 'empty.json'), '{}', TEncoding.ASCII);
  if pWithRepo then
  begin
    var LRepo: string:= TPath.Combine(Result, REPO_NAME);
    var LRun: TDLRunResult:= TDLEngine.Run(['repo', 'init', '--repo', LRepo], Result);
    Assert.AreEqual(0, LRun.ExitCode, 'repo init: ' + LRun.StdOut + LRun.StdErr);
    LRun:= TDLEngine.Run(['repo', 'seed-fb', '--ddl', TPath.Combine(Result, 'db.ddl'), '--repo', LRepo, '--apply'], Result);
    Assert.AreEqual(0, LRun.ExitCode, 'repo seed-fb: ' + LRun.StdOut + LRun.StdErr);
    ExecuteOn(LRepo, [SQL_SWITCH_OFF]);
    TFile.WriteAllText(TPath.Combine(Result, '_D-RAG\drag-lint-project.json'), '{"fieldRepository": "' + REPO_NAME + '"}', TEncoding.ASCII);
  end;
  var LDb: string:= TPath.Combine(Result, '_D-RAG\P.sqlite');
  var LIndex: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(Result, 'P.dproj'), '--db', LDb], Result);
  Assert.IsTrue(TFile.Exists(LDb), 'index: ' + LIndex.StdErr);
end;

class function TDLTV314RepoQueryTest.LintAll(const pDir: string; const pMore: TArray<string>): string;
begin
  var LArguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(pDir, '_D-RAG\P.sqlite'), '--json', '--library-db', 'none', '--config',
    TPath.Combine(pDir, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(LArguments + pMore, pDir).StdOut;
end;

procedure TDLTV314RepoQueryTest.SetupFixture;
begin
  FDir:= Build(AREA, True);
  FBare:= Build(AREA + 'n', False);
  FAll:= LintAll(FDir, ['--enable', string.Join(',', ALL_RULES)]);
end;

procedure TDLTV314RepoQueryTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
  TDLWorkDir.Drop(FBare);
end;

procedure TDLTV314RepoQueryTest.CheckUnit(const pRule, pUnit: string);
begin
  var LTexts: string;
  var LFound: string:= FindingLines(FAll, pRule, pUnit + '.pas', LTexts);
  Assert.AreEqual(MarkedLines(pUnit), LFound, pRule + ': ' + LTexts);
end;

{ pComponents: names in the order of the form, separated by blanks. }
procedure TDLTV314RepoQueryTest.CheckForm(const pRule, pComponents: string);
begin
  var LTexts: string;
  var LForm: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + UNIT_FORM + '.dfm'));
  var LNames: string:= '';
  for var LLine: string in FindingLines(FAll, pRule, UNIT_FORM + '.dfm', LTexts).Split([' '], TStringSplitOptions.ExcludeEmpty) do
    LNames:= Trim(LNames + ' ' + ComponentAt(LForm, LLine.ToInteger));
  Assert.AreEqual(pComponents, LNames, pRule + ': ' + LTexts);
end;

procedure TDLTV314RepoQueryTest.JoinsInCode;
begin
  // positive-control: schema-join-not-on-key
  CheckUnit(RULE_JOIN, UNIT_JOINS);
end;

procedure TDLTV314RepoQueryTest.JoinsInForm;
begin
  CheckForm(RULE_JOIN, 'qryBad qryPart');
end;

procedure TDLTV314RepoQueryTest.JoinMessages;
begin
  var LTexts: string;
  FindingLines(FAll, RULE_JOIN, UNIT_JOINS + '.pas', LTexts);
  Assert.Contains(LTexts, 'ORDERS O and CUSTOMERS C are joined on O.NOTE = C.NAME, but the foreign key FK_ORDERS_CUSTOMERS links them by ' +
    'ORDERS.CUSTOMER_ID = CUSTOMERS.ID (field repository)');
  Assert.Contains(LTexts, 'LINE_TESTS T and ORDER_LINES L are joined on a part of the foreign key FK_TESTS_LINES, LINE_TESTS.LINE_NO = ORDER_LINES.LINE_NO ' +
    'is missing (field repository): one row matches several');
end;

procedure TDLTV314RepoQueryTest.SearchesInCode;
begin
  // positive-control: schema-search-without-index
  CheckUnit(RULE_INDEX, UNIT_SEARCH);
end;

procedure TDLTV314RepoQueryTest.SearchesInForm;
begin
  CheckForm(RULE_INDEX, 'qryBad');
end;

procedure TDLTV314RepoQueryTest.SearchMessages;
begin
  var LTexts: string;
  FindingLines(FAll, RULE_INDEX, UNIT_SEARCH + '.pas', LTexts);
  Assert.Contains(LTexts, 'WHERE searches ORDERS by NOTE, but no index of ORDERS starts with NOTE (field repository): the database reads the whole table');
  Assert.Contains(LTexts, 'WHERE searches ORDERS by CLOSED, NOTE, but no index of ORDERS starts with CLOSED or NOTE');
  Assert.Contains(LTexts, 'ORDER BY ORDERS.NOTE in a query for the first rows, but no index of ORDERS starts with NOTE');
end;

// positive-control: SearchesInCode sees the findings of the same project with its indexes
procedure TDLTV314RepoQueryTest.SilentWithoutIndexFacts;
begin
  var LDir: string:= Build(AREA + 'i', True);
  try
    ExecuteOn(TPath.Combine(LDir, REPO_NAME), ['DELETE FROM DL_TABLES_INFO', 'DELETE FROM DL_INDICES', 'DELETE FROM DL_INDEX_SEGMENTS']);
    var LFound: string:= LintAll(LDir, ['--enable', string.Join(',', ALL_RULES)]);
    var LTexts: string;
    Assert.AreEqual('', FindingLines(LFound, RULE_INDEX, UNIT_SEARCH + '.pas', LTexts));
    Assert.AreEqual(MarkedLines(UNIT_JOINS), FindingLines(LFound, RULE_JOIN, UNIT_JOINS + '.pas', LTexts), 'the keys are known all the same');
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLTV314RepoQueryTest.AcceptedTable;
begin
  var LDir: string:= Build(AREA + 'x', True);
  try
    ExecuteOn(TPath.Combine(LDir, REPO_NAME), ['INSERT INTO DL_EXCEPTIONS (RULE_ID, DATASET_KEY, TABLE_NAME, FIELD_NAME, PROP, REASON) VALUES (''' +
      RULE_INDEX + ''', '''', ''LOGS'', '''', '''', ''small'')']);
    var LTexts: string;
    var LAll: string;
    FindingLines(FAll, RULE_INDEX, UNIT_SEARCH + '.pas', LAll);
    FindingLines(LintAll(LDir, ['--enable', RULE_INDEX]), RULE_INDEX, UNIT_SEARCH + '.pas', LTexts);
    Assert.Contains(LAll, 'searches LOGS');
    Assert.DoesNotContain(LTexts, 'searches LOGS');
    Assert.Contains(LTexts, 'searches ORDERS');
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

// positive-control: the other tests see the findings of the same project with its repository
procedure TDLTV314RepoQueryTest.SilentWithoutRepository;
begin
  var LFound: string:= LintAll(FBare, ['--enable', string.Join(',', ALL_RULES)]);
  for var LRule: string in ALL_RULES do
  begin
    var LTexts: string;
    for var LUnit: string in ALL_UNITS do Assert.AreEqual('', FindingLines(LFound, LRule, LUnit + '.pas', LTexts), LRule);
    Assert.AreEqual('', FindingLines(LFound, LRule, UNIT_FORM + '.dfm', LTexts), LRule);
    Assert.AreEqual('', FindingLines(LFound, LRule, UNIT_EVENTS + '.pas', LTexts), LRule);
  end;
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV314RepoQueryTest.DefaultsOfTheRules;
begin
  var LPlain: string:= LintAll(FDir, []);
  for var LRule: string in ALL_RULES do
  begin
    var LTexts: string;
    for var LUnit: string in ALL_UNITS do Assert.AreEqual('', FindingLines(LPlain, LRule, LUnit + '.pas', LTexts), LRule);
  end;
end;

procedure TDLTV314RepoQueryTest.OneUnitAlone;
begin
  for var I: Integer:= 0 to High(ALL_UNITS) do
  begin
    var LRule: string:= ALL_RULES[I];
    var LUnit: string:= ALL_UNITS[I];
    var LTexts: string;
    var LFound: string:= TDLEngine.Run(['lint', TPath.Combine(FDir, LUnit + '.pas'), '--db', TPath.Combine(FDir, '_D-RAG\P.sqlite'), '--rule', LRule,
      '--json', '--library-db', 'none', '--config', TPath.Combine(FDir, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FDir).StdOut;
    Assert.AreEqual(MarkedLines(LUnit), FindingLines(LFound, LRule, LUnit + '.pas', LTexts), LRule);
  end;
end;

class function TDLTV314RepoQueryTest.LintOne(const pDir, pUnit, pRule: string): string;
begin
  { the generated units are not in the index, so the repository is named }
  var LOut: string:= TDLEngine.Run(['lint', TPath.Combine(pDir, pUnit), '--db', TPath.Combine(pDir, '_D-RAG\P.sqlite'), '--rule', pRule, '--json',
    '--repo', TPath.Combine(pDir, REPO_NAME), '--library-db', 'none', '--config', TPath.Combine(pDir, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], pDir).StdOut;
  FindingLines(LOut, pRule, pUnit, Result);
end;

class procedure TDLTV314RepoQueryTest.Repo(const pDir: string; const pArguments: TArray<string>);
begin
  var LArguments: TArray<string>:= ['repo'];
  LArguments:= LArguments + pArguments + ['--repo', TPath.Combine(pDir, REPO_NAME), '--apply'];
  var LRun: TDLRunResult:= TDLEngine.Run(LArguments, pDir);
  Assert.AreEqual(0, LRun.ExitCode, pArguments[0] + ': ' + LRun.StdOut + LRun.StdErr);
end;

procedure TDLTV314RepoQueryTest.Handlers;
const
  UNIT_FILE = UNIT_EVENTS + '.pas';
  STORE = 'UPDATE DL_FIELDS_INFO SET %s = ''%s'' WHERE TABLE_NAME = ''ORDERS'' AND FIELD_NAME = ''%s''';
begin
  // positive-control: repo-handler-drift
  var LDir: string:= Build(AREA + 'h', True);
  try
    var LRepo: string:= TPath.Combine(LDir, REPO_NAME);
    var LPas: string:= TPath.Combine(LDir, UNIT_FILE);
    Assert.AreEqual('', LintOne(LDir, UNIT_FILE, RULE_HANDLER), 'no stored code');
    ExecuteOn(LRepo, [Format(STORE, ['ONGETTEXT_BODY', 'Text := Sender.AsString + ''''!'''';', 'NOTE']),
      Format(STORE, ['ONVALIDATE_BODY', 'if Sender.AsString = '''''''' then' + sLineBreak + '  raise EDatabaseError.Create(''''Region is missing'''');', 'REGION'])]);
    var LText: string:= LintOne(LDir, UNIT_FILE, RULE_HANDLER);
    Assert.Contains(LText, 'TdmEvents.qryOrdersNOTEGetText does not do what the field repository stores for qryOrdersNOTE.OnGetText: TEXT');
    Assert.DoesNotContain(LText, 'REGION', 'the same code by hand');
    Assert.DoesNotContain(LText, 'CUST_CODE', 'the repository has no code for it');
    Repo(LDir, ['gen-handlers', '--dfm', TPath.Combine(LDir, UNIT_EVENTS + '.dfm')]);
    Assert.AreEqual('', LintOne(LDir, UNIT_FILE, RULE_HANDLER), 'after repo gen-handlers');
    ExecuteOn(LRepo, [Format(STORE, ['ONGETTEXT_BODY', 'Text := Sender.AsString + ''''?'''';', 'NOTE'])]);
    Assert.Contains(LintOne(LDir, UNIT_FILE, RULE_HANDLER), 'the generated code of qryOrdersNOTE.OnGetText is not the one the field repository stores now');
    TFile.WriteAllText(LPas, TFile.ReadAllText(LPas).Replace('''!''', '''#'''), TEncoding.ASCII);
    Assert.Contains(LintOne(LDir, UNIT_FILE, RULE_HANDLER), 'the generated code of qryOrdersNOTE.OnGetText was changed by hand');
    ExecuteOn(LRepo, ['INSERT INTO DL_EXCEPTIONS (RULE_ID, DATASET_KEY, TABLE_NAME, FIELD_NAME, PROP, REASON) VALUES (''' + RULE_HANDLER +
      ''', ''uEvents.qryOrdersNOTE'', '''', '''', '''', ''own text'')']);
    Assert.AreEqual('', LintOne(LDir, UNIT_FILE, RULE_HANDLER), 'an accepted handler');
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLTV314RepoQueryTest.OrmUnits;
const
  UNIT_FILE = 'iORDERS.PAS';
  CLASS_FILE = 'uORDERS.PAS';
begin
  // positive-control: repo-orm-unit-drift
  var LDir: string:= Build(AREA + 'o', True);
  try
    Repo(LDir, ['gen-orm', '--code-dir', LDir, '--table', 'ORDERS']);
    var LPas: string:= TPath.Combine(LDir, UNIT_FILE);
    Assert.AreEqual('', LintOne(LDir, UNIT_FILE, RULE_ORM), 'a fresh interface');
    Assert.AreEqual('', LintOne(LDir, CLASS_FILE, RULE_ORM), 'a fresh class');
    var LFresh: string:= TFile.ReadAllText(LPas);
    var LOther: string:= TRegEx.Replace(TRegEx.Replace(LFresh, 'property NOTE\s*:\s*string', 'property NOTE : Integer'), 'property REGION\b', 'property AREA');
    Assert.Contains(LOther, 'property NOTE : Integer');
    Assert.Contains(LOther, 'property AREA');
    TFile.WriteAllText(LPas, LOther, TEncoding.ASCII);
    var LText: string:= LintOne(LDir, UNIT_FILE, RULE_ORM);
    Assert.Contains(LText, UNIT_FILE + ' does not match table ORDERS of the field repository -- missing: REGION; of another type: NOTE (Integer, now string)' +
      '; without a column: AREA; repo update-orm brings it up to date');
    Assert.AreEqual('', LintOne(LDir, CLASS_FILE, RULE_ORM), 'the class is still right');
    TFile.WriteAllText(TPath.Combine(LDir, 'iTRUCKS.PAS'), LFresh.Replace('ORDERS', 'TRUCKS').Replace('property NOTE', 'property NOTES'), TEncoding.ASCII);
    Assert.AreEqual('', LintOne(LDir, 'iTRUCKS.PAS', RULE_ORM), 'no such table');
    TFile.WriteAllText(LPas, TFile.ReadAllText(LPas).Replace('DB-RAD', 'NOTES').Replace('DLFR', 'NOTES'), TEncoding.ASCII);
    Assert.AreEqual('', LintOne(LDir, UNIT_FILE, RULE_ORM), 'a unit without generated regions');
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLTV314RepoQueryTest.AssignmentsOfHandlers;

  function Missing(const pStored, pBody: string; const pRest: string = ''): string;
  begin
    var LField: TDfmrField:= Default(TDfmrField);
    LField.CompName:= 'qrySIZE';
    LField.FieldName:= 'SIZE';
    var LDataset: TDfmrDataset:= Default(TDfmrDataset);
    LDataset.Name:= 'qry';
    LDataset.Fields:= [LField];
    var LUnit: string:= 'implementation' + sLineBreak + pRest + sLineBreak + 'procedure TF.Calc(DataSet: TDataSet);' + sLineBreak + pBody + sLineBreak +
      'procedure TF.Other;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + 'end.';
    Result:= string.Join(' ', MissingAssignments(pStored, LUnit, 'TF.Calc', LDataset));
  end;

begin
  Assert.AreEqual('SIZE', Missing('qrySIZE.Value := 1;', 'begin end;'));
  Assert.AreEqual('SIZE', Missing('qrySIZE.Value := 1;', 'begin qrySIZE.Value := 2; end;'));
  Assert.AreEqual('', Missing('qrySIZE.Value := 1;', 'begin if A then QRYSIZE.AsInteger:=1 else B; end;'));
  Assert.AreEqual('', Missing('qrySIZE.Value := 1;', 'begin DataSet.FieldByName(''Size'').AsInteger := 1 { one } end;'));
  Assert.AreEqual('', Missing('var S: string; S := ''a;b''; Text := F(S, [1; 2]);', 'var S: string; begin S := ''a;b''; Text := F(S, [1; 2]); end;'));
  Assert.AreEqual('TEXT', Missing('Text := ''A'';', 'begin Text := ''a''; end;'), 'a string counts letter by letter');
  Assert.AreEqual('TEXT', Missing('Text := ''A'';', 'begin // Text := ''A'';' + sLineBreak + 'end;'), 'a comment is no code');
  Assert.AreEqual('', Missing('qrySIZE.Value := 1;', 'begin Fill; end;', 'procedure TF.Fill;' + sLineBreak + 'begin qrySIZE.Value := 1; end;'), 'another routine');
  Assert.AreEqual('', Missing('Check(Sender);', 'begin end;'), 'nothing is assigned');
  { a name with a letter that is not ASCII is one name }
  Assert.AreEqual('GR'#$00D6'N', Missing('GR'#$00D6'N := 1;', 'begin N := 1; end;'));
  Assert.AreEqual('', Missing('GR'#$00D6'N := 1;', 'begin GR'#$00D6'N := 1; end;'));
end;

{ Table A has the columns X and Y, table B has X and Z. One query as 'A.X=B.X;A.Y;?': its joins, its searches ('|' within an OR), '?' when it is
  not certain, and '^' with the column it sorts by. Queries are separated by ' / '. }
function QueryText(const pSql: string): string;
begin
  Result:= '';
  var LHas: TSqlHasColumn:=
    function(const pTable, pColumn: string): Boolean
    begin
      Result:= Pos(' ' + pTable + '.' + pColumn + ' ', ' A.X A.Y B.X B.Z ') > 0;
    end;
  var LKnows: TFunc<string, Boolean>:=
    function(pTable: string): Boolean
    begin
      Result:= (pTable = 'A') or (pTable = 'B');
    end;
  for var LQuery: TSqlQuery in SqlQueriesOf(TokeniseSql(pSql), LHas, LKnows) do
  begin
    if Result <> '' then Result:= Result + ' / ';
    for var LJoin: TSqlJoin in LQuery.Joins do
      Result:= Result + Format('%s.%s=%s.%s;', [LQuery.Tables[LJoin.Left.Table].Alias, LJoin.Left.Column, LQuery.Tables[LJoin.Right.Table].Alias, LJoin.Right.Column]);  // dl:ok concat-in-loop@4286 -- one or two joins
    for var LSearch: TArray<TSqlColumnUse> in LQuery.Searches do
    begin
      var LNames: TArray<string>:= nil;
      for var LUse: TSqlColumnUse in LSearch do LNames:= LNames + [LQuery.Tables[LUse.Table].Alias + '.' + LUse.Column];
      Result:= Result + string.Join('|', LNames) + ';';  // dl:ok concat-in-loop@6cf5 -- one or two searches
    end;
    if LQuery.Order.Table >= 0 then Result:= Result + '^' + LQuery.Order.Column;
    if not LQuery.Certain then Result:= Result + '?';
  end;
end;

procedure TDLTV314RepoQueryTest.QueryTexts;
begin
  Assert.AreEqual('A.X=B.X;', QueryText('select * from A join B on A.X = B.X'));
  Assert.AreEqual('A.Y=B.Z;', QueryText('SELECT * FROM A, B WHERE Y = Z'), 'names without a table');
  Assert.AreEqual('', QueryText('SELECT * FROM A, B WHERE X = 1'), 'X is in both');
  Assert.AreEqual('P.X=Q.X;P.Y;', QueryText('SELECT * FROM A AS P INNER JOIN B Q ON (P.X = Q.X AND P.Y = 5)'));
  Assert.AreEqual('A.X;A.Y;', QueryText('SELECT * FROM A WHERE X BETWEEN 1 AND 5 AND Y = 2'));
  Assert.AreEqual('A.X|A.Y;', QueryText('SELECT * FROM A WHERE X = 1 OR (Y = 2)'));
  Assert.AreEqual('', QueryText('SELECT * FROM A WHERE X = 1 OR UPPER(Y) = 2'));
  Assert.AreEqual('A.X;', QueryText('SELECT * FROM A WHERE X = 1 AND (Y <> 2 OR Y IS NULL)'));
  Assert.AreEqual('A.X;', QueryText('SELECT * FROM A WHERE X IS NOT DISTINCT FROM 1 AND Y IS DISTINCT FROM 1 AND Y IS NOT NULL'));
  Assert.AreEqual('B.Z; / A.Y;', QueryText('SELECT (SELECT 1 FROM A WHERE Y = B.X) FROM B WHERE Z = 1'), 'the outer name is a value inside');
  Assert.AreEqual('A.X;^Y', QueryText('SELECT * FROM A WHERE X = :P ORDER BY Y DESC, X'));
  Assert.AreEqual('A.X; / A.Y;', QueryText('SELECT * FROM A WHERE X = 1 UNION SELECT * FROM A WHERE Y = 1 ORDER BY X'), 'the order of a union');
  Assert.AreEqual('A.X;', QueryText('DELETE FROM A WHERE X = 1'));
  Assert.AreEqual('P.X;?', QueryText('SELECT * FROM A P WHERE P.X = A.Y'), 'A is called P here');
  Assert.AreEqual('A.X;?', QueryText('SELECT * FROM A WHERE X = T.Y'), 'there is no T');
  Assert.AreEqual('A.X;', QueryText('UPDATE A SET Y = 5 WHERE X = 1'));
  Assert.AreEqual('A.X;', QueryText('SELECT * FROM A WHERE X = ' + SQL_HOLE));
  Assert.AreEqual('A.X;?', QueryText('SELECT * FROM A WHERE X = 1 ' + SQL_HOLE));
  Assert.AreEqual('?', QueryText('SELECT * FROM A WHERE ' + SQL_HOLE));
  Assert.AreEqual('A.X;?', QueryText('SELECT * FROM A WHERE X = 1 AND (' + SQL_HOLE + ')'), 'a condition the program makes');
  Assert.AreEqual('A.X;', QueryText('SELECT * FROM A WHERE X IN (' + SQL_HOLE + ')'));
  Assert.AreEqual('A.X;', QueryText('SELECT * FROM A WHERE X STARTING WITH ' + SQL_HOLE));
  Assert.AreEqual('A.X;?', QueryText('SELECT * FROM A WHERE X = 1 AND &M'));
  Assert.AreEqual('', QueryText('SELECT * FROM ' + SQL_HOLE + ' WHERE X = 1'));
  Assert.AreEqual('', QueryText('SELECT * FROM A WHERE X = (SELECT MAX(X) FROM C)').Replace(' / ', ''));
  Assert.AreEqual('', QueryText('SELECT * FROM A WHERE X = CASE WHEN Y = 1 THEN 1 ELSE 2 END'));
  Assert.AreEqual('', QueryText('SELECT * FROM A WHERE X ='));
  Assert.AreEqual('', QueryText('SELECT * FROM'));
  Assert.AreEqual('', QueryText('SELECT * FROM A WHERE (X = 1'));
  Assert.AreEqual('', QueryText(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314RepoQueryTest);

end.
