unit DLT.T4bs5.V1541Origin;

/// <summary>Twin of run_v1541_ORIGIN.ps1 (1.54.1 ORIGIN): `repo read-dfm` gives every field of a JOIN dataset its own table -- data fields by alias / table qualifier / Origin (O1), select-list vs Origin conflicts (O2), calc fields of one table and over other calc fields (O3, O5), unresolved calcs with their reason (O4, O6), lookups by key field (O7), star and unqualified columns without and with schema facts (O8), event code reading another table is BLOCKED (O9), the report, joins summary and --json (O10), the old uOrders fixture (O11) and the dry-run exit codes (O12).</summary>
/// <remarks>Same 36 checks as the runner. Fixtures: tests\fixtures\fieldrepo\origin (uJoin.dfm / .pas) and tests\fixtures\fieldrepo\dfmread (uOrders.dfm), copied into scratch; repositories are created with `repo init`, schema facts with `repo seed-fb --ddl ... --apply`. The runner's merged stdout+stderr (2>&1) is stdout followed by stderr here, line ends normalised to LF. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1541_ORIGIN.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V1541OriginTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1541OriginCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

type
  /// <summary>Exit code and merged text of one run.</summary>
  TRun = record
    Code: Integer;
    Out: string;
  end;

/// <summary>Runs the engine and merges the streams as the runner's 2&gt;&amp;1 does (LF only).</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pArgs">Arguments.</param>
/// <returns>Exit code and text.</returns>
function Run(pFx: TC4Fx; const pArgs: array of string): TRun;
begin
  var R: TDLProcResult:= TT3.Go(pFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Out:= (R.StdOut + #10 + R.StdErr).Replace(#13#10, #10);
end;

/// <summary>repo read-dfm --direction dfm-to-repo.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDfm">The .dfm.</param>
/// <param name="pRepo">The repository.</param>
/// <param name="pMore">More arguments.</param>
/// <returns>The run.</returns>
function Dfm(pFx: TC4Fx; const pDfm, pRepo: string; const pMore: array of string): TRun;
begin
  var A: TArray<string>:= ['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'dfm-to-repo'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Run(pFx, A);
end;

/// <summary>Creates an empty repository.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pName">Repository file name.</param>
/// <returns>The repository path.</returns>
function NewRepo(pFx: TC4Fx; const pName: string): string;
begin
  Result:= pFx.P(pName);
  Run(pFx, ['repo', 'init', '--repo', Result]);
end;

/// <summary>Case-sensitive substring.</summary>
/// <param name="pR">The run.</param>
/// <param name="pText">The text.</param>
/// <returns>True when contained.</returns>
function Has(const pR: TRun; const pText: string): Boolean;
begin
  Result:= pR.Out.Contains(pText);
end;

/// <summary>An insert DL_FIELDS_INFO line for a key.</summary>
/// <param name="pR">The run.</param>
/// <param name="pKey">The key (TABLE|COLUMN).</param>
/// <returns>True when present.</returns>
function Ins(const pR: TRun; const pKey: string): Boolean;
begin
  Result:= TT4s.Rx(pR.Out, '(?m)^\[\d+\] insert DL_FIELDS_INFO ' + TRegEx.Escape(pKey) + ':');
end;

procedure TDLT4bs5V1541OriginTest.SetupFixture;  // dl:ok cyclomatic-complexity@2cbd -- REVIEWED 2026-12-06 DTEST4B: the whole runner script is replayed once in SetupFixture, a split would hide the runner order
const
  Ddl = 'CREATE TABLE ORDERS (ID INTEGER NOT NULL, QTY INTEGER, NOTE VARCHAR(80), PART VARCHAR(10), TOOLID INTEGER, CONSTRAINT PK_O PRIMARY KEY (ID));'#10 +
    'CREATE TABLE TOOLS (ID INTEGER NOT NULL, NAME VARCHAR(20), CODE VARCHAR(10), PRICE DOUBLE PRECISION, TITLE VARCHAR(20), CONSTRAINT PK_T PRIMARY KEY (ID));'#10;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5origin');
  try
    TT4s.CopyTop(Fx, 'tests\fixtures\fieldrepo\origin', 'forms');
    var Dfmf: string:= Fx.P('forms') + '\uJoin.dfm';
    var X: string:= NewRepo(Fx, 'x.dlrepo');
    var R: TRun:= Dfm(Fx, Dfmf, X, []);
    var O: string:= R.Out;
    FRec.Add('O1a alias and table qualifier', Ins(R, 'ORDERS|ID') and Ins(R, 'ORDERS|QTY') and Ins(R, 'TOOLS|NAME') and Ins(R, 'ORDERS|TOOLID'), O);
    FRec.Add('O1b quoted table name as qualifier ("Tools.DB".Price)', Ins(R, 'TOOLS|PRICE'), O);
    FRec.Add('O1c Origin "X.DB".COL, ALIAS."X.DB".COL, X.DB.COL under a star: only Code, ID, Part lack a table',
      TT4s.Rx(O, 'qryStar \(TQuery\) -> [^\n]*\n  no table column: Code, ID, Part\n'), O);
    FRec.Add('O1d unquoted Origin X.DB.COL', Ins(R, 'ORDERS|NOTE'), O);
    FRec.Add('O1f a repeated column name gets the suffix _1 in list order', TT4s.Rx(O, 'qryDup \(TQuery\) -> JOIN ORDERS TOOLS: 2 data[^\n]*\ndataset '), O);
    FRec.Add('O1e a computed item has no table', Has(R, 'no table: Dbl: computed by the SQL'), O);
    FRec.Add('O2a join: select list vs Origin = conflict', Has(R, 'no table: TNo: conflict: the select list says TOOLS.ID, Origin says ORDERS.ID'), O);
    FRec.Add('O2b single table: the conflict is reported too', TT4s.Rx(O, 'qryOne \(TQuery\) -> TOOLS: [^\n]*\n  no table column: Name') and
      Has(R, 'qryOne Name: conflict: the select list says TOOLS.NAME, Origin says TOOLS.TITLE'), O);
    FRec.Add('O3a calc of one table, column macro', Has(R, 'ORDERS|TOTAL:  -> FIELD_KIND=2; FIELD_AS_TYPE=AsFloat; VAR_TYPE=double; CALC_BODY={{TOTAL}}.AsFloat := {{QTY}}.AsInteger * 1.5;'), O);
    FRec.Add('O3b calc of the other table', TT4s.Rx(O, 'insert DL_FIELDS_INFO TOOLS\|LABEL: [^\n]*CALC_BODY=\{\{LABEL\}\}\.AsString := \{\{NAME\}\}\.AsString \+ \{\{PRICE\}\}\.AsString;'), O);
    FRec.Add('O5 calc over another calc field: fixpoint', TT4s.Rx(O, 'insert DL_FIELDS_INFO ORDERS\|TWICE: [^\n]*CALC_BODY=\{\{TWICE\}\}\.AsFloat := \{\{TOTAL\}\}\.AsFloat \* 2;'), O);
    FRec.Add('O4 calc over two tables unresolved', Has(R, 'no table: Mixed: the calc code reads 2 tables: ORDERS TOOLS'), O);
    FRec.Add('O6a calc reading a computed column', Has(R, 'no table: Comp: the calc code reads Dbl, which has no table'), O);
    FRec.Add('O6b calc nobody assigns', Has(R, 'no table: NoCode: no calc code: qryJCalcFields does not assign it'), O);
    FRec.Add('O6c calc reading no field', Has(R, 'no table: Const: the calc code reads no field of the dataset'), O);
    FRec.Add('O6d a cycle of calc fields that reads no table field', Has(R, 'no table: Loop1: the calc code reads no table field, only calc fields: Loop2') and
      Has(R, 'no table: Loop2: the calc code reads no table field, only calc fields: Loop1'), O);
    FRec.Add('O6g the condition of an if whose branches assign another field is not read', TT4s.Rx(O, 'insert DL_FIELDS_INFO ORDERS\|SLICE: ') and TT4s.Rx(O, 'insert DL_FIELDS_INFO TOOLS\|OTHER: '), O);
    FRec.Add('O6f a cycle of calc fields over ONE table: that table (survey: cycle guard)', TT4s.Rx(O, 'insert DL_FIELDS_INFO ORDERS\|CYC1: ') and TT4s.Rx(O, 'insert DL_FIELDS_INFO ORDERS\|CYC2: '), O);
    FRec.Add('O6e nothing unresolved is written', not TT4s.Rx(O, 'DL_FIELDS_INFO [A-Z]*\|(MIXED|COMP|NOCODE|CONST|LOOP1|LOOP2|DBL|TNO|BOTH)[ :]'), O);
    FRec.Add('O7a lookup in the table of its key field', TT4s.Rx(O, 'insert DL_FIELDS_INFO ORDERS\|TOOLTXT: [^\n]*FIELD_KIND=3') and TT4s.Rx(O, 'SOURCEKEY=TOOLID; DESTKEY=ID; DESTVALUE=NAME; DESTTABLE=TOOLS'), O);
    FRec.Add('O7b key fields in two tables', Has(R, 'no table: Both: the key fields come from 2 tables: ORDERS TOOLS'), O);
    FRec.Add('O8a unqualified column, no schema facts', Has(R, 'no table: Part: not qualified and the repository has no schema facts for ORDERS TOOLS'), O);
    FRec.Add('O8b star column without Origin, no schema facts', Has(R, 'no table: ID: not qualified and the repository has no schema facts for ORDERS TOOLS'), O);
    FRec.Add('O8c bare Origin, no schema facts', Has(R, 'no table: Code: not qualified and the repository has no schema facts for ORDERS TOOLS'), O);
    FRec.Add('O9a event code of the same table stored with macros', TT4s.Rx(O, 'ORDERS\|QTY: [^\n]*ONGETTEXT_BODY=Text := \{\{ID\}\}\.AsString \+ Sender\.AsString;'), O);
    FRec.Add('O9b event code reading another table BLOCKED', TT4s.Rx(O, 'TOOLS\|NAME ONGETTEXT_BODY: [^\n]*\n  BLOCKED: the code reads fields of another table: OQ \(ORDERS\)'), O);
    FRec.Add('O10a JOIN dataset line', Has(R, 'dataset uJoin.dfm qryJ (TFDQuery) -> JOIN ORDERS TOOLS: 8 data, 13 calc, 2 lookup, 0 internal-calc, 0 aggregate') and
      Has(R, 'dataset uJoin.dfm qryStar (TQuery) -> JOIN ORDERS TOOLS: 6 data'), O);
    FRec.Add('O10b a join is not unresolved', Has(R, 'total 5 datasets, 0 unresolved;'), O);
    FRec.Add('O10c joins summary line', Has(R, 'joins: 3 datasets; 7 calc, 1 lookup, 10 data fields with a table; 13 without'), O);
    var J: TRun:= Dfm(Fx, Dfmf, X, ['--json']);
    var OkJ: Boolean:= False;
    var B: Integer:= J.Out.IndexOf('{');
    var Jv: TJSONValue:= (if B >= 0 then TJSONObject.ParseJSONValue(J.Out.Substring(B)) else nil);
    try
      if Jv <> nil then
      begin
        var Ds: TJSONValue:= Jv.FindValue('datasets');
        var Jd: TJSONValue:= nil;
        if Ds is TJSONArray then
          for var D: TJSONValue in TJSONArray(Ds) do
            if (Jd = nil) and (D.GetValue<string>('dataset', '') = 'qryJ') then
              Jd:= D;
        if Jd <> nil then
        begin
          var Jn: string:= '';
          var Ja: TJSONValue:= Jd.FindValue('join');
          if Ja is TJSONArray then
            for var T: TJSONValue in TJSONArray(Ja) do
              Jn:= Jn + (if Jn = '' then '' else ' ') + T.Value;
          var Mixed: Integer:= 0;
          var Nt: TJSONValue:= Jd.FindValue('noTable');
          if Nt is TJSONArray then
            for var E: TJSONValue in TJSONArray(Nt) do
              if (E.GetValue<string>('field', '') = 'Mixed') and E.GetValue<string>('why', '').StartsWith('the calc code reads 2 tables', True) then
                Inc(Mixed);
          OkJ:= (Jn = 'ORDERS TOOLS') and (Mixed = 1) and (Jv.GetValue<Integer>('totals.joins.datasets', -1) = 3) and (Jv.GetValue<Integer>('totals.joins.calc', -1) = 7) and  // dl:ok magic-literal@1b64 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
            (Jv.GetValue<Integer>('totals.joins.without', -1) = 13);  // dl:ok magic-literal@acf5 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
        end;
      end;
    finally
      Jv.Free;
    end;
    FRec.Add('O10d --json: join tables, noTable reasons, totals', OkJ, J.Out);
    var Z: string:= NewRepo(Fx, 'z.dlrepo');
    TFile.WriteAllText(Fx.P('s.sql'), Ddl, TEncoding.ASCII);
    Run(Fx, ['repo', 'seed-fb', '--ddl', Fx.P('s.sql'), '--repo', Z, '--apply']);
    var S: TRun:= Dfm(Fx, Dfmf, Z, []);
    FRec.Add('O8d unqualified column: the one FROM table that has it', not Has(S, 'no table: Part:') and
      Has(S, 'qryJ (TFDQuery) -> JOIN ORDERS TOOLS: 8 data, 13 calc, 2 lookup, 0 internal-calc, 0 aggregate'#10'  no table column: Dbl, TNo, Comp,'), S.Out);
    FRec.Add('O8g with schema keys the two-table calc Mixed is placed through an offered FORM relation, all unchecked',
      TT4s.Rx(S.Out, '(?m)^\[\d+\] insert DL_RELATIONS ORDERS_TOOLS:  -> ORDERS > TOOLS; SOURCE=FORM; PARENT_KEY=PK_T; IS_DEFAULT=False; COLUMNS=TOOLID=ID\r?\n  \(unchecked\)') and
      TT4s.Rx(S.Out, '(?m)^\[\d+\] insert DL_FIELDS_INFO ORDERS\|MIXED: [^\n]*\{\{TOOLS\.NAME\}\}[^\n]*\r?\n  \(unchecked\)') and
      TT4s.Rx(S.Out, '(?m)^\[\d+\] insert DL_FIELD_INPUTS ORDERS\|MIXED\|\|TOOLS:  -> PATH=ORDERS_TOOLS; TARGET_TABLE=TOOLS \(rule form\)\r?\n  \(unchecked\)'), S.Out);
    FRec.Add('O8e bare Origin and a star column: the one table that has it', not Has(S, 'no table: Code:') and TT4s.Rx(S.Out, 'qryStar \(TQuery\) -> [^\n]*\n  no table column: ID\n'), S.Out);
    FRec.Add('O8f a star column in two tables without Origin: ambiguous, not picked', Has(S, 'no table: ID: ID is in 2 tables of the FROM: ORDERS TOOLS'), S.Out);
    TT4s.CopyTop(Fx, 'tests\fixtures\fieldrepo\dfmread', 'old');
    var U: TRun:= Dfm(Fx, Fx.P('old') + '\uOrders.dfm', NewRepo(Fx, 'u.dlrepo'), []);
    FRec.Add('O11 uOrders qryJoin is a JOIN; its calc field without code is reported', Has(U, 'qryJoin (TQuery) -> JOIN ORDERS TOOLS: 1 data, 1 calc') and
      Has(U, 'no table: Calc: no calc code: the dataset has no OnCalcFields') and Has(U, 'total 6 datasets, 0 unresolved;') and Has(U, 'dataset homes: 1 datasets with no table, 1 fields'), U.Out);
    FRec.Add('O12 dry run: exit 0', (R.Code = 0) and (S.Code = 0) and (U.Code = 0), IntToStr(R.Code) + ' ' + IntToStr(S.Code) + ' ' + IntToStr(U.Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5V1541OriginTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5V1541OriginTest.T1V1541OriginCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1541OriginCheck', ['O1a alias and table qualifier', 'O1b quoted table name as qualifier ("Tools.DB".Price)',
    'O1c Origin "X.DB".COL, ALIAS."X.DB".COL, X.DB.COL under a star: only Code, ID, Part lack a table', 'O1d unquoted Origin X.DB.COL',
    'O1f a repeated column name gets the suffix _1 in list order', 'O1e a computed item has no table', 'O2a join: select list vs Origin = conflict',
    'O2b single table: the conflict is reported too', 'O3a calc of one table, column macro', 'O3b calc of the other table', 'O5 calc over another calc field: fixpoint',
    'O4 calc over two tables unresolved', 'O6a calc reading a computed column', 'O6b calc nobody assigns', 'O6c calc reading no field',
    'O6d a cycle of calc fields that reads no table field', 'O6g the condition of an if whose branches assign another field is not read',
    'O6f a cycle of calc fields over ONE table: that table (survey: cycle guard)', 'O6e nothing unresolved is written', 'O7a lookup in the table of its key field',
    'O7b key fields in two tables', 'O8a unqualified column, no schema facts', 'O8b star column without Origin, no schema facts', 'O8c bare Origin, no schema facts',
    'O9a event code of the same table stored with macros', 'O9b event code reading another table BLOCKED', 'O10a JOIN dataset line', 'O10b a join is not unresolved',
    'O10c joins summary line', 'O10d --json: join tables, noTable reasons, totals', 'O8d unqualified column: the one FROM table that has it',
    'O8g with schema keys the two-table calc Mixed is placed through an offered FORM relation, all unchecked', 'O8e bare Origin and a star column: the one table that has it',
    'O8f a star column in two tables without Origin: ambiguous, not picked', 'O11 uOrders qryJoin is a JOIN; its calc field without code is reported', 'O12 dry run: exit 0']);
  TDUnitX.RegisterTestFixture(TDLT4bs5V1541OriginTest);

end.
