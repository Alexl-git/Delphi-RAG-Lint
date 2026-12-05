unit DLT.T2j1.Cha;

/// <summary>Twin of run_v156_CHA1.ps1 (lane CHA-1, G-40): `ask dependency-matrix` and `ask main-sequence` over tests\fixtures\cha1 (UA, UB, UC, UD): the matrix cells equal the unit_uses pairs of the index, the Ca/Ce/I/A/D table equals the hand-computed one, and four positive controls (variant fixtures, rejecting comparers) prove the checks can fail.</summary>
/// <remarks>Same expectations as the runner except its -ExpectRed mode (a run against the base engine), which has no twin: the tester links the engine under test. The engine runs in-process, stdout and stderr merged like 2&gt;&amp;1; category t2j1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_CHA1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1Cha1Test = class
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
    procedure J1Cha1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Engine,
  DLT.TwinKit;

type
  TMetric = record
    Ca, Ce: Integer;
    I, A, D: Double;
  end;

  TMetrics = TDictionary<string, TMetric>;

function Newest(const pDir, pMask: string): string;
begin
  Result:= '';
  var Best: TDateTime:= 0;
  if not TDirectory.Exists(pDir) then
    Exit;
  for var F: string in TDirectory.GetFiles(pDir, pMask, TSearchOption.soAllDirectories) do
    if (Result = '') or (TFile.GetLastWriteTime(F) >= Best) then
    begin
      Result:= F;
      Best:= TFile.GetLastWriteTime(F);
    end;
end;

function IndexDir(pFx: TC4Fx; const pDir, pDb: string): Boolean;
begin
  Result:= TTwinKit.Eng(pFx, ['index', pDir, '--db', pDb]).ExitCode = 0;
end;

function Ask(pFx: TC4Fx; const pQ, pDb, pOut: string; out pCode: Integer): string;
begin
  var R: TDLRunResult:= TTwinKit.Eng(pFx, ['ask', pQ, '--target', 'project', '--db', pDb, '--plain', '--out-root', pOut]);
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

/// <summary>An integer field of the emitter object of the newest meta.json under a folder; -1 when absent.</summary>
function EmitterInt(const pOut, pField: string): Integer;
begin
  Result:= -1;
  var M: string:= Newest(pOut, 'meta.json');
  if M = '' then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(M));
  try
    if J <> nil then
    begin
      var V: TJSONValue:= J.FindValue('emitter.' + pField);
      if V <> nil then
        Result:= StrToIntDef(V.Value, -1);
    end;
  finally
    J.Free;
  end;
end;

function MatrixPairs(const pOut: string): TArray<string>;
begin
  Result:= nil;
  var Dot: string:= Newest(pOut, '*.dot');
  if Dot = '' then
    Exit;
  for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(Dot), 'TOOLTIP="(\w+) uses (\w+)"') do
    Result:= Result + [M.Groups[1].Value + '>' + M.Groups[2].Value];
end;

function IndexPairs(pFx: TC4Fx; const pDb: string): TArray<string>;
begin
  Result:= nil;
  var Rows: TTwinRows:= TTwinKit.Sql(pFx, pDb, 'SELECT DISTINCT su.qualified_name || ''>'' || tu.qualified_name FROM unit_uses uu JOIN symbols su ON su.file_id = uu.file_id AND su.kind = ''unit'' JOIN symbols tu ON tu.kind = ''unit'' AND LOWER(tu.qualified_name) = LOWER(uu.unit_name) WHERE su.id <> tu.id');
  for var I: Integer:= 0 to Rows.Count - 1 do
    Result:= Result + [Rows.Rows[I][0]];
end;

function SameSet(const pA, pB: TArray<string>): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and (Length(TTwinKit.Minus(pA, pB)) = 0) and (Length(TTwinKit.Minus(pB, pA)) = 0);
end;

