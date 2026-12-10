unit DLT.T4fs19.Nitsp;

/// <summary>Twin of run_v156_NITSP.ps1 (1.56 NITS-P, REV-1 nits 11 and 14): N14 the indexer emits identical ds_field_accesses / loop_facts / data_flows rows (with a base engine; VACUITY row counts without), N11 the by-routine readers plan with an index (EXPLAIN QUERY PLAN on a copy of an indexed DB, with SCAN controls), N11b the store self-check exits 0.</summary>
/// <remarks>Twin of run_v156_NITSP.ps1, check for check: the four fixtures are indexed by the SPAWNED private engine (TT3.Go), the three VACUITY rows, the nine plan variants, the two positive controls and the store self-check (DRAGLINT_TEST_V156_STORE=1 around the index call) are the runner's checks with the same conditions. The runner's -BaseExe arm (N14 "identical to base", 12 checks) runs here exactly when the environment variable DLTESTER_BASE_EXE names a base engine, as it runs only when -BaseExe is given; with none it is the SKIP arm and has no ids. Scratch folders come from TC4Fx. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_NITSP.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19NitspTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19NitspCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

type
  /// <summary>One reader query variant.</summary>
  TVariant = record
    /// <summary>Variant label.</summary>
    Name: string;
    /// <summary>The SELECT whose plan is checked.</summary>
    Sql: string;
  end;

  /// <summary>One emitted-rows dump of the N14 base comparison.</summary>
  TDump = record
    /// <summary>Dump label.</summary>
    Key: string;
    /// <summary>The SELECT.</summary>
    Sql: string;
  end;

const
  Fixtures: array[0..3] of string = ('b14', 'v156-extb1', 'v156-extb2', 'v156-fa1');
  Dumps: array[0..2] of TDump = (
    (Key: 'ds'; Sql: 'SELECT * FROM ds_field_accesses ORDER BY file_id, ordinal'),
    (Key: 'loop'; Sql: 'SELECT * FROM loop_facts ORDER BY file_id, ordinal'),
    (Key: 'flow'; Sql: 'SELECT * FROM data_flows ORDER BY 1'));
  Variants: array[0..8] of TVariant = (
    (Name: 'ds file'; Sql: 'SELECT * FROM ds_field_accesses WHERE file_id = 1 ORDER BY file_id, ordinal'),
    (Name: 'ds routine'; Sql: 'SELECT * FROM ds_field_accesses WHERE symbol_id = 1 ORDER BY file_id, ordinal'),
    (Name: 'ds both'; Sql: 'SELECT * FROM ds_field_accesses WHERE file_id = 1 AND symbol_id = 1 ORDER BY file_id, ordinal'),
    (Name: 'loop file'; Sql: 'SELECT * FROM loop_facts WHERE file_id = 1 ORDER BY file_id, ordinal'),
    (Name: 'loop routine'; Sql: 'SELECT * FROM loop_facts WHERE symbol_id = 1 ORDER BY file_id, ordinal'),
    (Name: 'loop both'; Sql: 'SELECT * FROM loop_facts WHERE file_id = 1 AND symbol_id = 1 ORDER BY file_id, ordinal'),
    (Name: 'edges caller'; Sql: 'SELECT * FROM indirect_edges WHERE caller_symbol_id = 1 ORDER BY id'),
    (Name: 'edges target'; Sql: 'SELECT * FROM indirect_edges WHERE target_symbol_id = 1 ORDER BY id'),
    (Name: 'edges both'; Sql: 'SELECT * FROM indirect_edges WHERE caller_symbol_id = 1 AND target_symbol_id = 1 ORDER BY id'));
  BaseEnv = 'DLTESTER_BASE_EXE';

/// <summary>The base engine of the runner's -BaseExe parameter ('' when none: the SKIP arm).</summary>
function BaseExe: string;
begin
  Result:= System.SysUtils.GetEnvironmentVariable(BaseEnv);
end;

/// <summary>The first cell of the first row of a one-number query; -1 when the query fails (Lane-Count).</summary>
function Num(pFx: TC4Fx; const pDb, pQuery: string): Integer;
begin
  var R: TTwinRows:= TT3.Sql(pFx, pDb, pQuery);
  Result:= (if (Length(R.Rows) > 0) and (Length(R.Rows[0]) > 0) then StrToIntDef(R.Rows[0][0], -1) else -1);
