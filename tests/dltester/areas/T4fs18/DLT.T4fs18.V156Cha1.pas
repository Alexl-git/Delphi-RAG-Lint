unit DLT.T4fs18.V156Cha1;

/// <summary>Twin of run_v156_CHA1.ps1: the acceptance runner of lane CHA-1 (1.56), `ask dependency-matrix` and `ask main-sequence` (G-40) on the fixture tests\fixtures\cha1 (UA, UB, UC, UD): the filled cells of the matrix .dot are exactly the unit_uses pairs read from the index by a separate query, Units=4 / Edges=4 / LibraryUnits=2; Ca / Ce / I / A / D per unit equal the hand-computed table, Units=4, OffSequence=1; four positive controls (PC-1 variant with UD using UC gives Edges=5, PC-2 the set comparer rejects a pair set with a pair removed, PC-3 UC types as interfaces give A=1 D=0 OffSequence=0, PC-4 the metric comparer rejects UA with I changed by 0.1); the -ExpectRed arm (base engine refuses both questions as "unknown question").</summary>
/// <remarks>Twin of run_v156_CHA1.ps1, check for check: 10 GREEN labels and the 2-fold RED label of the -ExpectRed arm. The runner's -ExpectRed switch is the environment variable DLT_T4FS18_EXPECTRED=1 (set it with the BASE engine as DLTESTER_ENGINE_EXE); without it the RED arm is SKIPPED as the runner skips it, with it the GREEN arm is skipped as the runner exits after the RED lines. Every engine call is a spawned private-engine process on a scratch DB; ask needs Graphviz dot (env DRAGLINT_DOT, set from DLT.DotExe when found, exactly as the runner needs it). Category T4fs18.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_CHA1.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18Cha1Test = class
  strict private
    FRec: TC4Rec;
    FSkip: TList<string>;
  public
    /// <summary>Runs the runner's script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18Cha1Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  System.Generics.Defaults,
  DLT.DotExe,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs18.H2Common;

const
  ID_RED_DM = 'RED dependency-matrix refused as unknown question';
  ID_RED_MS = 'RED main-sequence refused as unknown question';
  ID_DM_EXIT = 'dependency-matrix exits 0';
  ID_DM_CELLS = 'matrix cells equal unit_uses pairs (*)';
  ID_DM_COUNTS = 'matrix: Units=4, Edges=4, LibraryUnits=2';
  ID_PC2 = 'PC-2 the set comparer rejects the pair set with one pair removed';
  ID_PC1 = 'PC-1 variant (UD also uses UC): Edges=5 and cells equal unit_uses again';
  ID_MS_EXIT = 'main-sequence exits 0';
  ID_MS_TABLE = 'main-sequence: Ca/Ce/I/A/D per unit equal the hand-computed table';
  ID_MS_COUNTS = 'main-sequence: Units=4, OffSequence=1 (UC)';
  ID_PC4 = 'PC-4 the metric comparer rejects UA with I changed by 0.1';
  ID_PC3 = 'PC-3 variant (UC types are interfaces): UC A=1.000 D=0.000, OffSequence=0';
  TOLERANCE = 0.0005;

type
  /// <summary>Ca / Ce / I / A / D of one unit.</summary>
  TMetric = record
    Ca, Ce: Integer;
    I, A, D: Double;
  end;

  /// <summary>The runner's functions over one scratch folder.</summary>
  TCha1Run = class
  strict private
    FFx: TC4Fx;
  public
    constructor Create(pFx: TC4Fx);
    function Ask(const pQuestion, pDb, pOut: string): TDLProcResult;
    function IndexFixture(const pDir, pDb: string): Boolean;
    function MetaOf(const pOut: string; out pJson: TJSONValue): Boolean;
    function Newest(const pOut, pFilter: string): string;
    function SqlCol0(const pDb, pQuery: string): TArray<string>;
    function MatrixPairs(const pOut: string): TArray<string>;
    function IndexPairs(const pDb: string): TArray<string>;
    function ReadMetrics(const pOut: string): TDictionary<string, TMetric>;
  end;