function ReadMetrics(const pOut: string): TMetrics;
begin
  Result:= TMetrics.Create;
  var Csv: string:= Newest(pOut, 'main_sequence_metrics.csv');
  if Csv = '' then
    Exit;
  var L: TArray<string>:= TFile.ReadAllLines(Csv);
  var Hdr: TArray<string>:= L[0].Split([',']);
  var Col: TFunc<string, Integer>:=
    function(pName: string): Integer
    begin
      Result:= -1;
      for var K: Integer:= 0 to High(Hdr) do
        if SameText(Hdr[K].Trim(['"']), pName) then
          Exit(K);
    end;
  for var N: Integer:= 1 to High(L) do
    if L[N].Trim <> '' then
    begin
      var C: TArray<string>:= L[N].Split([',']);
      var M: TMetric;
      M.Ca:= StrToInt(C[Col('Ca')].Trim(['"']));
      M.Ce:= StrToInt(C[Col('Ce')].Trim(['"']));
      M.I:= StrToFloat(C[Col('I')].Trim(['"']), TFormatSettings.Invariant);
      M.A:= StrToFloat(C[Col('A')].Trim(['"']), TFormatSettings.Invariant);
      M.D:= StrToFloat(C[Col('D')].Trim(['"']), TFormatSettings.Invariant);
      Result.AddOrSetValue(C[Col('unit')].Trim(['"']), M);
    end;
end;

function Met(pCa, pCe: Integer; pI, pA, pD: Double): TMetric;
begin
  Result.Ca:= pCa;
  Result.Ce:= pCe;
  Result.I:= pI;
  Result.A:= pA;
  Result.D:= pD;
end;

function SameMetrics(pGot, pExp: TMetrics): Boolean;
begin
  Result:= pGot.Count = pExp.Count;
  if not Result then
    Exit;
  for var U: string in pExp.Keys do
  begin
    var G: TMetric;
    if not pGot.TryGetValue(U, G) then
      Exit(False);
    var E: TMetric:= pExp[U];
    if (G.Ca <> E.Ca) or (G.Ce <> E.Ce) or (Abs(G.I - E.I) > 0.0005) or (Abs(G.A - E.A) > 0.0005) or (Abs(G.D - E.D) > 0.0005) then  // dl:ok magic-literal@6e14 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
      Exit(False);
  end;
end;

procedure CopyPasTo(const pSrc, pDst: string);
begin
  TDirectory.CreateDirectory(pDst);
  for var F: string in TDirectory.GetFiles(pSrc, '*.pas') do
    TFile.Copy(F, TPath.Combine(pDst, TPath.GetFileName(F)), True);
end;