end;

/// <summary>The EXPLAIN QUERY PLAN rows of a query, each row's cells joined by a space and the rows by " | "; empty when the query fails.</summary>
function Plan(pFx: TC4Fx; const pDb, pSql: string): string;
begin
  Result:= '';
  var R: TTwinRows:= TT3.Sql(pFx, pDb, 'EXPLAIN QUERY PLAN ' + pSql);
  for var Row: TArray<string> in R.Rows do
    Result:= Result + (if Result = '' then '' else ' | ') + string.Join(' ', Row);
end;

/// <summary>The rows array of `sql --json` run by an engine as compact JSON text (Lane-Raw + ConvertTo-Json); '' when the query fails or prints no JSON (the runner's $null).</summary>
function RowsJson(const pExe, pDb, pQuery, pCwd: string; out pCount: Integer): string;
begin
  Result:= '';
  pCount:= -1;
  var R: TDLProcResult:= TDLProcess.Run(pExe, ['sql', '--query', pQuery, '--db', pDb, '--json'], pCwd);
  if (R.ExitCode <> 0) or (R.StdOut = '') then
    Exit;
  var B: Integer:= R.StdOut.IndexOf('{');
  var J: TJSONValue:= (if B < 0 then nil else TJSONObject.ParseJSONValue(R.StdOut.Substring(B)));
  try
    if J = nil then
      Exit;
    var Rows: TJSONValue:= J.FindValue('rows');
    Result:= (if Rows = nil then '[]' else Rows.ToJSON);
    pCount:= (if Rows is TJSONArray then TJSONArray(Rows).Count else 0);
  finally
    J.Free;
  end;
end;