constructor TCha1Run.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
end;

function TCha1Run.Ask(const pQuestion, pDb, pOut: string): TDLProcResult;
begin
  Result:= TT3.Go(FFx, ['ask', pQuestion, '--target', 'project', '--db', pDb, '--plain', '--out-root', pOut]);
end;

function TCha1Run.IndexFixture(const pDir, pDb: string): Boolean;
begin
  System.SysUtils.DeleteFile(pDb);
  Result:=TT3.Go(FFx, ['index', pDir, '--db', pDb]).ExitCode = 0;
end;

function TCha1Run.MetaOf(const pOut: string; out pJson: TJSONValue): Boolean;
begin
  pJson:= nil;
  var M: string:= Newest(pOut, 'meta.json');
  Result:= M <> '';
  if Result then
    pJson:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M));
end;

function TCha1Run.Newest(const pOut, pFilter: string): string;  // dl:ok method-could-be-static@baad -- REVIEWED 2026-12-09 DTEST4F: private helper of the twin runner, instance form kept so the runner state stays reachable
begin
  Result:= '';
  if not TDirectory.Exists(pOut) then Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pOut, pFilter, TSearchOption.soAllDirectories) do
  begin
    var T: TDateTime:= TFile.GetLastWriteTimeUtc(F);
    if (Result = '') or (T >= Best) then
    begin
      Result:= F;
      Best:= T;
    end;
  end;
end;

function TCha1Run.SqlCol0(const pDb, pQuery: string): TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= TT3.Go(FFx, ['sql', '--db', pDb, '--json', '--query', pQuery]);
  var Txt: string:= R.Both;
  var A: Integer:= Txt.IndexOf('{');
  if A < 0 then Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(A));
  try
    if J is TJSONObject then
    begin
      var Rows: TJSONValue:= TJSONObject(J).GetValue('rows');
      if Rows is TJSONArray then
        for var Row: TJSONValue in TJSONArray(Rows) do
          if (Row is TJSONArray) and (TJSONArray(Row).Count > 0) then
            Result:= Result + [TJSONArray(Row).Items[0].Value];
    end;
  finally
    J.Free;
  end;
end;

function TCha1Run.MatrixPairs(const pOut: string): TArray<string>;
begin
  Result:= nil;
  var Dot: string:= Newest(pOut, '*.dot');
  if Dot = '' then Exit;
  for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(Dot), 'TOOLTIP="(\w+) uses (\w+)"') do
    Result:= Result + [M.Groups[1].Value + '>' + M.Groups[2].Value];
end;

function TCha1Run.IndexPairs(const pDb: string): TArray<string>;
begin
  Result:= SqlCol0(pDb, 'SELECT DISTINCT su.qualified_name || ''>'' || tu.qualified_name FROM unit_uses uu JOIN symbols su ON su.file_id = uu.file_id AND su.kind = ''unit'' ' +
    'JOIN symbols tu ON tu.kind = ''unit'' AND LOWER(tu.qualified_name) = LOWER(uu.unit_name) WHERE su.id <> tu.id');
end;

