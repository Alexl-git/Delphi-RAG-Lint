unit DLT.V250boundfn25.Shapes;

/// <summary>BOUNDFN25 (false negatives of index-possibly-out-of-range): an index whose upper bound comes from
/// `High(A)` written before a loop is out of range once the array shrinks anywhere in a loop around the access --
/// also after the access (the back edge brings the shrink round) and through a call that takes the array by
/// reference. The fixture's routines F1..F8 must each report the rule (F1 SetLength, F2 Delete, F3 `A := nil` at the
/// loop's end, F4 a var-parameter call at the end, F5 the same call between two accesses; F6 a for loop, F7 a second
/// write of Mid, F8 Hi := High(A) + 1 -- the last three fire on the base engine already, positive controls); S1..S4
/// must stay silent (S1 the shrink after the loop, S2 a call taking the array by value, S4 the index-safe steps
/// Lo := Mid + 2 / Hi := Mid, which never leave the starting bounds).</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>BOUNDFN25 checks over one generated fixture unit.</summary>
  [TestFixture]
  [Category('v250boundfn25')]
  TDLTV250BoundfnTest = class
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
    procedure V250BoundfnCheck(const pId: string);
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
   'unit T5;', '', 'interface', '', 'type', '  TIntArr = TArray<Integer>;', '', 'implementation', '',
    'procedure Shrink(var A: TIntArr);', 'begin', '  SetLength(A, 0);', 'end;', '',
    'function Peek(const A: TIntArr): Integer;', 'begin', '  Result:= Length(A);', 'end;', '',
    'function F1(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '    SetLength(A, Length(A) - 1);', '  end;', 'end;',
    '', 'function F2(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '    Delete(A, 0, 1);', '  end;', 'end;', '',
    'function F3(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '    A:= nil;', '  end;', 'end;', '',
    'function F4(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '    Shrink(A);', '  end;', 'end;', '',
    'function F5(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);', '    Shrink(A);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', 'end;', '',
    'function F6(var A: TIntArr): Integer;', 'var', '  I, Hi: Integer;', 'begin', '  Result:= 0;',
    '  Hi:= High(A);', '  for I:= 0 to 3 do', '  begin', '    Result:= Result + A[Hi];',
    '    SetLength(A, Length(A) - 1);', '  end;', 'end;', '', 'function F7(var A: TIntArr; X: Integer): Integer;',
    'var', '  Lo, Hi, Mid: Integer;', 'begin', '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);',
    '  while Lo <= Hi do', '  begin', '    Mid:= (Lo + Hi) div 2;', '    Mid:= Mid + 1;',
    '    if A[Mid] = X then Exit(Mid);', '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;',
    'end;', '', 'function F8(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A) + 1;', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', 'end;', '',
    'function S1(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '  end;', '  SetLength(A, 0);', 'end;', '',
    'function S2(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 1 else Hi:= Mid - 1;', '    Result:= Peek(A);', '  end;', 'end;', '',
    'function S4(var A: TIntArr; X: Integer): Integer;', 'var', '  Lo, Hi, Mid: Integer;', 'begin',
    '  Result:= -1;', '  Lo:= 0;', '  Hi:= High(A);', '  while Lo <= Hi do', '  begin',
    '    Mid:= (Lo + Hi) div 2;', '    if A[Mid] = X then Exit(Mid);',
    '    if A[Mid] < X then Lo:= Mid + 2 else Hi:= Mid;', '  end;', 'end;', '', 'end.'];
  { each check id names its fixture routine as its second word }
  CFireIds: TArray<string> = [
    'fires: F1 SetLength at the loop end', 'fires: F2 Delete at the loop end', 'fires: F3 A := nil at the loop end',
    'fires: F4 a var-parameter call at the loop end', 'fires: F5 a var-parameter call between the accesses',
    'control: F6 a for loop shrinking A fires', 'control: F7 a second write of Mid fires',
    'control: F8 Hi := High(A) + 1 fires'];
  CSilentIds: TArray<string> = [
    'silent: S1 the shrink after the loop', 'silent: S2 a call taking A by value',
    'silent: S4 Lo := Mid + 2 / Hi := Mid stays within the bounds'];
  CExactId = 'exact findings: the F routines and nothing else';
  CWant = ',F1,F2,F3,F4,F5,F6,F7,F8,';  { the routines of CFireIds, in report order }

{ The routines the rule reports in a lint run, as `,R1,R2,..,` in report order. }
function FiredIn(const pOut: string): string;
const
  CTag = '(in ';
var
  Line: string;
  P, Q: Integer;
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    Sb.Append(',');
    for Line in pOut.Split([#10]) do
    begin
      P:= Pos(CTag, Line);
      if (P = 0) or not ContainsStr(Line, CRule) then Continue;
      Q:= Pos(';', Line, P);
      if Q > 0 then Sb.Append(Copy(Line, P + Length(CTag), Q - P - Length(CTag))).Append(',');
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ The fixture routine a check id names: its second word. }
function RoutineOf(const pId: string): string;
begin
  Result:= Copy(pId, Pos(' ', pId) + 1, MaxInt);
  Result:= Copy(Result, 1, Pos(' ', Result) - 1);
end;

procedure TDLTV250BoundfnTest.SetupFixture;
var
  Fx: TC4Fx;
  R: TDLRunResult;
  Got, Id: string;
begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('v250boundfn25');
  try
    Fx.Put('t5\T5.pas', String.Join(#13#10, CT));
    R:= TTwinKit.Eng(Fx, ['lint', Fx.P('t5\T5.pas'), '--rule', CRule, '--no-budget']);
    Got:= FiredIn(R.StdOut);
    for Id in CFireIds do
      FRec.Add(Id, ContainsStr(Got, ',' + RoutineOf(Id) + ','), 'fired ' + Got);
    for Id in CSilentIds do
      FRec.Add(Id, not ContainsStr(Got, ',' + RoutineOf(Id) + ','), 'fired ' + Got);
    FRec.Add(CExactId, Got = CWant, 'fired ' + Got + ' want ' + CWant);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250BoundfnTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250BoundfnTest.V250BoundfnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250BoundfnCheck', CFireIds + CSilentIds + [CExactId]);
  TDUnitX.RegisterTestFixture(TDLTV250BoundfnTest);

end.