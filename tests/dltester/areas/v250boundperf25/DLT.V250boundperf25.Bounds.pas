unit DLT.V250boundperf25.Bounds;

/// <summary>BOUNDPERF25: index-possibly-out-of-range asked the same whole-routine questions again for every
/// subscript of a routine -- the writes of the index (CollectIdxWrites), whether its name escapes (NameEscapes)
/// and its for-counter / by-reference events (BoundAt) -- and each answer is one walk of the routine body. The
/// answers are now kept per routine and name for the run, so a 600-subscript routine is checked in a fraction
/// of the time with the same findings. A timing bound on that routine (--no-budget, so the 2.4 work cap does
/// not hide the analysis) plus exact-finding controls on it and on a mixed unit (for counters, Inc, a by-reference
/// pass, guarded and unguarded accesses).</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>BOUNDPERF25 checks over generated fixtures (one 300-line routine, one mixed unit).</summary>
  [TestFixture]
  [Category('v250boundperf25')]
  TDLTV250BoundperfTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixtures, runs the engine and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250BoundperfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'index-possibly-out-of-range';
  { main 1b1b81e96 needs 52-55 s for the 300-line routine on ALEX10 (median of 3: 54.8 s); BOUNDPERF25 12-14 s (12.9 s) }
  CBoundMs = 30_000;
  CBigLines = 300;
  CMixed: TArray<string> = [
    'unit Mixed;', '', 'interface', '',
    'procedure P1(n: Integer);', 'procedure P2(n, m: Integer);', 'procedure P3(const S: string; n: Integer);', '',
    'implementation', '',
    'procedure Bump(var x: Integer);', 'begin', '  x:= x + 1;', 'end;', '',
    'procedure P1(n: Integer);', 'var', '  A: array[0..9] of Integer;', '  i, k: Integer;', 'begin',
    '  for i:= 0 to 9 do A[i]:= i;', '  k:= n;', '  Inc(k);', '  A[k]:= 1;', '  for i:= 0 to n do A[i]:= 0;', 'end;', '',
    'procedure P2(n, m: Integer);', 'var', '  A: array[0..4] of Integer;', '  i, j: Integer;', 'begin',
    '  i:= 0;', '  Bump(i);', '  A[i]:= 1;', '  j:= m;', '  if (j >= 0) and (j <= 4) then A[j]:= 2;', '  j:= n;',
    '  if j < 5 then A[j]:= 3;', '  for var q:= 0 to 4 do A[q]:= q;', 'end;', '',
    'procedure P3(const S: string; n: Integer);', 'var', '  B: array[1..3] of Char;', '  i: Integer;', 'begin',
    '  i:= 1;', '  while i <= 3 do', '  begin', '    B[i]:= S[i];', '    Inc(i);', '  end;', '  i:= n;',
    '  B[i]:= ''x'';', 'end;', '', 'end.', ''];

{ unit pName with one routine Big of pLines `if k > j then A[i]:= A[k] + j;` lines (the CLIBUGS24-B shape):
  2 x pLines subscripts, i and k unguarded locals, A a bounded local array -- two index findings }
function BigUnit(const pName: string; pLines: Integer): string;
var
  Sb: TStringBuilder;
  J: Integer;
begin
  Sb:= TStringBuilder.Create;
  try
    Sb.Append('unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'procedure Big(n, m: Integer);'#13#10#13#10 +
      'implementation'#13#10#13#10'procedure Big(n, m: Integer);'#13#10'var'#13#10'  A: array[0..9] of Integer;'#13#10 +
      '  i, k: Integer;'#13#10'begin'#13#10'  i:= n;'#13#10'  k:= m;'#13#10);
    for J:= 0 to pLines - 1 do
    begin
      Sb.Append(Format('  if k > %d then A[i]:= A[k] + %d;'#13#10, [J, J]));
    end;
    Sb.Append('end;'#13#10#13#10'end.'#13#10);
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
      begin
        Sb.Append(Trim(Copy(Line, P + Length(CExt), MaxInt))).Append('|');
      end;
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure TDLTV250BoundperfTest.SetupFixture;
const
  CBigWant = '14:3  [warning] index-possibly-out-of-range: ''i'' is written here and reaches A[i] at line 16 with no guard ' +
    'bounding it to A''s range on both sides -- check it before the access; ERangeError is only the last resort (in Big; ' +
    'no autofix: the access sits in a condition or a one-statement branch)|15:3  [warning] index-possibly-out-of-range: ' +
    '''k'' is written here and reaches A[k] at line 16 with no guard bounding it to A''s range on both sides -- check it ' +
    'before the access; ERangeError is only the last resort (in Big; no autofix: the access sits in a condition or a ' +
    'one-statement branch)|';
  CMixWant = '23:3  [warning] index-possibly-out-of-range: ''k'' is written here and reaches A[k] at line 24 with no guard ' +
    'bounding it to A''s range on both sides -- check it before the access; ERangeError is only the last resort (in P1; ' +
    'fix raises EArgumentOutOfRangeException at line 24)|38:3  [warning] index-possibly-out-of-range: ''j'' is written ' +
    'here and reaches A[j] at line 39 with no guard bounding it to A''s range on both sides -- check it before the ' +
    'access; ERangeError is only the last resort (in P2; no autofix: the access sits in a condition or a one-statement ' +
    'branch)|54:3  [warning] index-possibly-out-of-range: ''i'' is written here and reaches B[i] at line 55 with no guard ' +
    'bounding it to B''s range on both sides -- check it before the access; ERangeError is only the last resort (in P3; ' +
    'fix raises EArgumentOutOfRangeException at line 55)|';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250boundperf25');
  try
    Fx.Put('big\Big300.pas', BigUnit('Big300', CBigLines));
    Fx.Put('mixed\Mixed.pas', String.Join(#13#10, CMixed));
    { 300-line routine, analysed in full (--no-budget): within the bound, the same two findings }
    var Bg: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('big\Big300.pas'), '--rule', CRule, '--no-budget']);
    FRec.Add('big: finishes within bound', Bg.ElapsedMs < CBoundMs, Format('took %d ms (bound %d)', [Bg.ElapsedMs, CBoundMs]));
    FRec.Add('big: the two findings, unchanged', FindingTails(Bg.StdOut) = CBigWant,  // dl:ok string-equality-comparison@5c47 -- REVIEWED 2026-12-23 BOUNDPERF25: byte-identical findings are the point; case matters
      'got: ' + FindingTails(Bg.StdOut));
    { mixed unit: for counters, Inc, a by-reference pass, guarded and unguarded accesses (findings of main 1b1b81e96) }
    var Mx: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('mixed\Mixed.pas'), '--rule', CRule, '--no-budget']);
    FRec.Add('mixed: the three findings, unchanged', FindingTails(Mx.StdOut) = CMixWant,  // dl:ok string-equality-comparison@df59 -- REVIEWED 2026-12-23 BOUNDPERF25: byte-identical findings are the point; case matters
      'got: ' + FindingTails(Mx.StdOut));
    FRec.Add('mixed: finding count line', Mx.StdOut.Contains('3 finding(s)'), 'stdout: ' + Mx.StdOut);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250BoundperfTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250BoundperfTest.V250BoundperfCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250BoundperfCheck', ['big: finishes within bound', 'big: the two findings, unchanged',
    'mixed: the three findings, unchanged', 'mixed: finding count line']);
  TDUnitX.RegisterTestFixture(TDLTV250BoundperfTest);

end.
