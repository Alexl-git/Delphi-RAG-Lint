unit DLT.V314repovalues.Rules;

/// <summary>The rules of 2.14 that find values the database refuses, on tests\fixtures\v314\repovalues with a field repository read from its
/// db.ddl.</summary>
/// <remarks>Every line of code that must report ends with "// FIRE", and the findings of a unit must be exactly those lines. A form has no
/// comments: there the test names the components. Category v314repovalues.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rules through the engine, and the reader of the SQL literals alone.</summary>
  [TestFixture]
  [Category('v314repovalues')]
  TDLTV314RepoValuesTest = class
  strict private
    FDir: string;
    FBare: string;
    FAll: string;
    class function Build(const pName: string; pWithRepo: Boolean): string; static;
    class function LintAll(const pDir: string; const pMore: TArray<string>): string; static;
    procedure CheckUnit(const pRule, pUnit: string);
    procedure CheckForm(const pRule, pComponents: string);
  public
    /// <summary>Builds the project once with and once without a field repository, and runs all rules on the first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>schema-value-not-in-check: fields, parameters and statements of the code.</summary>
    [Test] procedure ValuesInCode;
    /// <summary>schema-value-not-in-check: combo boxes, grid columns and statements of the form.</summary>
    [Test] procedure ValuesInForm;
    /// <summary>The message names the column, the value, and what allows which values.</summary>
    [Test] procedure ValueMessages;
    /// <summary>schema-computed-column-written: fields and statements of the code, the update statements of the form; a field the unit
    /// makes writable stays silent.</summary>
    [Test] procedure ComputedColumns;
    /// <summary>schema-required-set-null: Clear, Null and NULL that reach the database; silent when the field is filled later, by the
    /// database or by a BeforePost handler, and when nothing is stored.</summary>
    [Test] procedure RequiredNulls;
    /// <summary>lint on one unit gives the same lines as lint-all.</summary>
    [Test] procedure OneUnitAlone;
    /// <summary>Without a field repository every rule is silent.</summary>
    [Test] procedure SilentWithoutRepository;
    /// <summary>The rules are off unless they are asked for.</summary>
    [Test] procedure DefaultsOfTheRules;
    /// <summary>CheckValues: which CHECK texts are a list of values, and which are not.</summary>
    [Test] procedure CheckTexts;
    /// <summary>SqlWritesOf: the columns and values of INSERT and UPDATE.</summary>
    [Test] procedure StatementTexts;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DRagLint.V314.SqlLiterals,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  AREA = 'v314repovalues';
  FIXTURE = 'tests\fixtures\v314\repovalues';
  MARK = '// FIRE';
  REPO_NAME = 'P.dlrepo';
  RULE_VALUES = 'schema-value-not-in-check';
  UNIT_VALUES = 'uValues';
  UNIT_COMPUTED = 'uComputed';
  UNIT_SHOWN = 'uShown';
  RULE_COMPUTED = 'schema-computed-column-written';
  RULE_NULL = 'schema-required-set-null';
  UNIT_NULLS = 'uNulls';
  UNIT_BEFORE = 'uBefore';
  { a persistent field that is cleared, in the unit of the form }
  MARK_CLEARED = '// NULL';
  ALL_RULES: array[0..2] of string = (RULE_VALUES, RULE_COMPUTED, RULE_NULL);
  ALL_UNITS: array[0..2] of string = (UNIT_VALUES, UNIT_COMPUTED, UNIT_NULLS);
  UNIT_FORM = 'uOrders';

{ ORDERS.STATUSCODE holds an enumeration with the numbers 0, 1 and 2; a trigger fills ORDERS.CHANGED. }
procedure SeedFacts(const pRepo: string);
begin
  var LConn: TFDConnection:= TFDConnection.Create(nil);
  try
    LConn.DriverName:= 'SQLite';
    LConn.Params.Database:= pRepo;
    LConn.Open;
    LConn.ExecSQL('UPDATE DL_FIELDS_INFO SET ISENUM = 1, ENUMTYPE = ''TOrderState'' WHERE TABLE_NAME = ''ORDERS'' AND FIELD_NAME = ''STATUSCODE''');
    LConn.ExecSQL('UPDATE DL_FIELDS_INFO SET TRIGGERED = 1 WHERE TABLE_NAME = ''ORDERS'' AND FIELD_NAME = ''CHANGED''');
    for var LValue: Integer:= 0 to 2 do
      LConn.ExecSQL(Format('INSERT INTO DL_ENUMVALUES (ENUMTYPE, EORDER, NAME, ESTRING, EVALUE) VALUES (''TOrderState'', %d, ''v%d'', ''%d'', %d)',
        [LValue, LValue, LValue, LValue]));
    LConn.Close;
  finally
    LConn.Free;
  end;
