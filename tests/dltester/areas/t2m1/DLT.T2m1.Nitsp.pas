unit DLT.T2m1.Nitsp;

/// <summary>Twin of run_v156_NITSP.ps1: the by-routine readers plan with an index (EXPLAIN QUERY PLAN on a copy of an indexed DB, with SCAN controls) and the store self-check exits 0. PARTIAL: the -BaseExe emission-identity arm (N14 vs a base engine) has no twin; only its VACUITY row counts run.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_NITSP.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1NitspTest = class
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
    procedure M1NitspCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process;

type
  /// <summary>One reader query variant.</summary>
  TVariant = record
    /// <summary>Variant label.</summary>
    Name: string;
    /// <summary>The SELECT whose plan is checked.</summary>
    Sql: string;
  end;

const
  Fixtures: array[0..3] of string = ('b14', 'v156-extb1', 'v156-extb2', 'v156-fa1');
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

/// <summary>The first cell of the first row of a one-number query; 0 when the query fails.</summary>
function Num(pFx: TC4Fx; const pDb, pQuery: string): Integer;
begin
  var R: TTwinRows:= TTwinKit.Sql(pFx, pDb, pQuery);
  Result:= (if (R.Count > 0) and (Length(R.Rows[0]) > 0) then StrToIntDef(R.Rows[0][0], 0) else 0);
end;

/// <summary>The EXPLAIN QUERY PLAN rows of a query, each row's cells joined by a space and the rows by " | "; empty when the query fails.</summary>
function Plan(pFx: TC4Fx; const pDb, pSql: string): string;
begin
  Result:= '';
  var R: TTwinRows:= TTwinKit.Sql(pFx, pDb, 'EXPLAIN QUERY PLAN ' + pSql);
  for var Row: TArray<string> in R.Rows do
    Result:= Result + (if Result = '' then '' else ' | ') + string.Join(' ', Row);
end;
procedure TDLT2m1NitspTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mnitsp');
  try
    var NDs: Integer:= 0;
    var NLoop: Integer:= 0;
    var NExc: Integer:= 0;
    var FirstDb: string:= '';
    for var Name: string in Fixtures do
    begin
      var Db: string:= Fx.P(Name + '.sqlite');
      Fx.CopyFixture('tests\fixtures\' + Name, 'fx-' + Name);
      FRec.Add('N14 ' + Name + ' indexed', TTwinKit.Eng(Fx, ['index', Fx.P('fx-' + Name), '--db', Db]).ExitCode = 0, 'the scratch index failed');
      if FirstDb = '' then
        FirstDb:= Db;
      Inc(NDs, Num(Fx, Db, 'SELECT COUNT(*) FROM ds_field_accesses'));
      Inc(NLoop, Num(Fx, Db, 'SELECT COUNT(*) FROM loop_facts'));
      Inc(NExc, Num(Fx, Db, 'SELECT COUNT(*) FROM data_flows WHERE src_kind = ''except'''));
    end;
    FRec.Add('VACUITY N14 fixtures hold ds_field_accesses rows', NDs > 0, IntToStr(NDs));
    FRec.Add('VACUITY N14 fixtures hold loop_facts rows', NLoop > 0, IntToStr(NLoop));
    FRec.Add('VACUITY N14 fixtures hold data_flows rows of src_kind except', NExc > 0, IntToStr(NExc));

    // N11: query plans on a COPY of an indexed DB
    var PlanDb: string:= Fx.P('plan-copy.sqlite');
    TFile.Copy(FirstDb, PlanDb, True);
    for var I: Integer:= 0 to High(Variants) do
    begin
      var P: string:= Plan(Fx, PlanDb, Variants[I].Sql);
      FRec.Add('N11 plan ' + Variants[I].Name + ' uses an index', TRegEx.IsMatch(P, 'USING (COVERING )?INDEX|PRIMARY KEY', [roIgnoreCase]) and not TRegEx.IsMatch(P, 'SCAN \w+ *(\||$)', [roIgnoreCase]), P);
    end;
    var OldForm: string:= Plan(Fx, PlanDb, 'SELECT * FROM ds_field_accesses WHERE ((SELECT 0) <= 0 OR file_id = 1) AND ((SELECT 0) <= 0 OR symbol_id = 1) ORDER BY file_id, ordinal');
    FRec.Add('N11 control the OLD form plans as SCAN', OldForm.Contains('SCAN ds_field_accesses'), OldForm);
    var Ctl: string:= Plan(Fx, PlanDb, 'SELECT * FROM ds_field_accesses WHERE shape = ''x''');
    FRec.Add('N11 control an unindexed predicate plans as SCAN', Ctl.Contains('SCAN'), Ctl);

    // N11b: readers by routine through the store self-check
    // SPAWNED, never in-process: the variable registers the self-check hooks for the life of the process, and every later
    // in-process index of the run then wrote a foreign routine id (FOREIGN KEY constraint failed; found by INT-ROLL7).
    Fx.CopyFixture('tests\fixtures\' + Fixtures[0], 'fx-self');
    SetEnvironmentVariable('DRAGLINT_TEST_V156_STORE', '1');
    try
      var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', Fx.P('fx-self'), '--db', Fx.P('self.sqlite')], Fx.Work);
      FRec.Add('N11b store self-check exits 0, nothing reads back differently', (Run.ExitCode = 0) and not Run.Both.Contains('reads back differently'), 'rc ' + IntToStr(Run.ExitCode));
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_V156_STORE', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1NitspTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1NitspTest.M1NitspCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1NitspCheck', ['N14 b14 indexed', 'N14 v156-extb1 indexed', 'N14 v156-extb2 indexed', 'N14 v156-fa1 indexed', 'VACUITY N14 fixtures hold ds_field_accesses rows', 'VACUITY N14 fixtures hold loop_facts rows', 'VACUITY N14 fixtures hold data_flows rows of src_kind except', 'N11 plan ds file uses an index', 'N11 plan ds routine uses an index', 'N11 plan ds both uses an index', 'N11 plan loop file uses an index', 'N11 plan loop routine uses an index', 'N11 plan loop both uses an index', 'N11 plan edges caller uses an index', 'N11 plan edges target uses an index', 'N11 plan edges both uses an index', 'N11 control the OLD form plans as SCAN', 'N11 control an unindexed predicate plans as SCAN', 'N11b store self-check exits 0, nothing reads back differently']);
  TDUnitX.RegisterTestFixture(TDLT2m1NitspTest);

end.