procedure TDLT2j1Cha1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jcha1');
  try
    var Fix: string:= TDLPaths.Repo('tests\fixtures\cha1');
    var Db: string:= Fx.P('cha1.sqlite');
    var Code: Integer;
    FRec.Add('index', IndexDir(Fx, Fix, Db), 'index failed');
    // dependency-matrix
    var O1: string:= Fx.P('dm1');
    var Txt: string:= Ask(Fx, 'dependency-matrix', Db, O1, Code);
    FRec.Add('dm-exit', Code = 0, Txt);
    var Cells: TArray<string>:= MatrixPairs(O1);
    var Real: TArray<string>:= IndexPairs(Fx, Db);
    FRec.Add('dm-cells', SameSet(Cells, Real) and (Length(Real) = 4), 'cells: ' + TTwinKit.Join(Cells) + ' index: ' + TTwinKit.Join(Real));  // dl:ok magic-literal@f472 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    FRec.Add('dm-counts', (EmitterInt(O1, 'Units') = 4) and (EmitterInt(O1, 'Edges') = 4) and (EmitterInt(O1, 'LibraryUnits') = 2), 'Units/Edges/LibraryUnits = ' + IntToStr(EmitterInt(O1, 'Units')) + '/' + IntToStr(EmitterInt(O1, 'Edges')) + '/' + IntToStr(EmitterInt(O1, 'LibraryUnits')));  // dl:ok magic-literal@fc5e -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    FRec.Add('PC-2', (Length(Real) > 0) and not SameSet(Cells, Copy(Real, 1, Length(Real) - 1)), 'the set comparer accepted the pair set with one pair removed');
    // PC-1: UD also uses UC
    var Fx2: string:= Fx.P('fx2');
    CopyPasTo(Fix, Fx2);
    TFile.WriteAllText(TPath.Combine(Fx2, 'UD.pas'), TFile.ReadAllText(TPath.Combine(Fx2, 'UD.pas')).Replace('  UA;', '  UA, UC;'), TEncoding.ASCII);
    var Db2: string:= Fx.P('cha1b.sqlite');
    IndexDir(Fx, Fx2, Db2);
    var O2: string:= Fx.P('dm2');
    Ask(Fx, 'dependency-matrix', Db2, O2, Code);
    FRec.Add('PC-1', (EmitterInt(O2, 'Edges') = 5) and SameSet(MatrixPairs(O2), IndexPairs(Fx, Db2)), 'Edges = ' + IntToStr(EmitterInt(O2, 'Edges')));  // dl:ok magic-literal@c547 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    // main-sequence
    var Want: TMetrics:= TMetrics.Create;
    var Bad: TMetrics:= TMetrics.Create;
    var Got: TMetrics:= nil;
    var G3: TMetrics:= nil;
    try
      Want.Add('UA', Met(1, 2, 0.667, 0.5, 0.167));  // dl:ok magic-literal@b5fb -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
      Want.Add('UB', Met(1, 1, 0.5, 0.5, 0.0));  // dl:ok magic-literal@c879 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
      Want.Add('UC', Met(2, 0, 0.0, 0.0, 1.0));
      Want.Add('UD', Met(0, 1, 1.0, 0.0, 0.0));
      var O3: string:= Fx.P('ms1');
      Ask(Fx, 'main-sequence', Db, O3, Code);
      FRec.Add('ms-exit', Code = 0, 'main-sequence exit ' + IntToStr(Code));
      Got:= ReadMetrics(O3);
      FRec.Add('ms-table', SameMetrics(Got, Want), 'the metrics differ from the hand-computed table (' + IntToStr(Got.Count) + ' units)');
      FRec.Add('ms-counts', (EmitterInt(O3, 'Units') = 4) and (EmitterInt(O3, 'OffSequence') = 1), 'Units/OffSequence = ' + IntToStr(EmitterInt(O3, 'Units')) + '/' + IntToStr(EmitterInt(O3, 'OffSequence')));  // dl:ok magic-literal@226b -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
      for var U: string in Want.Keys do
        Bad.Add(U, Want[U]);
      var Ua: TMetric:= Bad['UA'];
      Ua.I:= 0.767;
      Bad['UA']:= Ua;
      FRec.Add('PC-4', not SameMetrics(Got, Bad), 'the metric comparer accepted UA with I changed by 0.1');
      // PC-3: UC's two classes become interfaces
      var Fx3: string:= Fx.P('fx3');
      CopyPasTo(Fix, Fx3);
      TFile.WriteAllText(TPath.Combine(Fx3, 'UC.pas'), TFile.ReadAllText(TPath.Combine(Fx3, 'UC.pas')).Replace('TC1 = class(TObject)', 'TC1 = interface').Replace('TC2 = class(TObject)', 'TC2 = interface'), TEncoding.ASCII);
      var Db3: string:= Fx.P('cha1c.sqlite');
      IndexDir(Fx, Fx3, Db3);
      var O4: string:= Fx.P('ms2');
      Ask(Fx, 'main-sequence', Db3, O4, Code);
      G3:= ReadMetrics(O4);
      var Uc: TMetric;
      FRec.Add('PC-3', G3.TryGetValue('UC', Uc) and (Abs(Uc.A - 1.0) < 0.0005) and (Uc.D < 0.0005) and (EmitterInt(O4, 'OffSequence') = 0), 'UC did not move to A=1 D=0 OffSequence=0');  // dl:ok magic-literal@3d43 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    finally
      Want.Free;
      Bad.Free;
      Got.Free;
      G3.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2j1Cha1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1Cha1Test.J1Cha1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('J1Cha1Check', ['index', 'dm-exit', 'dm-cells', 'dm-counts', 'PC-2', 'PC-1', 'ms-exit', 'ms-table', 'ms-counts', 'PC-4', 'PC-3']);
  TDUnitX.RegisterTestFixture(TDLT2j1Cha1Test);

end.
