unit DLT.T3s9.V165Ch1aContainerMap;

/// <summary>Twin of run_v165_CH1a_container_map.ps1 (1.65 lane CH1a): `ask container-map`, the project-wide Spring4D container chart, on tests\fixtures\v165\CH1a: 5 interfaces in their pinned states (ISvcA ok, ISvcB mixed-lifetime, ISvcC unregistered, ISvcD unused, ISvcE unbound), the meta counts, the dot (state colours, 4 registration + 5 resolve edges, notes), the csv, the clickable flag, and the five controls (PC-1 .. PC-5).</summary>
/// <remarks>14 runner checks -> 14 tests, 1:1 (ids = the runner's Check names). The runner's -ExpectRed arm (a BASE engine must refuse the question) is a mode switch for an engine the lane does not have, not a Check line, and is not twinned. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go, stdout and stderr merged as the runner's 2&gt;&amp;1); the variants are fixture copies under the scratch folder (DLT.T3s5b.Common TT3s5bTx.NewVariant). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_CH1a_container_map.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165Ch1aContainerMapTest = class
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
    procedure T1ContainerMapCheck(const pId: string);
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
  FIXTURE_REL = 'tests\fixtures\v165\CH1a';
  NODI_REL = 'tests\fixtures\v165\CH1a-nodi';
  ID_EXIT = 'container-map exits 0';
  ID_STATES = 'interface states equal the pinned table';
  ID_META = 'meta counts pinned (5 interfaces, 4 regs, 5 sites, 2+1 units, one of each state, 1 unbound call, 1 generic)';
  ID_COLORS = 'dot: ISvcC node is red (#F4B6BC), ISvcB orange (#FBD9B5), ISvcD grey (#EEF0F3), ISvcE yellow (#FFF4CC), ISvcA green (#E2F1EF)';
  ID_EDGES = 'dot: 4 registration edges, 5 resolve edges';
  ID_ROWS = 'dot: registration rows carry the lifetime, resolve rows the routine';
  ID_NOTES = 'dot: the not-drawn notes name the unbound call and the generic resolve';
  ID_CSV = 'csv: ISvcB 2 registrations in CMConfig;CMConfig2, lifetimes singleton;transient, 1 resolve in CMUse';
  ID_CLICK = 'every drawn row and linked interface is clickable';
  ID_PC3 = 'PC-3 the state comparer rejects the table with ISvcC changed';
  ID_PC4 = 'PC-4 --cap 2 draws ISvcA and ISvcB only, Hidden=3, csv keeps 5';
  ID_PC1 = 'PC-1 variant registering ISvcC: ISvcC ok, Unregistered=0';
  ID_PC2 = 'PC-2 variant TSvcB2 transient: ISvcB ok, MixedLifetimes=0';
  ID_PC5 = 'PC-5 an index without container code is refused (NO DI registrations)';
  CAP_DRAWN = 2;
  CAP_HIDDEN = 3;
  FIVE = 5;

/// <summary>The runner's Ask: `ask container-map --target project --db --plain --out-root OUT [extra]`.</summary>
function Ask(pFx: TC4Fx; const pDb, pOut: string; const pExtra: TArray<string>): TDLProcResult;
begin
  var A: TArray<string>:= ['ask', 'container-map', '--target', 'project', '--db', pDb, '--plain', '--out-root', pOut];
  Result:= TT3.Go(pFx, A + pExtra);
end;

/// <summary>The runner's Index-Fixture; a failing index stops the whole script (the runner throws).</summary>
procedure IndexFixture(pFx: TC4Fx; const pDir, pDb: string);
begin
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pDir, '--db', pDb]);
  if R.ExitCode <> 0 then
    raise EInOutError.Create('index failed: ' + R.Both);
end;

/// <summary>The runner's Read-States: interface -> state from the newest container_map.csv, as 'iface=state' pairs sorted.</summary>
function ReadStates(const pOut: string): TArray<string>;
begin
  Result:= nil;
  var Rows: TArray<TArray<string>>:= TT9.Csv(TT9.Newest(pOut, 'container_map.csv'));
  for var I: Integer:= 1 to High(Rows) do
    Result:= Result + [TT9.Cell(Rows, I, 'interface') + '=' + TT9.Cell(Rows, I, 'state')];
  TArray.Sort<string>(Result);
end;

function StatesText(const pStates: TArray<string>): string;
begin
  Result:= string.Join(' ', pStates);
end;