/// <summary>The N14 arm: every fixture's three dumps from the engine under test and from the base engine are identical (the scratch folder name masked).</summary>
procedure BaseArm(pFx: TC4Fx; pRec: TC4Rec; const pName: string);
begin
  var Db: string:= pFx.P(pName + '.sqlite');
  pFx.CopyFixture('tests\fixtures\' + pName, 'fxb-' + pName);
  var DbB: string:= pFx.P(pName + '-base.sqlite');
  var RcB: Integer:= TDLProcess.Run(BaseExe, ['index', pFx.P('fxb-' + pName), '--db', DbB], pFx.Work).ExitCode;
  for var D: TDump in Dumps do
  begin
    var CntA: Integer;
    var CntB: Integer;
    var Ja: string:= RowsJson(TT3.Exe, Db, D.Sql, pFx.Work, CntA).Replace('fx-' + pName, 'FX');
    var Jb: string:= RowsJson(BaseExe, DbB, D.Sql, pFx.Work, CntB).Replace('fxb-' + pName, 'FX');
    pRec.Add('N14 ' + pName + ' ' + D.Key + ' identical to base', (CntA >= 0) and (CntB >= 0) and (Ja = Jb) and (RcB = 0), '(' + IntToStr(CntA) + ' rows)');
  end;
end;
procedure TDLT4fs19NitspTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19nitsp');
  try
    var NDs: Integer:= 0;
    var NLoop: Integer:= 0;
    var NExc: Integer:= 0;
    var FirstDb: string:= '';
    for var Name: string in Fixtures do
    begin
      if not TDirectory.Exists(TDLPaths.Repo('tests\fixtures\' + Name)) then
      begin
        FRec.Add('fixture ' + Name + ' exists', False, TDLPaths.Repo('tests\fixtures\' + Name));
        Continue;
      end;
      var Db: string:= Fx.P(Name + '.sqlite');
      Fx.CopyFixture('tests\fixtures\' + Name, 'fx-' + Name);
      var Rc: Integer:= TT3.Go(Fx, ['index', Fx.P('fx-' + Name), '--db', Db]).ExitCode;
      FRec.Add('N14 ' + Name + ' indexed', Rc = 0, '(rc ' + IntToStr(Rc) + ')');
      if FirstDb = '' then
        FirstDb:= Db;
      Inc(NDs, Max(0, Num(Fx, Db, 'SELECT COUNT(*) FROM ds_field_accesses')));
      Inc(NLoop, Max(0, Num(Fx, Db, 'SELECT COUNT(*) FROM loop_facts')));
      Inc(NExc, Max(0, Num(Fx, Db, 'SELECT COUNT(*) FROM data_flows WHERE src_kind = ''except''')));
      if BaseExe <> '' then
        BaseArm(Fx, FRec, Name);
    end;
    FRec.Add('VACUITY N14 fixtures hold ds_field_accesses rows', NDs > 0, '(' + IntToStr(NDs) + ')');
    FRec.Add('VACUITY N14 fixtures hold loop_facts rows', NLoop > 0, '(' + IntToStr(NLoop) + ')');
    FRec.Add('VACUITY N14 fixtures hold data_flows rows of src_kind except', NExc > 0, '(' + IntToStr(NExc) + ')');

    // N11: query plans on a COPY of an indexed DB
    var PlanDb: string:= Fx.P('plan-copy.sqlite');
    TFile.Copy(FirstDb, PlanDb, True);
    for var V: TVariant in Variants do
    begin
      var P: string:= Plan(Fx, PlanDb, V.Sql);
      FRec.Add('N11 plan ' + V.Name + ' uses an index', (P <> '') and TRegEx.IsMatch(P, 'USING (COVERING )?INDEX|PRIMARY KEY', [roIgnoreCase]) and not TRegEx.IsMatch(P, 'SCAN \w+ *(\||$)', [roIgnoreCase]), '(' + P + ')');
    end;
    var OldForm: string:= Plan(Fx, PlanDb, 'SELECT * FROM ds_field_accesses WHERE ((SELECT 0) <= 0 OR file_id = 1) AND ((SELECT 0) <= 0 OR symbol_id = 1) ORDER BY file_id, ordinal');
    FRec.Add('N11 positive control: the OLD (:p <= 0 OR col = :p) form plans as SCAN', (OldForm <> '') and TRegEx.IsMatch(OldForm, 'SCAN ds_field_accesses', [roIgnoreCase]), '(' + OldForm + ')');
    var Ctl: string:= Plan(Fx, PlanDb, 'SELECT * FROM ds_field_accesses WHERE shape = ''x''');
    FRec.Add('N11 positive control: an unindexed predicate plans as SCAN', (Ctl <> '') and TRegEx.IsMatch(Ctl, 'SCAN', [roIgnoreCase]), '(' + Ctl + ')');

    // N11b: readers by routine through the store self-check
    Fx.CopyFixture('tests\fixtures\' + Fixtures[0], 'fx-self');
    SetEnvironmentVariable('DRAGLINT_TEST_V156_STORE', '1');
    try
      var Run: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fx-self'), '--db', Fx.P('self.sqlite')]);
      FRec.Add('N11b store self-check (readers by routine) exits 0, nothing reads back differently', (Run.ExitCode = 0) and not TRegEx.IsMatch(Run.Both, 'reads back differently', [roIgnoreCase]), '(rc ' + IntToStr(Run.ExitCode) + ')');
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_V156_STORE', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs19NitspTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19NitspTest.T1S19NitspCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= nil;
  for var Name: string in Fixtures do
  begin
    Ids:= Ids + ['N14 ' + Name + ' indexed'];
    if BaseExe <> '' then
      for var D: TDump in Dumps do
        Ids:= Ids + ['N14 ' + Name + ' ' + D.Key + ' identical to base'];
  end;
  Ids:= Ids + ['VACUITY N14 fixtures hold ds_field_accesses rows', 'VACUITY N14 fixtures hold loop_facts rows', 'VACUITY N14 fixtures hold data_flows rows of src_kind except'];
  for var V: TVariant in Variants do
    Ids:= Ids + ['N11 plan ' + V.Name + ' uses an index'];
  Ids:= Ids + ['N11 positive control: the OLD (:p <= 0 OR col = :p) form plans as SCAN', 'N11 positive control: an unindexed predicate plans as SCAN',
    'N11b store self-check (readers by routine) exits 0, nothing reads back differently'];
  TC4Registry.Add('T1S19NitspCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs19NitspTest);

end.
