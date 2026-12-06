unit DLT.T3s9.V165Ch1bFieldJourney;

/// <summary>Twin of run_v165_CH1b_field_journey.ps1 (1.65 lane CH1b): `ask field-journey`, one page per database column, on tests\fixtures\v165\CH1b with target ORDERS.STATUS: the pinned stage table (column, dataset, persistent field, controls, writers, reader, field event, save path), the meta counts, the dot (CUSTOMERS rows off the page, dashed unresolved binding, write / read edges, round-trip question, no-schema note), clickable rows, and the controls PC-1 .. PC-6.</summary>
/// <remarks>15 runner checks -> 15 tests, 1:1 (ids = the runner's Check names). The runner's -ExpectRed arm (a BASE engine must refuse the question) is a mode switch, not a Check line, and is not twinned. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go, stdout and stderr merged as the runner's 2&gt;&amp;1); the variants are fixture copies in the scratch folder (DLT.T3s5b.Common TT3s5bTx.NewVariant). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_CH1b_field_journey.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165Ch1bFieldJourneyTest = class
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
    procedure T1FieldJourneyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common,
  DLT.T3s9.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\CH1b';
  TARGET = 'ORDERS.STATUS';
  ID_EXIT = 'field-journey exits 0';
  ID_STAGES = 'stage table equals the pinned journey';
  ID_META = 'meta counts pinned';
  ID_OFF = 'dot: CUSTOMERS rows stay off the page (edtCustStatus, tblCust, TouchCustomer)';
  ID_DASH = 'dot: the unresolved binding is drawn dashed from the column';
  ID_EDGES = 'dot: 2 write edges (orange), 1 read edge (blue)';
  ID_ROUND = 'dot: control rows name the round-trip question for that control';
  ID_NOSCHEMA = 'dot: the column node says no schema snapshot';
  ID_CLICK = 'every drawn row is clickable';
  ID_PC3 = 'PC-3 the stage comparer rejects the table with ShowStatus moved to writer';
  ID_PC4 = 'PC-4 --cap 1: Hidden=4, the csv keeps all 13 rows';
  ID_PC1 = 'PC-1 variant edtCustStatus via dsOrders: Controls=3, OtherBindings=0';
  ID_PC2 = 'PC-2 variant tblCust on ORDERS: Datasets=2, Writers=3, OtherAccesses=0, SaveSteps=3, SaveAll row names tblCust.Post';
  ID_PC5 = 'PC-5 a column nothing reaches is refused';
  ID_PC6 = 'PC-6 a target without a table is refused';
  STAGE_COUNT = 13;
  CAP_HIDDEN = 4;

/// <summary>The runner's Ask: `ask field-journey --target T --db --plain --out-root OUT [extra]`.</summary>
function Ask(pFx: TC4Fx; const pDb, pOut, pTarget: string; const pExtra: TArray<string>): TDLProcResult;
begin
  var A: TArray<string>:= ['ask', 'field-journey', '--target', pTarget, '--db', pDb, '--plain', '--out-root', pOut];
  Result:= TT3.Go(pFx, A + pExtra);
end;

/// <summary>The runner's Index-Fixture; a failing index stops the whole script (the runner throws).</summary>
procedure IndexFixture(pFx: TC4Fx; const pDir, pDb: string);
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pDir, '--db', pDb]);
  if R.ExitCode <> 0 then
    raise EInOutError.Create('index failed: ' + R.Both);
end;

/// <summary>The runner's Read-Stages: 'stage:name' per row of the newest field_journey.csv, sorted.</summary>
function ReadStages(const pOut: string): TArray<string>;
begin
  Result:= nil;
  var Rows: TArray<TArray<string>>:= TT9.Csv(TT9.Newest(pOut, 'field_journey.csv'));
  for var I: Integer:= 1 to High(Rows) do
    Result:= Result + [TT9.Cell(Rows, I, 'stage') + ':' + TT9.Cell(Rows, I, 'name')];
  TArray.Sort<string>(Result);
end;

