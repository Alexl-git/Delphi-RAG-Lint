unit DLT.V250boundperf25b.Bounds;

/// <summary>BOUNDPERF25B: a small private routine that subscripts a field array with its parameter is checked
/// against every call site, and each access of a long caller looks back over the caller's earlier statements
/// (SiblingSide: is the then-branch a leave / a grow of the array). That look-back built the text of every earlier
/// then-branch and ran a regular expression on it, and every access also re-walked the routine for the names a
/// nested routine mentions (NamedElsewhere) and re-scanned all events of the index (EventsIn) -- quadratic in the
/// caller's length (VARINSP: 34,259 calls, 38 s). The answers are now kept per routine and name, and a statement
/// that cannot start with exit / continue / break / SetLength never builds its text. A VARINSP-shaped caller of 200
/// loop blocks must be checked within a bound with the same finding; controls: a caller guarded by exit / raise is
/// silent, an unguarded and a half-guarded caller report.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>BOUNDPERF25B checks over generated fixtures (one 200-block caller, two small control units).</summary>
  [TestFixture]
  [Category('v250boundperf25b')]
  TDLTV250Boundperf25bTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixtures, indexes them, runs the engine and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250Boundperf25bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'index-possibly-out-of-range';
  NO_LIBRARY = 'none';
  { c80fb76a4 (BOUNDPERF25) needs 25 s for 200 blocks on the test machine; 2 s with this change; the bound leaves room for a loaded machine }
  CBoundMs = 6_000;
  CBlocks = 200;
  CStatements = 8;
  CSafe = 'unit CtlS;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TCtlS = class'#13#10'  strict private'#13#10 +
    '    FA: array[0..9] of Integer;'#13#10'    procedure Check(const ps: Integer);'#13#10'  public'#13#10 +
    '    procedure Twice(m: Integer);'#13#10'    procedure Either(m: Integer);'#13#10'    procedure Raiser(m: Integer);'#13#10 +
    '  end;'#13#10#13#10'implementation'#13#10#13#10'procedure TCtlS.Check(const ps: Integer);'#13#10'begin'#13#10 +
    '  FA[ps]:= 1;'#13#10'end;'#13#10#13#10'procedure TCtlS.Twice(m: Integer);'#13#10'begin'#13#10'  if m < 0 then Exit;'#13#10 +
    '  if m > 9 then Exit;'#13#10'  Check(m);'#13#10'end;'#13#10#13#10'procedure TCtlS.Either(m: Integer);'#13#10'begin'#13#10 +
    '  if (m < 0) or (m > 9) then'#13#10'    Exit;'#13#10'  Check(m);'#13#10'end;'#13#10#13#10 +
    'procedure TCtlS.Raiser(m: Integer);'#13#10'begin'#13#10'  if m > 9 then raise Exception.Create(''x'');'#13#10 +
    '  if m < 0 then Exit;'#13#10'  Check(m);'#13#10'end;'#13#10#13#10'end.'#13#10;
  CUnsafe = 'unit CtlU;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TCtlU = class'#13#10'  strict private'#13#10 +
    '    FA: array[0..9] of Integer;'#13#10'    procedure Check(const ps: Integer);'#13#10'  public'#13#10 +
    '    procedure Unsafe(m: Integer);'#13#10'    procedure Half(m: Integer);'#13#10 +
    '  end;'#13#10#13#10'implementation'#13#10#13#10'procedure TCtlU.Check(const ps: Integer);'#13#10'begin'#13#10 +
    '  FA[ps]:= 1;'#13#10'end;'#13#10#13#10'procedure TCtlU.Unsafe(m: Integer);'#13#10'begin'#13#10'  Check(m);'#13#10'end;'#13#10#13#10 +
    'procedure TCtlU.Half(m: Integer);'#13#10'begin'#13#10'  if m > 9 then Exit;'#13#10'  Check(m);'#13#10'end;'#13#10#13#10'end.'#13#10;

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

procedure TDLTV250Boundperf25bTest.SetupFixture;
const
  CViWant = '18:3  [hint] index-possibly-out-of-range: Parameter ''ps'' reaches FA[ps] at line 18 with no guard bounding it ' +
    'to FA''s range on both sides -- check it before the access; ERangeError is only the last resort (in TVi.Check; fix ' +
    'raises EArgumentOutOfRangeException at line 18)|';
  CUnsafeWant = '19:3  [hint] index-possibly-out-of-range: Parameter ''ps'' reaches FA[ps] at line 19 with no guard bounding ' +
    'it to FA''s range on both sides -- check it before the access; ERangeError is only the last resort (in TCtlU.Check; ' +
    'fix raises EArgumentOutOfRangeException at line 19)|';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250boundperf25b');
  try
    Fx.Put('src\Vi.pas', ViUnit(CBlocks));
    Fx.Put('src\CtlS.pas', CSafe);
    Fx.Put('src\CtlU.pas', CUnsafe);
    var Db: string:= Fx.P('bp25b.sqlite');
    var Ix: TDLRunResult:= TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Db, '--library-db', NO_LIBRARY]);
    FRec.Add('index of the fixtures exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    { the caller-side analysis needs the index: a 200-block caller of four calls, analysed in full (--no-budget) }
    var Vi: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('src\Vi.pas'), '--db', Db, '--library-db', NO_LIBRARY, '--rule', CRule, '--no-budget']);
    FRec.Add('vi: finishes within bound', Vi.ElapsedMs < CBoundMs, Format('took %d ms (bound %d)', [Vi.ElapsedMs, CBoundMs]));
    FRec.Add('vi: the finding, unchanged', FindingTails(Vi.StdOut) = CViWant,  // dl:ok string-equality-comparison@f06b -- REVIEWED 2026-12-23 BOUNDPERF25B: byte-identical findings are the point; case matters
      'got: ' + FindingTails(Vi.StdOut));
    { controls: callers guarded by exit / raise prove the parameter (silent); unguarded and half-guarded callers do not }
    var Sf: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('src\CtlS.pas'), '--db', Db, '--library-db', NO_LIBRARY, '--rule', CRule, '--no-budget']);
    FRec.Add('ctl: callers guarded by Exit / raise are silent', (FindingTails(Sf.StdOut) = '') and Sf.StdOut.Contains('0 finding(s)'),
      'got: ' + FindingTails(Sf.StdOut));
    var Us: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('src\CtlU.pas'), '--db', Db, '--library-db', NO_LIBRARY, '--rule', CRule, '--no-budget']);
    FRec.Add('ctl: unguarded and half-guarded callers report', FindingTails(Us.StdOut) = CUnsafeWant,  // dl:ok string-equality-comparison@c101 -- REVIEWED 2026-12-23 BOUNDPERF25B: byte-identical findings are the point; case matters
      'got: ' + FindingTails(Us.StdOut));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250Boundperf25bTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250Boundperf25bTest.V250Boundperf25bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250Boundperf25bCheck', ['index of the fixtures exits 0', 'vi: finishes within bound',
    'vi: the finding, unchanged', 'ctl: callers guarded by Exit / raise are silent',
    'ctl: unguarded and half-guarded callers report']);
  TDUnitX.RegisterTestFixture(TDLTV250Boundperf25bTest);

end.