end;

function ItemsOf(const pDoc: TJSONValue): TJSONArray;
begin
  Result:= if pDoc is TJSONArray then TJSONArray(pDoc) else pDoc.GetValue<TJSONArray>('findings');
end;

{ The findings of one rule in one file as sorted 4-digit lines; pTexts gets their messages. }
function FindingLines(const pJson, pRule, pFile: string; out pTexts: string): string;
begin
  pTexts:= '';
  var LLines: TStringList:= TStringList.Create;
  var LDoc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsNotNull(LDoc, 'JSON expected, got: ' + pJson.Substring(0, 400));
    for var LItem: TJSONValue in ItemsOf(LDoc) do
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

function MarkedLines(const pUnit: string; const pMark: string = MARK): string;
begin
  Result:= '';
  var LText: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(LText) do
  begin
    if LText[I].EndsWith(pMark) then Result:= Trim(Format('%s %.4d', [Result, I + 1]));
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

class function TDLTV314RepoValuesTest.Build(const pName: string; pWithRepo: Boolean): string;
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
    SeedFacts(LRepo);
    TFile.WriteAllText(TPath.Combine(Result, '_D-RAG\drag-lint-project.json'), '{"fieldRepository": "' + REPO_NAME + '"}', TEncoding.ASCII);
  end;
  var LDb: string:= TPath.Combine(Result, '_D-RAG\P.sqlite');
  var LIndex: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(Result, 'P.dproj'), '--db', LDb], Result);
  Assert.IsTrue(TFile.Exists(LDb), 'index: ' + LIndex.StdErr);
end;

class function TDLTV314RepoValuesTest.LintAll(const pDir: string; const pMore: TArray<string>): string;
begin
  var LArguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(pDir, '_D-RAG\P.sqlite'), '--json', '--library-db', 'none', '--config',
    TPath.Combine(pDir, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(LArguments + pMore, pDir).StdOut;
end;

procedure TDLTV314RepoValuesTest.SetupFixture;
begin
  FDir:= Build(AREA, True);
  FBare:= Build(AREA + 'n', False);
  FAll:= LintAll(FDir, ['--enable', string.Join(',', ALL_RULES)]);
end;

procedure TDLTV314RepoValuesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
  TDLWorkDir.Drop(FBare);
end;

procedure TDLTV314RepoValuesTest.CheckUnit(const pRule, pUnit: string);
begin
  var LTexts: string;
  var LFound: string:= FindingLines(FAll, pRule, pUnit + '.pas', LTexts);
  Assert.AreEqual(MarkedLines(pUnit), LFound, pRule + ': ' + LTexts);
end;

{ pComponents: names in the order of the form, separated by blanks. }
procedure TDLTV314RepoValuesTest.CheckForm(const pRule, pComponents: string);
begin
  var LTexts: string;
  var LForm: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + UNIT_FORM + '.dfm'));
  var LNames: string:= '';
  for var LLine: string in FindingLines(FAll, pRule, UNIT_FORM + '.dfm', LTexts).Split([' '], TStringSplitOptions.ExcludeEmpty) do
    LNames:= Trim(LNames + ' ' + ComponentAt(LForm, LLine.ToInteger));
  Assert.AreEqual(pComponents, LNames, pRule + ': ' + LTexts);
end;

procedure TDLTV314RepoValuesTest.ValuesInCode;
begin
  // positive-control: schema-value-not-in-check
  CheckUnit(RULE_VALUES, UNIT_VALUES);
  CheckUnit(RULE_VALUES, UNIT_FORM);
end;

procedure TDLTV314RepoValuesTest.ValuesInForm;
begin
  CheckForm(RULE_VALUES, 'cbStateBad cbShiftBad colStateBad colPrioBad colStatusBad updBad cmdBad');
end;