function SameStages(const pGot, pWant: TArray<string>): Boolean;
begin
  var W: TArray<string>:= Copy(pWant);
  TArray.Sort<string>(W);
  Result:= string.Join('|', pGot) = string.Join('|', W);
end;

function DotOf(const pOut: string): string;
begin
  var F: string:= TT9.Newest(pOut, '*.dot');
  Result:= (if F = '' then '' else TFile.ReadAllText(F, TEncoding.UTF8));
end;

/// <summary>New-Variant of the runner: a copy of every fixture file (the .dfm too) with one text replaced; a missing text raises, as the runner's Edit-File throws.</summary>
function Variant(pFx: TC4Fx; const pTag, pFile, pOld, pNew: string): string;
begin
  Result:= pFx.P(pTag);
  TDirectory.CreateDirectory(Result);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE_REL)) do
    TFile.Copy(F, TPath.Combine(Result, ExtractFileName(F)), True);
  TT3s5bTx.EditFile(TPath.Combine(Result, pFile), pOld, pNew);
end;
procedure TDLT3s9V165Ch1bFieldJourneyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9ch1b');
  try
    var Db: string:= Fx.P('ch1b.sqlite');
    IndexFixture(Fx, TDLPaths.Repo(FIXTURE_REL), Db);
    var Want: TArray<string>:= ['column:ORDERS.STATUS', 'dataset:qryOrders', 'field:qryOrdersSTATUS', 'control:edtStatus', 'control:colStatus',
          'unresolved-control:edtLoose', 'writer:FJData.TFJData.qryOrdersBeforePost', 'writer:FJForm.TFJForm.btnCloseClick',
          'reader:FJForm.TFJForm.ShowStatus', 'field-event:qryOrdersSTATUSValidate', 'save:qryOrdersBeforePost',
          'save:FJForm.TFJForm.btnCloseClick', 'save:FJData.TFJData.SaveAll'];
    var O1: string:= Fx.P('m1');
    var R: TDLProcResult:= Ask(Fx, Db, O1, TARGET, nil);
    FRec.Add(ID_EXIT, R.ExitCode = 0, R.Both);
    var Got: TArray<string>:= ReadStages(O1);
    FRec.Add(ID_STAGES, SameStages(Got, Want), string.Join(' ', Got));
    FRec.Add(ID_META, (TT9.MetaInt(O1, 'Datasets') = 1) and (TT9.MetaInt(O1, 'PersistentFields') = 1) and (TT9.MetaInt(O1, 'Controls') = 2) and  // dl:ok boolean-expression-complexity@2428 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      (TT9.MetaInt(O1, 'UnresolvedBindings') = 1) and (TT9.MetaInt(O1, 'OtherBindings') = 1) and (TT9.MetaInt(O1, 'Readers') = 1) and
      (TT9.MetaInt(O1, 'Writers') = 2) and (TT9.MetaInt(O1, 'OtherAccesses') = 1) and (TT9.MetaInt(O1, 'FieldEvents') = 1) and
      (TT9.MetaInt(O1, 'SaveSteps') = 3) and TT9.MetaFlag(O1, 'SchemaColumn', False) and (TT9.MetaInt(O1, 'Hidden') = 0), TT9.MetaText(O1));  // dl:ok magic-literal@b77b -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    var Dot: string:= DotOf(O1);
    FRec.Add(ID_OFF, (Dot <> '') and not C4Rx(Dot, 'edtCustStatus') and not C4Rx(Dot, 'tblCust') and not C4Rx(Dot, 'TouchCustomer'));
    FRec.Add(ID_DASH, C4Rx(Dot, '(?m)^\s+col -> \w+:p\d+ \[[^\]]*style=dashed'));
    FRec.Add(ID_EDGES, (C4Cnt(Dot, 'label="write"') = 2) and (C4Cnt(Dot, 'label="read"') = 1));
    FRec.Add(ID_ROUND, C4Rx(Dot, 'ask round-trip --target FJForm\.edtStatus'));
    FRec.Add(ID_NOSCHEMA, C4Rx(Dot, 'no Firebird schema snapshot'));
    FRec.Add(ID_CLICK, TT9.MetaFlag(O1, 'AllClickable', True), TT9.MetaText(O1));

    // PC-3: the comparer must reject a wrong table
    var Bad: TArray<string>:= nil;
    for var S: string in Want do
      if S <> 'reader:FJForm.TFJForm.ShowStatus' then
        Bad:= Bad + [S];
    Bad:= Bad + ['writer:FJForm.TFJForm.ShowStatus'];
    FRec.Add(ID_PC3, not SameStages(Got, Bad));

    // PC-4: the cap
    var O2: string:= Fx.P('m2');
    R:= Ask(Fx, Db, O2, TARGET, ['--cap', '1']);
    FRec.Add(ID_PC4, (R.ExitCode = 0) and (TT9.MetaInt(O2, 'Hidden') = CAP_HIDDEN) and (Length(ReadStages(O2)) = STAGE_COUNT), TT9.MetaText(O2));

    // PC-1: edtCustStatus through dsOrders
    var V1: string:= Variant(Fx, 'fxv1', 'FJForm.dfm', 'DataSource = FJData.dsCust', 'DataSource = FJData.dsOrders');
    var Dbv1: string:= Fx.P('ch1bv1.sqlite');
    IndexFixture(Fx, V1, Dbv1);
    var O3: string:= Fx.P('m3');
    Ask(Fx, Dbv1, O3, TARGET, nil);
    FRec.Add(ID_PC1, (TT9.MetaInt(O3, 'Controls') = 3) and (TT9.MetaInt(O3, 'OtherBindings') = 0), TT9.MetaText(O3));  // dl:ok magic-literal@8077 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins

    // PC-2: tblCust reads ORDERS
    var V2: string:= Variant(Fx, 'fxv2', 'FJData.dfm', 'TableName = ''CUSTOMERS''', 'TableName = ''ORDERS''');
    var Dbv2: string:= Fx.P('ch1bv2.sqlite');
    IndexFixture(Fx, V2, Dbv2);
    var O4: string:= Fx.P('m4');
    Ask(Fx, Dbv2, O4, TARGET, nil);
    var Csv: TArray<TArray<string>>:= TT9.Csv(TT9.Newest(O4, 'field_journey.csv'));
    var SaveRow: Integer:= 0;
    for var I: Integer:= 1 to High(Csv) do
      if (TT9.Cell(Csv, I, 'stage') = 'save') and (TT9.Cell(Csv, I, 'name') = 'FJData.TFJData.SaveAll') then
        SaveRow:= I;
    FRec.Add(ID_PC2, (TT9.MetaInt(O4, 'Datasets') = 2) and (TT9.MetaInt(O4, 'Writers') = 3) and (TT9.MetaInt(O4, 'OtherAccesses') = 0) and  // dl:ok boolean-expression-complexity@31f6, magic-literal@31f6 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed; REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      (TT9.MetaInt(O4, 'SaveSteps') = 3) and (SaveRow > 0) and C4Rx(TT9.Cell(Csv, SaveRow, 'detail'), 'tblCust\.Post'), TT9.MetaText(O4));  // dl:ok magic-literal@bcda -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins

    // PC-5 / PC-6: refusals
    R:= Ask(Fx, Db, Fx.P('m5'), 'ORDERS.NOPE', nil);
    FRec.Add(ID_PC5, (R.ExitCode <> 0) and C4Rx(R.Both, 'nothing in this index'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    R:= Ask(Fx, Db, Fx.P('m6'), 'STATUS', nil);
    FRec.Add(ID_PC6, (R.ExitCode <> 0) and C4Rx(R.Both, 'TABLE\.FIELD'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165Ch1bFieldJourneyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165Ch1bFieldJourneyTest.T1FieldJourneyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FieldJourneyCheck', [ID_EXIT, ID_STAGES, ID_META, ID_OFF, ID_DASH, ID_EDGES, ID_ROUND, ID_NOSCHEMA, ID_CLICK, ID_PC3, ID_PC4, ID_PC1, ID_PC2, ID_PC5, ID_PC6]);
  TDUnitX.RegisterTestFixture(TDLT3s9V165Ch1bFieldJourneyTest);

end.