function TCha1Run.ReadMetrics(const pOut: string): TDictionary<string, TMetric>;
begin
  Result:= TDictionary<string, TMetric>.Create(TIStringComparer.Ordinal);
  var Csv: string:= Newest(pOut, 'main_sequence_metrics.csv');
  if Csv = '' then Exit;
  var Lines: TArray<string>:= TFile.ReadAllLines(Csv);
  if Length(Lines) = 0 then Exit;
  var Head: TArray<string>:= Lines[0].Split([',']);
  for var C: Integer:= 0 to High(Head) do
    Head[C]:= Head[C].Trim.Trim(['"']);
  for var L: Integer:= 1 to High(Lines) do
  begin
    if Lines[L].Trim = '' then Continue;
    var Cells: TArray<string>:= Lines[L].Split([',']);
    var Unit_: string:= '';
    var M: TMetric:= Default(TMetric);
    for var C: Integer:= 0 to Min(High(Head), High(Cells)) do
    begin
      var V: string:= Cells[C].Trim.Trim(['"']);
      if SameText(Head[C], 'unit') then Unit_:= V
      else if Head[C] = 'Ca' then M.Ca:= StrToIntDef(V, 0)
      else if Head[C] = 'Ce' then M.Ce:= StrToIntDef(V, 0)
      else if Head[C] = 'I' then M.I:= StrToFloatDef(V, 0, TFormatSettings.Invariant)
      else if Head[C] = 'A' then M.A:= StrToFloatDef(V, 0, TFormatSettings.Invariant)
      else if Head[C] = 'D' then M.D:= StrToFloatDef(V, 0, TFormatSettings.Invariant);
    end;
    Result.AddOrSetValue(Unit_, M);
  end;
end;

/// <summary>One hand-computed row of the runner's table.</summary>
function Mt(pCa, pCe: Integer; pI, pA, pD: Double): TMetric;
begin
  Result.Ca:= pCa;
  Result.Ce:= pCe;
  Result.I:= pI;
  Result.A:= pA;
  Result.D:= pD;
end;

/// <summary>The runner's Same-Set: sorted join compared case-sensitively.</summary>
function SameSet(const pA, pB: TArray<string>): Boolean;
begin
  Result:= TH2s18.Join(TH2s18.Sorted(pA), ';') = TH2s18.Join(TH2s18.Sorted(pB), ';');
end;

/// <summary>The runner's Same-Metrics: same units, Ca / Ce equal, I / A / D within the tolerance.</summary>
function SameMetrics(pGot, pExp: TDictionary<string, TMetric>): Boolean;
begin
  Result:= pGot.Count = pExp.Count;
  if not Result then Exit;
  for var U: string in pExp.Keys do
  begin
    var G: TMetric;
    if not pGot.TryGetValue(U, G) then Exit(False);
    var E: TMetric:= pExp[U];
    if (G.Ca <> E.Ca) or (G.Ce <> E.Ce) then Exit(False);
    if (Abs(G.I - E.I) > TOLERANCE) or (Abs(G.A - E.A) > TOLERANCE) or (Abs(G.D - E.D) > TOLERANCE) then Exit(False);
  end;
end;

/// <summary>An integer member of meta.json's emitter object; -1 when the emitter or the member is absent.</summary>
function EmitInt(pMeta: TJSONValue; const pKey: string): Integer;
begin
  Result:= -1;
  if pMeta is TJSONObject then
  begin
    var E: TJSONValue:= TJSONObject(pMeta).GetValue('emitter');
    if E is TJSONObject then
    begin
      var V: TJSONValue:= TJSONObject(E).GetValue(pKey);
      if V <> nil then
        Result:= StrToIntDef(V.Value, -1);
    end;
  end;
end;

/// <summary>The fixture's four .pas files copied into a variant folder.</summary>
procedure CopyVariant(pFx: TC4Fx; const pSub: string);
begin
  TDirectory.CreateDirectory(pFx.P(pSub));
  for var F: string in TDirectory.GetFiles(pFx.P('fx'), '*.pas') do
    TFile.Copy(F, TPath.Combine(pFx.P(pSub), TPath.GetFileName(F)), True);
end;

/// <summary>Replaces text in a scratch file (the runner's ReadAllText / Replace / WriteAllText ASCII).</summary>
procedure ReplaceIn(const pPath, pOld, pNew: string);
begin
  TFile.WriteAllText(pPath, TFile.ReadAllText(pPath).Replace(pOld, pNew), TEncoding.ASCII);
end;

