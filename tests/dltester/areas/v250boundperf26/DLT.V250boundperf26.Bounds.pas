unit DLT.V250boundperf26.Bounds;

/// <summary>BOUNDPERF26: each access of a long routine asks GuardSide whether an earlier statement of its
/// statement list proves the index (SiblingSide), and every access walked every earlier statement again --
/// quadratic in the list's length (BOUNDPERF25B left 0.4 / 0.8 / 2.1 s at 50 / 100 / 200 blocks). The earlier
/// statements that can answer at all are now found once per list, name and question; the rest are skipped
/// without changing any answer. A VARINSP-shaped caller of 400 loop blocks must take less than twice the time of
/// one of 200 blocks (median of three runs each), with the same finding in both.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>BOUNDPERF26 checks over two generated fixtures (a 200-block and a 400-block caller).</summary>
  [TestFixture]
  [Category('v250boundperf26')]
  TDLTV250Boundperf26Test = class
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
    procedure V250Boundperf26Check(const pId: string);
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
  NO_LIBRARY = 'none';
  CSmall = 200;
  CLarge = 400;
  CStatements = 8;
  CRuns = 3;
  CViWant = '18:3  [hint] index-possibly-out-of-range: Parameter ''ps'' reaches FA[ps] at line 18 with no guard bounding it ' +
    'to FA''s range on both sides -- check it before the access; ERangeError is only the last resort (in TVi.Check; fix ' +
    'raises EArgumentOutOfRangeException at line 18)|';

{ unit Vi: Check(ps) subscripts the private field array FA; Run is the caller -- pBlocks `if m > J then for q:= 0 to 9 do
  begin 8 statements that subscript FA end;` blocks (the VARINSP shape), then four calls }
function ViUnit(pBlocks: Integer): string;
var
  Sb: TStringBuilder;
  J: Integer;
  K: Integer;
begin
  Sb:= TStringBuilder.Create;
  try
    Sb.Append('unit Vi;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TVi = class'#13#10'  strict private'#13#10 +
      '    FA: array[0..9] of Integer;'#13#10'    procedure Check(const ps: Integer);'#13#10'  public'#13#10 +
      '    procedure Run(m: Integer);'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
      'procedure TVi.Check(const ps: Integer);'#13#10'begin'#13#10'  FA[ps]:= 1;'#13#10'end;'#13#10#13#10 +
      'procedure TVi.Run(m: Integer);'#13#10'var'#13#10'  q: Integer;'#13#10'begin'#13#10);
    for J:= 0 to pBlocks - 1 do
    begin
      Sb.Append(Format('  if m > %d then'#13#10'    for q:= 0 to 9 do'#13#10'    begin'#13#10, [J]));
      for K:= 1 to CStatements do
        Sb.Append(Format('      FA[q]:= FA[q] + %d;'#13#10, [K]));
      Sb.Append('    end;'#13#10);
    end;
    Sb.Append('  Check(m);'#13#10'  Check(m + 1);'#13#10'  Check(m + 2);'#13#10'  Check(m + 3);'#13#10'end;'#13#10#13#10'end.'#13#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ The finding lines of a lint run, each cut to `line:col [sev] rule: message` (the path dropped). }
function FindingTails(const pOut: string): string;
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
      if (P > 0) and ContainsStr(Line, CRule) then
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
  Dir:= 'b' + IntToStr(pBlocks);
  pFx.Put(Dir + '\Vi.pas', ViUnit(pBlocks));
  Db:= pFx.P(Dir + '.sqlite');
  pIndexExit:= TTwinKit.Eng(pFx, ['index', pFx.P(Dir), '--db', Db, '--library-db', NO_LIBRARY]).ExitCode;
  SetLength(Ms, CRuns);
  for I:= 0 to CRuns - 1 do
  begin
    R:= TTwinKit.Eng(pFx, ['lint', pFx.P(Dir + '\Vi.pas'), '--db', Db, '--library-db', NO_LIBRARY, '--rule', CRule, '--no-budget']);
    Ms[I]:= R.ElapsedMs;
    pTails:= FindingTails(R.StdOut);
  end;
  TArray.Sort<Int64>(Ms);
  Result:= Ms[CRuns div 2];
end;

procedure TDLTV250Boundperf26Test.SetupFixture;
var
  TailsS: string;
  TailsL: string;
  ExS: Integer;
  ExL: Integer;
  MsS: Int64;
  MsL: Int64;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250boundperf26');
  try
    MsS:= MedianLint(Fx, CSmall, TailsS, ExS);
    MsL:= MedianLint(Fx, CLarge, TailsL, ExL);
    FRec.Add('index of both fixtures exits 0', (ExS = 0) and (ExL = 0), Format('exit=%d / %d', [ExS, ExL]));
    { linear: twice the statements cost less than twice the time (process start-up is shared, so the ratio is below 2) }
    FRec.Add('vi: 400 blocks take less than twice 200 blocks', MsL < 2 * MsS,
      Format('200 blocks %d ms, 400 blocks %d ms (median of %d)', [MsS, MsL, CRuns]));
    FRec.Add('vi: 200 blocks, the finding unchanged', TailsS = CViWant, 'got: ' + TailsS);  // dl:ok string-equality-comparison@89b9 -- REVIEWED 2026-12-23 BOUNDPERF26: byte-identical findings are the point; case matters
    FRec.Add('vi: 400 blocks, the finding unchanged', TailsL = CViWant, 'got: ' + TailsL);  // dl:ok string-equality-comparison@3c9c -- REVIEWED 2026-12-23 BOUNDPERF26: byte-identical findings are the point; case matters
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250Boundperf26Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250Boundperf26Test.V250Boundperf26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250Boundperf26Check', ['index of both fixtures exits 0', 'vi: 400 blocks take less than twice 200 blocks',
    'vi: 200 blocks, the finding unchanged', 'vi: 400 blocks, the finding unchanged']);
  TDUnitX.RegisterTestFixture(TDLTV250Boundperf26Test);

end.
