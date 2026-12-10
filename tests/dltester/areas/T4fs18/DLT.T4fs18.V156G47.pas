unit DLT.T4fs18.V156G47;

/// <summary>Twin of run_v156_G47.ps1: `ask architecture-delta` (G-47), a picture of what changed between two indexes. Fixtures tests\fixtures\g47\{before,after} are indexed into their own scratch DBs (--db after, --counterpart-db before); the pinned numbers are units +1 (F) -1 (E), edges +2 -2 (2 unchanged), cycles introduced 1 / resolved 0, with four positive controls (the sides swapped, an after side without the closing edge, the dot colours, the --cap and the missing counterpart).</summary>
/// <remarks>13 checks as the runner (1:1). The runner's -ExpectRed arm (the engine is the BASE engine; the question must be refused as "unknown question") is the SKIP arm "RED architecture-delta refused as unknown question": it runs only when DLTESTER_V156_BASE_EXE names a base engine, else the test passes with a SKIP note. Every engine call is a spawned process on scratch DBs. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_G47.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18V156G47Test = class
  strict private
    FRec: TC4Rec;
    FSkipRed: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18G47Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.DotExe,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs18.H3Common;

const
  RedId = 'RED architecture-delta refused as unknown question';
  BaseEnv = 'DLTESTER_V156_BASE_EXE';
  CapUnits = '2';
  NoDetail = 'no meta';

function EmitterOf(const pOut: string; out pHolder: TJSONValue): TJSONValue;
begin
  pHolder:= nil;
  Result:= nil;
  var M: string:= TH3.Newest(pOut, 'meta.json');
  if M = '' then
    Exit;
  pHolder:= TH3.ParseJson(TFile.ReadAllText(M, TEncoding.UTF8));
  Result:= TH3.Get(pHolder, 'emitter');
end;

function DotText(const pOut: string): string;
begin
  var D: string:= TH3.Newest(pOut, '*.dot');
  Result:= if D = '' then '' else TFile.ReadAllText(D, TEncoding.UTF8);
end;

function JsonOf(pE: TJSONValue): string;
begin
  Result:= if pE <> nil then pE.ToJSON else NoDetail;
end;

