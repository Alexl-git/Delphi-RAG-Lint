unit DLT.V240clibugs24b.Bounds;

/// <summary>CLIBUGS24-B: `lint <file>` on a 28,000-line unit ran for more than 30 minutes, with no output,
/// in index-possibly-out-of-range (TBoundsNilChecker.CheckIndexFlow): it costs about subscripts x syntax nodes
/// per routine. A routine over the work cap is not checked for that rule and gets one stderr note naming it;
/// --no-budget lifts the cap; a small routine is checked as before. Also: lint-project names each phase on
/// stderr before it starts (it ran 4-5 minutes silent), and writes no phase line under --json.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>CLIBUGS24-B checks over generated fixtures (one small routine, two routines over the cap).</summary>
  [TestFixture]
  [Category('v240clibugs24b')]
  TDLTV240ClibugsBTest = class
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
    procedure V240ClibugsBCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'index-possibly-out-of-range';
  CNote = 'not checked in Big';
  { the 2.3.0 engine needs about 45 s for the 300-line routine on an idle machine; the capped one well under 1 s }
  CBoundMs = 20_000;
  { routine sizes: under the cap; over it and slow on 2.3.0; over it and quick enough for the --no-budget control }
  CSmallLines = 20;
  CBigLines = 300;
  CMidLines = 200;

{ unit <pName> with one routine Big of pLines `if k > j then A[i]:= A[k] + j;` lines: 2 x pLines subscripts,
  i and k unguarded routine locals, A a bounded local array -- two index findings when the routine is checked }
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

procedure TDLTV240ClibugsBTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240clibugs24b');
  try
    Fx.Put('small\Small20.pas', BigUnit('Small20', CSmallLines));
    Fx.Put('big\Big300.pas', BigUnit('Big300', CBigLines));
    Fx.Put('big\Big200.pas', BigUnit('Big200', CMidLines));
    { small routine: checked, both findings, no note (positive control) }
    var Sm: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('small\Small20.pas'), '--rule', CRule]);
    FRec.Add('small: index findings kept', Sm.StdOut.Contains(CRule), 'small routine lost its finding: ' + Sm.StdOut);
    FRec.Add('small: no cap note', not Sm.StdErr.Contains(CNote), 'small routine capped: ' + Sm.StdErr);
    { 300-line routine: over the cap -- bounded, named on stderr, no finding of the rule }
    var Bg: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('big\Big300.pas'), '--rule', CRule]);
    FRec.Add('big: finishes within bound', Bg.ElapsedMs < CBoundMs, Format('took %d ms (bound %d)', [Bg.ElapsedMs, CBoundMs]));
    FRec.Add('big: stderr note names the routine', Bg.StdErr.Contains(CNote) and Bg.StdErr.Contains('--no-budget'), 'no cap note: ' + Bg.StdErr);
    FRec.Add('big: no finding of the capped rule', not Bg.StdOut.Contains(CRule), 'capped routine still reported: ' + Bg.StdOut);
    { --no-budget lifts the cap (control: the analysis itself is unchanged) }
    var Nb: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('big\Big200.pas'), '--rule', CRule, '--no-budget']);
    FRec.Add('no-budget: routine checked', Nb.StdOut.Contains(CRule) and not Nb.StdErr.Contains(CNote), 'no-budget did not lift the cap: ' + Nb.StdErr);
    { lint-project: one stderr line per phase; none under --json }
    FRec.Add('index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('small'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    var Lp: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-project', '--db', Fx.Db, '--library-db', 'none']);
    FRec.Add('lint-project: phase lines on stderr', Lp.StdErr.Contains('lint-project: project-rules') and
      Lp.StdErr.Contains('lint-project: doc-drift') and Lp.StdErr.Contains('lint-project: report'), 'phase lines missing: ' + Lp.StdErr);
    FRec.Add('lint-project: stdout keeps the report', Lp.StdOut.Contains('finding(s)'), 'report line missing: ' + Lp.StdOut);
    var Lj: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-project', '--db', Fx.Db, '--library-db', 'none', '--json']);
    FRec.Add('lint-project --json: no phase lines', not Lj.StdErr.Contains('lint-project: '), 'phase line under --json: ' + Lj.StdErr);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240ClibugsBTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240ClibugsBTest.V240ClibugsBCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240ClibugsBCheck', ['small: index findings kept', 'small: no cap note', 'big: finishes within bound',
    'big: stderr note names the routine', 'big: no finding of the capped rule', 'no-budget: routine checked', 'index exit 0',
    'lint-project: phase lines on stderr', 'lint-project: stdout keeps the report', 'lint-project --json: no phase lines']);
  TDUnitX.RegisterTestFixture(TDLTV240ClibugsBTest);

end.