procedure TDLTV314RepoValuesTest.ValueMessages;
begin
  var LTexts: string;
  FindingLines(FAll, RULE_VALUES, UNIT_VALUES + '.pas', LTexts);
  Assert.Contains(LTexts, 'ORDERS.STATE gets ''X'', but the CHECK of domain D_STATE allows ''A'', ''B'', ''C'' (field repository): the database refuses the row');
  Assert.Contains(LTexts, 'ORDERS.KIND gets ''Retail'', but a CHECK of ORDERS allows ''retail'', ''whole''');
  Assert.Contains(LTexts, 'ORDERS.STATUSCODE gets 9, but the value list of TOrderState allows 0, 1, 2');
  FindingLines(FAll, RULE_VALUES, UNIT_FORM + '.dfm', LTexts);
  Assert.Contains(LTexts, 'cbShiftBad offers ''7 o''''clock'' for ORDERS.SHIFT');
  Assert.Contains(LTexts, 'cbStateBad offers ''X'', ''Y'' for ORDERS.STATE, but the CHECK of domain D_STATE allows');
end;

procedure TDLTV314RepoValuesTest.ComputedColumns;
begin
  // positive-control: schema-computed-column-written
  CheckUnit(RULE_COMPUTED, UNIT_COMPUTED);
  CheckForm(RULE_COMPUTED, 'updBad');
  var LTexts: string;
  Assert.AreEqual('', FindingLines(FAll, RULE_COMPUTED, UNIT_SHOWN + '.pas', LTexts), 'made writable');
  FindingLines(FAll, RULE_COMPUTED, UNIT_COMPUTED + '.pas', LTexts);
  Assert.Contains(LTexts, 'ORDERS.TOTAL is a computed column, (QTY * PRICE) (field repository): no value can be stored in it');
end;

procedure TDLTV314RepoValuesTest.RequiredNulls;
begin
  // positive-control: schema-required-set-null
  CheckUnit(RULE_NULL, UNIT_NULLS);
  CheckForm(RULE_NULL, 'cmdBad');
  var LTexts: string;
  Assert.AreEqual(MarkedLines(UNIT_FORM, MARK_CLEARED), FindingLines(FAll, RULE_NULL, UNIT_FORM + '.pas', LTexts), 'persistent field');
  Assert.AreEqual('', FindingLines(FAll, RULE_NULL, UNIT_BEFORE + '.pas', LTexts), 'filled before Post');
  FindingLines(FAll, RULE_NULL, UNIT_NULLS + '.pas', LTexts);
  Assert.Contains(LTexts, 'ORDERS.OWNER is NOT NULL and nothing in the database fills it (field repository), but NULL is stored in it here');
end;

procedure TDLTV314RepoValuesTest.OneUnitAlone;
begin
  for var I: Integer:= 0 to High(ALL_RULES) do
  begin
    var LRule: string:= ALL_RULES[I];
    var LUnit: string:= ALL_UNITS[I];
    var LTexts: string;
    Assert.AreNotEqual('', FindingLines(FAll, LRule, LUnit + '.pas', LTexts), LRule + ': lint-all finds something');
    var LFound: string:= TDLEngine.Run(['lint', TPath.Combine(FDir, LUnit + '.pas'), '--db', TPath.Combine(FDir, '_D-RAG\P.sqlite'), '--rule', LRule,
      '--json', '--library-db', 'none', '--config', TPath.Combine(FDir, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')], FDir).StdOut;
    Assert.AreEqual(FindingLines(FAll, LRule, LUnit + '.pas', LTexts), FindingLines(LFound, LRule, LUnit + '.pas', LTexts), LRule);
  end;
end;

// positive-control: the other tests see the findings of the same project with its repository
procedure TDLTV314RepoValuesTest.SilentWithoutRepository;
begin
  var LFound: string:= LintAll(FBare, ['--enable', string.Join(',', ALL_RULES)]);
  for var LRule: string in ALL_RULES do
  begin
    var LTexts: string;
    for var LUnit: string in ALL_UNITS do Assert.AreEqual('', FindingLines(LFound, LRule, LUnit + '.pas', LTexts), LRule);
    Assert.AreEqual('', FindingLines(LFound, LRule, UNIT_FORM + '.pas', LTexts), LRule);
    Assert.AreEqual('', FindingLines(LFound, LRule, UNIT_FORM + '.dfm', LTexts), LRule);
  end;
end;

// positive-control: the other tests see the findings of the same project with the rules named
procedure TDLTV314RepoValuesTest.DefaultsOfTheRules;
begin
  var LPlain: string:= LintAll(FDir, []);
  for var LRule: string in ALL_RULES do
  begin
    var LTexts: string;
    for var LUnit: string in ALL_UNITS do Assert.AreEqual('', FindingLines(LPlain, LRule, LUnit + '.pas', LTexts), LRule);
  end;
end;

{ What CheckValues reads: the values with a bar between them, '-' when the text is no list. }
function ValuesText(const pCheck, pColumn: string): string;
begin
  var LValues: TArray<TSqlLiteral>;
  if not CheckValues(pCheck, pColumn, LValues) then Exit('-');
  Result:= '';
  for var LValue: TSqlLiteral in LValues do Result:= Result + LValue.Shown + '|';  // dl:ok concat-in-loop@15cf -- a handful of values
end;

procedure TDLTV314RepoValuesTest.CheckTexts;
begin
  Assert.AreEqual('''A''|''B''|', ValuesText('CHECK (VALUE IN (''A'', ''B''))', 'VALUE'));
  Assert.AreEqual('''A''|', ValuesText('check (value is null or value = ''A'')', 'VALUE'));
  Assert.AreEqual('1|-2|', ValuesText('CHECK (1 = X OR (X = -2))', 'X'));
  Assert.AreEqual('''O''''Neil''|', ValuesText('CHECK ("Name" = ''O''''Neil'')', 'NAME'));
  Assert.AreEqual('1|2|', ValuesText('CHECK (X IN (1, 2) AND Y > 5)', 'X'));
  Assert.AreEqual('2|', ValuesText('CHECK (X IN (1, 2) AND X IN (2, 3))', 'X'));
  Assert.AreEqual('1|', ValuesText('CHECK (/* X = 9 */ X = 1)', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (X IN (1, 2) OR Y > 5)', 'X'), 'another way in');
  Assert.AreEqual('-', ValuesText('CHECK (X NOT IN (1, 2))', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (NOT X IN (1, 2))', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (NOT (X = 1))', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (X BETWEEN 1 AND 5)', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (Y BETWEEN 1 AND 5 OR X = 1)', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (X IN (SELECT A FROM B))', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (UPPER(X) IN (''A''))', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (X > 0)', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (X IS NOT NULL)', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (X IS NULL)', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (X = Y)', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (X = 1 + 1)', 'X'));
  Assert.AreEqual('-', ValuesText('CHECK (CASE WHEN X = 1 THEN 1 ELSE 0 END = 1)', 'X'));
  Assert.AreEqual('-', ValuesText('', 'X'));
end;

{ The columns with their values, 'A=1;B=:P;'; '?' for a value that is no literal. }
function WritesText(const pSql: string): string;
begin
  Result:= '';
  for var LWrite: TSqlWrite in SqlWritesOf(pSql) do
  begin
    var LText: string:= LWrite.Value.Shown;
    if LWrite.Value.Kind = slkParam then LText:= ':' + LWrite.Value.Text
    else if LText = '' then LText:= '?';
    Result:= Result + LWrite.Column + '=' + LText + ';';
  end;
end;

procedure TDLTV314RepoValuesTest.StatementTexts;
begin
  Assert.AreEqual('A=1;B=:P;C=''x,(y'';', WritesText('INSERT INTO T (a, "B", c) VALUES (1, :P, ''x,(y'') RETURNING A'));
  Assert.AreEqual('A=?;B=NULL;', WritesText('insert into T (A, B) values (gen_id(G, 1), null)'));
  Assert.AreEqual('A=1;', WritesText('UPDATE OR INSERT INTO T (A) VALUES (1) MATCHING (A)'));
  Assert.AreEqual('A=?;', WritesText('INSERT INTO T (A) SELECT B FROM U'));
  Assert.AreEqual('A=-1;B=?;C=:X;', WritesText('UPDATE T AS U SET U.A = -1, B = (SELECT FIRST 1 Z FROM Y WHERE Q = 2), C = :X WHERE D = 5'));
  Assert.AreEqual('A=?;', WritesText('UPDATE T SET A = A + 1'));
  Assert.AreEqual('', WritesText('INSERT INTO T VALUES (1, 2)'));  // dl:ok sql-insert-without-columns@74dd -- the case under test
  Assert.AreEqual('', WritesText('INSERT INTO T (A, B) VALUES (1)'));
  Assert.AreEqual('', WritesText('SELECT A FROM T WHERE B = 1'));
  Assert.AreEqual('', WritesText('DELETE FROM T WHERE A = 1'));
  Assert.AreEqual('', WritesText(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314RepoValuesTest);

end.