function Delta(pFx: TC4Fx; const pEngine, pDb, pBefore, pOut: string; const pMore: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['ask', 'architecture-delta', '--target', 'project', '--db', TT4fDb.Guard(pDb), '--plain', '--out-root', pOut];
  if pBefore <> '' then
    A:= A + ['--counterpart-db', TT4fDb.Guard(pBefore)];
  for var M: string in pMore do
    A:= A + [M];
  Result:= TH3.Go(pFx, pEngine, A);
end;

procedure TDLT4fs18V156G47Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Base: string:= GetEnvironmentVariable(BaseEnv);
  FSkipRed:= (Base = '') or not TFile.Exists(Base);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-g47');
  var OldDot: string:= GetEnvironmentVariable('DRAGLINT_DOT');
  var DotPath: string:= DotExe;
  if DotPath <> '' then
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotPath));  // the spawned engines draw with Graphviz, as the runner's environment does
  try
    var Exe: string:= TT3.Exe;
    var FxDir: string:= TDLPaths.Repo('tests\fixtures\g47');
    var DbBefore: string:= TT4fDb.Guard(Fx.P('before.sqlite'));
    var DbAfter: string:= TT4fDb.Guard(Fx.P('after.sqlite'));
    var IndexFixture: TProc<string, string>:= procedure(pDir, pDb: string)
      begin
        var R: TDLProcResult:= TH3.Index(Fx, Exe, pDir, pDb);  // a fresh scratch folder: no DB to delete first
        if R.ExitCode <> 0 then
          raise EInOutError.Create('index failed: ' + R.Both);
      end;
    IndexFixture(TPath.Combine(FxDir, 'before'), DbBefore);
    IndexFixture(TPath.Combine(FxDir, 'after'), DbAfter);

    var O1: string:= Fx.P('d1');
    var R: TDLProcResult:= Delta(Fx, Exe, DbAfter, DbBefore, O1, []);
    FRec.Add('architecture-delta exits 0', R.ExitCode = 0, R.Both);
    var H1: TJSONValue;
    var E: TJSONValue:= EmitterOf(O1, H1);
    try
      FRec.Add('units: 1 added (F), 1 removed (E)', (E <> nil) and (TH3.IntOf(TH3.Get(E, 'UnitsAdded'), -1) = 1) and (TH3.IntOf(TH3.Get(E, 'UnitsRemoved'), -1) = 1), JsonOf(E));
      FRec.Add('edges: 2 added, 2 removed, 2 unchanged', (E <> nil) and (TH3.IntOf(TH3.Get(E, 'EdgesAdded'), -1) = 2) and (TH3.IntOf(TH3.Get(E, 'EdgesRemoved'), -1) = 2)
        and (TH3.IntOf(TH3.Get(E, 'EdgesUnchanged'), -1) = 2), JsonOf(E));
      FRec.Add('cycles: 1 introduced, 0 resolved', (E <> nil) and (TH3.IntOf(TH3.Get(E, 'CyclesIntroduced'), -1) = 1) and (TH3.IntOf(TH3.Get(E, 'CyclesResolved'), -1) = 0), JsonOf(E));
    finally
      H1.Free;
    end;
    var Dot: string:= DotText(O1);
    FRec.Add('PC-3 added edge green', TH3.Rx(Dot, '#2F9E44.{0,40}penwidth=3'), Dot);
    FRec.Add('PC-3 removed edge red dashed', TH3.Rx(Dot, 'color="#E03131", style=dashed'), Dot);
    FRec.Add('PC-3 an unchanged edge grey', TH3.Rx(Dot, 'color="#9AA3B2", style=solid'), Dot);
    FRec.Add('PC-3 cycle member outlined thick red', TH3.Rx(Dot, 'label="UnitA", color="#C92A2A".*penwidth=3'), Dot);
    FRec.Add('PC-3 unit F (added) green fill, unit E (removed) red fill', TH3.Rx(Dot, 'label="UnitF"[^;]*#E6F6E9') and TH3.Rx(Dot, 'label="UnitE"[^;]*#FDE8E8'), Dot);

    // PC-1: the sides swapped
    var O2: string:= Fx.P('d2');
    Delta(Fx, Exe, DbBefore, DbAfter, O2, []);
    var H2: TJSONValue;
    E:= EmitterOf(O2, H2);
    try
      FRec.Add('PC-1 swapped: units +1/-1 swap, no new cycle, 1 resolved', (E <> nil) and (TH3.IntOf(TH3.Get(E, 'UnitsAdded'), -1) = 1) and (TH3.IntOf(TH3.Get(E, 'UnitsRemoved'), -1) = 1)  // dl:ok boolean-expression-complexity@16df -- REVIEWED 2026-12-09 DTEST4F: one runner check condition ported 1:1
        and (TH3.IntOf(TH3.Get(E, 'EdgesAdded'), -1) = 2) and (TH3.IntOf(TH3.Get(E, 'CyclesIntroduced'), -1) = 0) and (TH3.IntOf(TH3.Get(E, 'CyclesResolved'), -1) = 1), JsonOf(E));
    finally
      H2.Free;
    end;

    // PC-2: an after side without the closing edge
    var Afterv: string:= Fx.P('afterv');
    TDirectory.CreateDirectory(Afterv);
    for var F: string in TDirectory.GetFiles(TPath.Combine(FxDir, 'after'), '*.pas') do
      TFile.Copy(F, TPath.Combine(Afterv, TPath.GetFileName(F)), True);
    var C: string:= TFile.ReadAllText(TPath.Combine(FxDir, 'after\UnitC.pas')).Replace('uses'#13#10'  UnitA;', 'uses'#13#10'  System.SysUtils;');
    TFile.WriteAllText(TPath.Combine(Afterv, 'UnitC.pas'), C, TEncoding.ASCII);
    var DbV: string:= TT4fDb.Guard(Fx.P('afterv.sqlite'));
    IndexFixture(Afterv, DbV);  // dl:ok duplicate-code@3ea8 -- REVIEWED 2026-12-09 DTEST4F: the runner repeats one delta-and-emitter check per positive control; kept 1:1
    var O3: string:= Fx.P('d3');
    Delta(Fx, Exe, DbV, DbBefore, O3, []);
    var H3: TJSONValue;
    E:= EmitterOf(O3, H3);
    try
      FRec.Add('PC-2 no closing edge: 0 cycles introduced, 1 edge added (F->A)', (E <> nil) and (TH3.IntOf(TH3.Get(E, 'CyclesIntroduced'), -1) = 0) and (TH3.IntOf(TH3.Get(E, 'EdgesAdded'), -1) = 1), JsonOf(E));
    finally
      H3.Free;
    end;

    // PC-4
    var O4: string:= Fx.P('d4');
    Delta(Fx, Exe, DbAfter, DbBefore, O4, ['--cap', CapUnits]);
    var H4: TJSONValue;
    E:= EmitterOf(O4, H4);
    try
      FRec.Add('PC-4 --cap 2: 2 units drawn, the rest hidden, the label says so', (E <> nil) and (TH3.IntOf(TH3.Get(E, 'Shown'), -1) = 2) and (TH3.IntOf(TH3.Get(E, 'Hidden'), -1) >= 1)
        and TH3.Rx(DotText(O4), 'not shown \(cap 2\)'), JsonOf(E));
    finally
      H4.Free;
    end;
    R:= Delta(Fx, Exe, DbAfter, '', Fx.P('d5'), []);
    FRec.Add('PC-4 no counterpart db: refused, says what is missing', (R.ExitCode <> 0) and TH3.Rx(R.Both, 'counterpart-db'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);

    // the runner's -ExpectRed arm: the base engine must refuse the question (SKIP arm without a base engine)
    if not FSkipRed then
    begin
      var Rr: TDLProcResult:= Delta(Fx, Base, DbAfter, DbBefore, Fx.P('red'), []);
      FRec.Add(RedId, (Rr.ExitCode <> 0) and TH3.Rx(Rr.Both, 'unknown question'), 'exit=' + IntToStr(Rr.ExitCode) + ' ' + Rr.Both);
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_DOT', (if OldDot = '' then nil else PChar(OldDot)));
    Fx.Free;
  end;
end;

procedure TDLT4fs18V156G47Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18V156G47Test.T1S18G47Check(const pId: string);
begin
  if FSkipRed and (pId = RedId) then
  begin
    Assert.Pass('SKIP ' + RedId + ' (' + BaseEnv + ' names no base engine: the runner''s -ExpectRed arm)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18G47Check', [RedId, 'architecture-delta exits 0', 'units: 1 added (F), 1 removed (E)', 'edges: 2 added, 2 removed, 2 unchanged',
    'cycles: 1 introduced, 0 resolved', 'PC-3 added edge green', 'PC-3 removed edge red dashed', 'PC-3 an unchanged edge grey', 'PC-3 cycle member outlined thick red',
    'PC-3 unit F (added) green fill, unit E (removed) red fill', 'PC-1 swapped: units +1/-1 swap, no new cycle, 1 resolved',
    'PC-2 no closing edge: 0 cycles introduced, 1 edge added (F->A)', 'PC-4 --cap 2: 2 units drawn, the rest hidden, the label says so',
    'PC-4 no counterpart db: refused, says what is missing']);
  TDUnitX.RegisterTestFixture(TDLT4fs18V156G47Test);

end.
