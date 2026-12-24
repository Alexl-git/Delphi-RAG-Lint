unit DLT.V250idxmidfp25.Mid;

/// <summary>IDXMIDFP25 (BOUNDPERF26 report): index-possibly-out-of-range goes silent on `A[Mid]` inside a classic
/// binary search -- Lo starts at 0 / Low(A), Hi at High(A) / Length(A) - 1, `while Lo &lt;= Hi`, Mid is the midpoint
/// of the two ((Lo + Hi) div 2, Lo + (Hi - Lo) div 2, (Lo + Hi) shr 1), and Lo / Hi only move inward (Lo := Mid + 1,
/// Hi := Mid - 1). The fixture carries a `// S` marker on each Mid assignment that must stay silent and a `// F`
/// marker on each that must fire (the finding is reported on that line): Hi := Length(A) without - 1, Mid used on
/// another array, a Lo initialised from a parameter. (Lo := Mid + 2, Hi := Mid, Lo &lt; Hi, a second write of Mid and
/// a resize in the loop are silent on the base engine already -- a pre-existing false negative, not pinned here.)</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>IDXMIDFP25 checks over one generated fixture unit.</summary>
  [TestFixture]
  [Category('v250idxmidfp25')]
  TDLTV250IdxmidfpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, runs the engine once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250IdxmidfpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CRule = 'index-possibly-out-of-range';
  CT: TArray<string> = [
    'unit T4;', '', 'interface', '', 'uses', '  System.SysUtils;', '', 'type', '  TIntArr = TArray<Integer>;', '',
    'function S1(const A: array of Integer; X: Integer): Integer;',
    'function S2(const A: TIntArr; X: Integer): Integer;', 'function S3(const A: TIntArr; X: Integer): Integer;',
    'function F1(const A: TIntArr; X: Integer): Integer;', 'function F2(const A, B: TIntArr; X: Integer): Integer;',
    'function F7(const A: TIntArr; X, L0: Integer): Integer;', '', 'implementation', '',
    'function S1(const A: array of Integer; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2; // S', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', 'end;', '',
    'function S2(const A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= Length(A) - 1;', '  while Lo <= Hi do', '  begin',
    '    Mid:= Lo + (Hi - Lo) div 2; // S', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', 'end;', '',
    'function S3(const A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= Low(A);', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) shr 1; // S', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', 'end;', '',
    'function F1(const A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= Length(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2; // F', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', 'end;', '',
    'function F2(const A, B: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2; // F', '    if B[Mid] = X then Exit(Mid);',
    '    if B[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', 'end;', '',
    'function F7(const A: TIntArr; X, L0: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= L0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2; // F', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', 'end;', '', 'end.'];
  CIds: TArray<string> = ['S1', 'S2', 'S3'];
  CCtl: TArray<string> = [
    'control, Hi := Length(A) without - 1 fires', 'control, Mid used on another array fires',
    'control, Lo from a parameter fires'];

{ The report lines of the rule's findings in a lint run, as `,l1,l2,..,`. }
function FindingLines(const pOut: string): string;
const
  CExt = '.pas:';
var
  Line: string;
  P: Integer;
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    Sb.Append(',');
    for Line in pOut.Split([#10]) do
    begin
      P:= Pos(CExt, Line);
      if (P > 0) and ContainsStr(Line, CRule) then
        Sb.Append(Copy(Line, P + Length(CExt), Pos(':', Line, P + Length(CExt)) - P - Length(CExt))).Append(',');
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ The 1-based line numbers of the fixture lines ending in AMarker, as `,l1,l2,..,`. }
function MarkedLines(const AMarker: string): string;
var
  I: Integer;
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    Sb.Append(',');
    for I:= 0 to High(CT) do
      if EndsStr(AMarker, CT[I]) then Sb.Append(I + 1).Append(',');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure TDLTV250IdxmidfpTest.SetupFixture;
var
  Fx: TC4Fx;
  R: TDLRunResult;
  Got, Silent, Fire: string;
  I, Seen: Integer;
begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('v250idxmidfp25');
  try
    Fx.Put('t4\T4.pas', String.Join(#13#10, CT));
    R:= TTwinKit.Eng(Fx, ['lint', Fx.P('t4\T4.pas'), '--rule', CRule, '--no-budget']);
    Got:= FindingLines(R.StdOut);
    Silent:= MarkedLines('// S');
    Fire:= MarkedLines('// F');
    { every marker line is a fixture line: S1..S3 then F1, F2, F7 in text order }
    Seen:= 0;
    for I:= 1 to Length(CT) do
      if ContainsStr(Silent, ',' + IntToStr(I) + ',') and (Seen < Length(CIds)) then
      begin
        FRec.Add('silent: ' + CIds[Seen] + ' binary search midpoint is silent', not ContainsStr(Got, ',' + IntToStr(I) + ','), 'lines ' + Got);
        Inc(Seen);
      end
      else if ContainsStr(Fire, ',' + IntToStr(I) + ',') and (Seen >= Length(CIds)) and (Seen - Length(CIds) < Length(CCtl)) then
      begin
        FRec.Add(CCtl[Seen - Length(CIds)], ContainsStr(Got, ',' + IntToStr(I) + ','), 'lines ' + Got);
        Inc(Seen);
      end;
    FRec.Add('exact findings: the F lines and nothing else', Got = Fire, 'lines ' + Got + ' want ' + Fire);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250IdxmidfpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250IdxmidfpTest.V250IdxmidfpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250IdxmidfpCheck', ['silent: S1 binary search midpoint is silent', 'silent: S2 binary search midpoint is silent',
    'silent: S3 binary search midpoint is silent', 'control, Hi := Length(A) without - 1 fires',
    'control, Mid used on another array fires', 'control, Lo from a parameter fires', 'exact findings: the F lines and nothing else']);
  TDUnitX.RegisterTestFixture(TDLTV250IdxmidfpTest);

end.