function SameStates(const pGot: TArray<string>; const pWant: TArray<string>): Boolean;
begin
  Result:= StatesText(pGot) = StatesText(pWant);
end;

/// <summary>The newest dot file text under a folder.</summary>
function DotOf(const pOut: string): string;
begin
  var F: string:= TT9.Newest(pOut, '*.dot');
  Result:= (if F = '' then '' else TFile.ReadAllText(F, TEncoding.UTF8));
end;

/// <summary>New-Variant of the runner: a copy of the fixture with one text replaced.</summary>
function Variant(pFx: TC4Fx; const pTag, pFile, pOld, pNew: string): string;
begin
  if not TT3s5bTx.NewVariant(pFx, TDLPaths.Repo(FIXTURE_REL), pTag, [TT3s5bTx.Ed(pFile, pOld, pNew)], Result) then
    raise EArgumentException.Create('variant edit: ''' + pOld + ''' not in ' + pFile);
end;

procedure TDLT3s9V165Ch1aContainerMapTest.SetupFixture;  // dl:ok cyclomatic-complexity@70fe -- REVIEWED 2026-12-06 DTEST3: one runner script transcribed check for check; each check id maps to one Add in run order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9ch1a');
  try
    var Fix: string:= TDLPaths.Repo(FIXTURE_REL);
    var Db: string:= Fx.P('ch1a.sqlite');
    IndexFixture(Fx, Fix, Db);
    var Want: TArray<string>:= ['ISvcA=ok', 'ISvcB=mixed-lifetime', 'ISvcC=unregistered', 'ISvcD=unused', 'ISvcE=unbound'];
    var O1: string:= Fx.P('m1');
    var R: TDLProcResult:= Ask(Fx, Db, O1, nil);
    FRec.Add(ID_EXIT, R.ExitCode = 0, R.Both);
    var Got: TArray<string>:= ReadStates(O1);
    FRec.Add(ID_STATES, SameStates(Got, Want), StatesText(Got));
    FRec.Add(ID_META, (TT9.MetaInt(O1, 'Interfaces') = FIVE) and (TT9.MetaInt(O1, 'Registrations') = 4) and (TT9.MetaInt(O1, 'ResolveSites') = FIVE) and  // dl:ok boolean-expression-complexity@5b51, magic-literal@5b51 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed; REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      (TT9.MetaInt(O1, 'RegisteringUnits') = 2) and (TT9.MetaInt(O1, 'ResolvingUnits') = 1) and (TT9.MetaInt(O1, 'Unregistered') = 1) and
      (TT9.MetaInt(O1, 'Unbound') = 1) and (TT9.MetaInt(O1, 'MixedLifetimes') = 1) and (TT9.MetaInt(O1, 'Unused') = 1) and
      (TT9.MetaInt(O1, 'UnboundRegistrations') = 1) and (TT9.MetaInt(O1, 'GenericResolves') = 1) and (TT9.MetaInt(O1, 'Hidden') = 0), TT9.MetaText(O1));
    var Dot: string:= DotOf(O1);
    FRec.Add(ID_COLORS, C4Rx(Dot, 'fillcolor="#F4B6BC"[^\]]*label="ISvcC\\n') and C4Rx(Dot, 'fillcolor="#FBD9B5"[^\]]*label="ISvcB\\n') and
      C4Rx(Dot, 'fillcolor="#EEF0F3"[^\]]*label="ISvcD\\n') and C4Rx(Dot, 'fillcolor="#FFF4CC"[^\]]*label="ISvcE\\n') and
      C4Rx(Dot, 'fillcolor="#E2F1EF"[^\]]*label="ISvcA\\n'));
    var RegEdges: Integer:= C4Cnt(Dot, '(?m)^\s+r\d+:p\d+ -> i\d+ ');
    var ResEdges: Integer:= C4Cnt(Dot, '(?m)^\s+i\d+ -> u\d+:p\d+ ');
    FRec.Add(ID_EDGES, (RegEdges = 4) and (ResEdges = FIVE), Format('reg=%d res=%d', [RegEdges, ResEdges]));  // dl:ok magic-literal@0cfa -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_ROWS, C4Rx(Dot, 'TSvcB2 -&gt; ISvcB') and C4Rx(Dot, 'singleton') and C4Rx(Dot, 'CMUse\.UseA'));
    FRec.Add(ID_NOTES, C4Rx(Dot, '1 registration call\(s\) the index could not bind') and C4Rx(Dot, '1 resolve\(s\) of a generic type parameter'));
    var Csv: TArray<TArray<string>>:= TT9.Csv(TT9.Newest(O1, 'container_map.csv'));
    var B: Integer:= 0;
    for var I: Integer:= 1 to High(Csv) do
      if TT9.Cell(Csv, I, 'interface') = 'ISvcB' then
        B:= I;
    FRec.Add(ID_CSV, (B > 0) and (TT9.Cell(Csv, B, 'registrations') = '2') and (TT9.Cell(Csv, B, 'lifetimes') = 'singleton;transient') and  // dl:ok boolean-expression-complexity@b4e1 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      (TT9.Cell(Csv, B, 'registered_in') = 'CMConfig;CMConfig2') and (TT9.Cell(Csv, B, 'resolve_sites') = '1') and (TT9.Cell(Csv, B, 'resolved_in') = 'CMUse'),
      'row=' + IntToStr(B));
    FRec.Add(ID_CLICK, TT9.MetaFlag(O1, 'AllClickable', True), TT9.MetaText(O1));

    // PC-3: the comparer must reject a wrong table
    var Bad: TArray<string>:= ['ISvcA=ok', 'ISvcB=mixed-lifetime', 'ISvcC=ok', 'ISvcD=unused', 'ISvcE=unbound'];
    FRec.Add(ID_PC3, not SameStates(Got, Bad));

    // PC-4: the cap
    var O2: string:= Fx.P('m2');
    R:= Ask(Fx, Db, O2, ['--cap', IntToStr(CAP_DRAWN)]);
    var Dot2: string:= DotOf(O2);
    FRec.Add(ID_PC4, (R.ExitCode = 0) and (TT9.MetaInt(O2, 'Hidden') = CAP_HIDDEN) and C4Rx(Dot2, 'label="ISvcA\\n') and C4Rx(Dot2, 'label="ISvcB\\n') and  // dl:ok boolean-expression-complexity@b257 -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
      not C4Rx(Dot2, 'label="ISvcC\\n') and (Length(ReadStates(O2)) = FIVE), TT9.MetaText(O2));

    // PC-1: registering ISvcC
    var V1: string:= Variant(Fx, 'fxv1', 'CMConfig2.pas', 'Implements<ISvcB>.AsSingleton;', 'Implements<ISvcB>.AsSingleton;'#13#10'  GlobalContainer.RegisterType<TSvcA>.Implements<ISvcC>;');
    var Dbv1: string:= Fx.P('ch1av1.sqlite');
    IndexFixture(Fx, V1, Dbv1);
    var O3: string:= Fx.P('m3');
    Ask(Fx, Dbv1, O3, nil);
    FRec.Add(ID_PC1, TT9.Has(ReadStates(O3), 'ISvcC=ok') and (TT9.MetaInt(O3, 'Unregistered') = 0), StatesText(ReadStates(O3)));

    // PC-2: one lifetime for ISvcB
    var V2: string:= Variant(Fx, 'fxv2', 'CMConfig2.pas', 'Implements<ISvcB>.AsSingleton;', 'Implements<ISvcB>.AsTransient;');
    var Dbv2: string:= Fx.P('ch1av2.sqlite');
    IndexFixture(Fx, V2, Dbv2);
    var O4: string:= Fx.P('m4');
    Ask(Fx, Dbv2, O4, nil);
    FRec.Add(ID_PC2, TT9.Has(ReadStates(O4), 'ISvcB=ok') and (TT9.MetaInt(O4, 'MixedLifetimes') = 0), StatesText(ReadStates(O4)));

    // PC-5: no container code
    var Dbn: string:= Fx.P('ch1anodi.sqlite');
    IndexFixture(Fx, TDLPaths.Repo(NODI_REL), Dbn);
    R:= Ask(Fx, Dbn, Fx.P('m5'), nil);
    FRec.Add(ID_PC5, (R.ExitCode <> 0) and C4Rx(R.Both, 'NO DI registrations'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165Ch1aContainerMapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165Ch1aContainerMapTest.T1ContainerMapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ContainerMapCheck', [ID_EXIT, ID_STATES, ID_META, ID_COLORS, ID_EDGES, ID_ROWS, ID_NOTES, ID_CSV, ID_CLICK, ID_PC3, ID_PC4, ID_PC1, ID_PC2, ID_PC5]);
  TDUnitX.RegisterTestFixture(TDLT3s9V165Ch1aContainerMapTest);

end.
