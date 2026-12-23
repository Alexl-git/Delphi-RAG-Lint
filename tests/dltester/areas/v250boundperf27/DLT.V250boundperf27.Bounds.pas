unit DLT.V250boundperf27.Bounds;

/// <summary>BOUNDPERF27: a statement list whose loop blocks each use their OWN local index stayed quadratic after
/// BOUNDPERF26 (4.8 / 18.8 s at 200 / 400 blocks): CollectIdxWrites, NamedElsewhere and ListGuards walked the body
/// or the list once per distinct name, and RoutineConst walked the routine's declarations for every
/// constant-looking index. Each is now one walk per routine (or list) filed by name. A caller of 400 blocks over
/// 400 distinct locals must take less than 2.5 times the time of one of 200 (median of three runs each), with the
/// same finding in both; a routine const index still reports (positive control for RoutineConst).</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>BOUNDPERF27 checks over two generated distinct-locals fixtures (200 and 400 blocks) and one
  /// routine-const control.</summary>
  [TestFixture]  // dl:ok middle-man@b151 -- REVIEWED 2026-12-23 BOUNDPERF27: DUnitX fixture shape of every DLTester area: the recorder FRec owns the checks, the fixture only hosts them
  [Category('v250boundperf27')]
  TDLTV250Boundperf27Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixtures, indexes them, runs the engine three times on each and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250Boundperf27Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'index-possibly-out-of-range';
  CConstRule = 'constant-index-out-of-range';
  NO_LIBRARY = 'none';
  CSmall = 200;
  CLarge = 400;
  CStatements = 8;
  CRuns = 3;
  { 400 blocks may take up to 2.5 x 200 blocks (x 10, to stay in integers) }
  CRatioTenths = 25;
  CTenths = 10;
  CVdWant = '18:3  [hint] index-possibly-out-of-range: Parameter ''ps'' reaches FA[ps] at line 18 with no guard bounding it ' +
    'to FA''s range on both sides -- check it before the access; ERangeError is only the last resort (in TVd.Check; fix ' +
    'raises EArgumentOutOfRangeException at line 18)|';
  CVkWant = '21:3  [warning] constant-index-out-of-range: Index 12 is outside the declared bounds 0..9 of FA -- range ' +
    'error or memory overrun|';

{ unit Vd: Check(ps) subscripts the private field array FA; Run is the caller -- pBlocks `if m > J then for qJ:= 0
  to 9 do begin 8 statements that subscript FA[qJ] end;` blocks, each over its own local qJ, then one call }
function VdUnit(pBlocks: Integer): string;
var
  Sb: TStringBuilder;
  J: Integer;
  K: Integer;