/// <summary>The runner's -ExpectRed arm: the BASE engine must refuse both questions as "unknown question".</summary>
procedure RedArm(pRec: TC4Rec; pRun: TCha1Run; pFx: TC4Fx; const pDb: string);
begin
  for var Q: string in ['dependency-matrix', 'main-sequence'] do
  begin
    var R: TDLProcResult:= pRun.Ask(Q, pDb, pFx.P('red'));
    pRec.Add('RED ' + Q + ' refused as unknown question', (R.ExitCode <> 0) and R.Both.Contains('unknown question'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
  end;
end;
procedure TDLT4fs18Cha1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TList<string>.Create;
  var Dot: string:= DotExe;
  if (Dot <> '') and (GetEnvironmentVariable('DRAGLINT_DOT') = '') then
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
  var ExpectRed: Boolean:= GetEnvironmentVariable('DLT_T4FS18_EXPECTRED') = '1';
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-cha1');
  var Run: TCha1Run:= TCha1Run.Create(Fx);
  var Meta: TJSONValue:= nil;
  try
    Fx.CopyFixture('tests\fixtures\cha1', 'fx');
    var Db: string:= Fx.P('cha1.sqlite');
    var Ix: Boolean:= Run.IndexFixture(Fx.P('fx'), Db);
    Assert.IsTrue(Ix, 'FATAL: index failed');
    if ExpectRed then
    begin
      FSkip.AddRange([ID_DM_EXIT, ID_DM_CELLS, ID_DM_COUNTS, ID_PC2, ID_PC1, ID_MS_EXIT, ID_MS_TABLE, ID_MS_COUNTS, ID_PC4, ID_PC3]);
      RedArm(FRec, Run, Fx, Db);
      Exit;
    end;
    FSkip.AddRange([ID_RED_DM, ID_RED_MS]);

    // ---- dependency-matrix
    var O1: string:= Fx.P('dm1');
    var R1: TDLProcResult:= Run.Ask('dependency-matrix', Db, O1);
    FRec.Add(ID_DM_EXIT, R1.ExitCode = 0, R1.Both);
    var HasMeta: Boolean:= Run.MetaOf(O1, Meta);
    var Cells: TArray<string>:= Run.MatrixPairs(O1);
    var Real: TArray<string>:= Run.IndexPairs(Db);
    FRec.Add(ID_DM_CELLS, SameSet(Cells, Real) and (Length(Real) = 4), 'cells: ' + TH2s18.Join(Cells, ',') + ' real: ' + TH2s18.Join(Real, ','));  // dl:ok magic-literal@42b4 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add(ID_DM_COUNTS, HasMeta and (EmitInt(Meta, 'Units') = 4) and (EmitInt(Meta, 'Edges') = 4) and (EmitInt(Meta, 'LibraryUnits') = 2), 'meta: ' + (if Meta <> nil then Meta.ToJSON else 'null'));  // dl:ok magic-literal@fd32 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add(ID_PC2, not SameSet(Cells, Copy(Real, 1)));
    FreeAndNil(Meta);

    CopyVariant(Fx, 'fx2');
    ReplaceIn(Fx.P('fx2\UD.pas'), '  UA;', '  UA, UC;');
    var Db2: string:= Fx.P('cha1b.sqlite');
    Assert.IsTrue(Run.IndexFixture(Fx.P('fx2'), Db2), 'FATAL: index failed');
    var O2: string:= Fx.P('dm2');
    Run.Ask('dependency-matrix', Db2, O2);
    HasMeta:= Run.MetaOf(O2, Meta);
    FRec.Add(ID_PC1, HasMeta and (EmitInt(Meta, 'Edges') = 5) and SameSet(Run.MatrixPairs(O2), Run.IndexPairs(Db2)), 'meta: ' + (if Meta <> nil then Meta.ToJSON else 'null'));  // dl:ok magic-literal@e67f -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FreeAndNil(Meta);

    // ---- main-sequence
    var Want: TDictionary<string, TMetric>:= TDictionary<string, TMetric>.Create(TIStringComparer.Ordinal);
    var Bad: TDictionary<string, TMetric>:= TDictionary<string, TMetric>.Create(TIStringComparer.Ordinal);
    var Got: TDictionary<string, TMetric>:= nil;
    var G3: TDictionary<string, TMetric>:= nil;
    try
      Want.Add('UA', Mt(1, 2, 0.667, 0.5, 0.167));  // dl:ok magic-literal@b1e0 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
      Want.Add('UB', Mt(1, 1, 0.5, 0.5, 0.0));  // dl:ok magic-literal@91af -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
      Want.Add('UC', Mt(2, 0, 0.0, 0.0, 1.0));
      Want.Add('UD', Mt(0, 1, 1.0, 0.0, 0.0));
      var O3: string:= Fx.P('ms1');
      var R3: TDLProcResult:= Run.Ask('main-sequence', Db, O3);
      FRec.Add(ID_MS_EXIT, R3.ExitCode = 0, R3.Both);
      Got:= Run.ReadMetrics(O3);
      FRec.Add(ID_MS_TABLE, SameMetrics(Got, Want), 'rows=' + IntToStr(Got.Count));
      HasMeta:= Run.MetaOf(O3, Meta);
      FRec.Add(ID_MS_COUNTS, HasMeta and (EmitInt(Meta, 'Units') = 4) and (EmitInt(Meta, 'OffSequence') = 1), 'meta: ' + (if Meta <> nil then Meta.ToJSON else 'null'));  // dl:ok magic-literal@0073 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
      FreeAndNil(Meta);
      for var KV: TPair<string, TMetric> in Want do
        Bad.Add(KV.Key, KV.Value);
      var UA: TMetric:= Bad['UA'];
      UA.I:= 0.767;
      Bad['UA']:= UA;
      FRec.Add(ID_PC4, not SameMetrics(Got, Bad));

      // PC-3: UC's two classes become interfaces
      CopyVariant(Fx, 'fx3');
      ReplaceIn(Fx.P('fx3\UC.pas'), 'TC1 = class(TObject)', 'TC1 = interface');
      ReplaceIn(Fx.P('fx3\UC.pas'), 'TC2 = class(TObject)', 'TC2 = interface');
      var Db3: string:= Fx.P('cha1c.sqlite');
      Assert.IsTrue(Run.IndexFixture(Fx.P('fx3'), Db3), 'FATAL: index failed');
      var O4: string:= Fx.P('ms2');
      Run.Ask('main-sequence', Db3, O4);
      G3:= Run.ReadMetrics(O4);
      Run.MetaOf(O4, Meta);
      var UC: TMetric;
      FRec.Add(ID_PC3, G3.TryGetValue('UC', UC) and (Abs(UC.A - 1.0) < TOLERANCE) and (UC.D < TOLERANCE) and (EmitInt(Meta, 'OffSequence') = 0),
        'meta: ' + (if Meta <> nil then Meta.ToJSON else 'null'));
    finally
      G3.Free;
      Got.Free;
      Bad.Free;
      Want.Free;
    end;
  finally
    Meta.Free;
    Run.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs18Cha1Test.TearDownFixture;
begin
  FSkip.Free;
  FRec.Free;
end;

procedure TDLT4fs18Cha1Test.T1S18Cha1Check(const pId: string);
begin
  if FSkip.Contains(pId) then
    Assert.Pass('SKIP: ' + (if pId.StartsWith('RED') then 'the -ExpectRed arm needs DLT_T4FS18_EXPECTRED=1 (and the BASE engine), as the runner needs -ExpectRed'
      else 'the runner exits after its RED lines under -ExpectRed'));
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18Cha1Check', [ID_RED_DM, ID_RED_MS, ID_DM_EXIT, ID_DM_CELLS, ID_DM_COUNTS, ID_PC2, ID_PC1, ID_MS_EXIT, ID_MS_TABLE, ID_MS_COUNTS, ID_PC4, ID_PC3]);
  TDUnitX.RegisterTestFixture(TDLT4fs18Cha1Test);

end.