begin
  Sb:= TStringBuilder.Create;
  try
    Sb.Append('unit Vd;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TVd = class'#13#10'  strict private'#13#10 +
      '    FA: array[0..9] of Integer;'#13#10'    procedure Check(const ps: Integer);'#13#10'  public'#13#10 +
      '    procedure Run(m: Integer);'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
      'procedure TVd.Check(const ps: Integer);'#13#10'begin'#13#10'  FA[ps]:= 1;'#13#10'end;'#13#10#13#10 +
      'procedure TVd.Run(m: Integer);'#13#10'var'#13#10);
    for J:= 0 to pBlocks - 1 do
      Sb.Append(Format('  q%d: Integer;'#13#10, [J]));
    Sb.Append('begin'#13#10);
    for J:= 0 to pBlocks - 1 do
    begin
      Sb.Append(Format('  if m > %d then'#13#10'    for q%d:= 0 to 9 do'#13#10'    begin'#13#10, [J, J]));
      for K:= 1 to CStatements do
        Sb.Append(Format('      FA[q%d]:= FA[q%d] + %d;'#13#10, [J, J, K]));
      Sb.Append('    end;'#13#10);
    end;
    Sb.Append('  Check(m);'#13#10'end;'#13#10#13#10'end.'#13#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ unit Vk: a routine const inside FA's range (KLow) and one outside it (KHigh) }
function VkUnit: string;
begin
  Result:= 'unit Vk;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TVk = class'#13#10'  strict private'#13#10 +
    '    FA: array[0..9] of Integer;'#13#10'  public'#13#10'    procedure Run;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure TVk.Run;'#13#10'const'#13#10'  KLow = 3;'#13#10'  KHigh = 12;'#13#10 +
    'begin'#13#10'  FA[KLow]:= 1;'#13#10'  FA[KHigh]:= 2;'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

{ The finding lines of pRule in a lint run, each cut to `line:col [sev] rule: message` (the path dropped). }
function FindingTails(const pOut, pRule: string): string;
const
  CExt = '.pas:';
var
  Line: string;
  P: Integer;
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    for Line in pOut.Split([#10]) do
    begin
      P:= Pos(CExt, Line);
      if (P > 0) and ContainsStr(Line, pRule) then
        Sb.Append(Trim(Copy(Line, P + Length(CExt), MaxInt))).Append('|');
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ Indexes pBlocks' fixture in its own folder, lints it CRuns times; the median time, the last run's findings. }
function MedianLint(pFx: TC4Fx; pBlocks: Integer; out pTails: string; out pIndexExit: Integer): Int64;
var
  Dir: string;
  Db: string;
  Ms: TArray<Int64>;
  I: Integer;
  R: TDLRunResult;
begin
  pTails:= '';
  Dir:= 'd' + IntToStr(pBlocks);
  pFx.Put(Dir + '\Vd.pas', VdUnit(pBlocks));
  Db:= pFx.P(Dir + '.sqlite');
  pIndexExit:= TTwinKit.Eng(pFx, ['index', pFx.P(Dir), '--db', Db, '--library-db', NO_LIBRARY]).ExitCode;
  SetLength(Ms, CRuns);
  for I:= 0 to CRuns - 1 do
  begin
    R:= TTwinKit.Eng(pFx, ['lint', pFx.P(Dir + '\Vd.pas'), '--db', Db, '--library-db', NO_LIBRARY, '--rule', CRule, '--no-budget']);
    Ms[I]:= R.ElapsedMs;
    pTails:= FindingTails(R.StdOut, CRule);
  end;
  TArray.Sort<Int64>(Ms);
  Result:= Ms[CRuns div 2];
end;

{ Indexes and lints the routine-const control; its constant-index-out-of-range findings. }
function ConstTails(pFx: TC4Fx; out pIndexExit: Integer): string;
var
  Db: string;
begin
  pFx.Put('k\Vk.pas', VkUnit);
  Db:= pFx.P('k.sqlite');
  pIndexExit:= TTwinKit.Eng(pFx, ['index', pFx.P('k'), '--db', Db, '--library-db', NO_LIBRARY]).ExitCode;
  Result:= FindingTails(TTwinKit.Eng(pFx, ['lint', pFx.P('k\Vk.pas'), '--db', Db, '--library-db', NO_LIBRARY, '--rule',
    CConstRule, '--no-budget']).StdOut, CConstRule);
end;

procedure TDLTV250Boundperf27Test.SetupFixture;
var
  TailsS: string;
  TailsL: string;
  TailsK: string;
  ExS: Integer;
  ExL: Integer;
  ExK: Integer;
  MsS: Int64;
  MsL: Int64;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250boundperf27');
  try
    MsS:= MedianLint(Fx, CSmall, TailsS, ExS);
    MsL:= MedianLint(Fx, CLarge, TailsL, ExL);
    TailsK:= ConstTails(Fx, ExK);
    FRec.Add('index of every fixture exits 0', (ExS = 0) and (ExL = 0) and (ExK = 0), Format('exit=%d / %d / %d', [ExS, ExL, ExK]));
    { near-linear: twice the blocks (and twice the distinct locals) cost less than 2.5 times the time }
    FRec.Add('vd: 400 distinct-local blocks take less than 2.5x 200', MsL * CTenths < CRatioTenths * MsS,
      Format('200 blocks %d ms, 400 blocks %d ms (median of %d)', [MsS, MsL, CRuns]));
    FRec.Add('vd: 200 blocks, the finding unchanged', TailsS = CVdWant, 'got: ' + TailsS);
    FRec.Add('vd: 400 blocks, the finding unchanged', TailsL = CVdWant, 'got: ' + TailsL);
    FRec.Add('vk: a routine const index outside the range still reports', TailsK = CVkWant, 'got: ' + TailsK);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250Boundperf27Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250Boundperf27Test.V250Boundperf27Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250Boundperf27Check', ['index of every fixture exits 0', 'vd: 400 distinct-local blocks take less than 2.5x 200',
    'vd: 200 blocks, the finding unchanged', 'vd: 400 blocks, the finding unchanged',
    'vk: a routine const index outside the range still reports']);
  TDUnitX.RegisterTestFixture(TDLTV250Boundperf27Test);

end.
