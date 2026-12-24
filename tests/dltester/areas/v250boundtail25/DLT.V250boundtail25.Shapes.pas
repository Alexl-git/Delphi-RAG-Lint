unit DLT.V250boundtail25.Shapes;

/// <summary>BOUNDTAIL25 (false positives of index-possibly-out-of-range). S01..S06: an array proven large enough -- by a
/// leave guard on its length or by a dominating SetLength -- that only grows afterwards (`A := A + [I]`, Insert,
/// `SetLength(A, Length(A) + 1)`) keeps every index proven before. S11..S17: `InRange(I, lo, hi)`, bare or qualified by
/// its unit, bounds I like the two comparisons it stands for. All S routines must stay silent. The F routines must
/// keep firing: F01..F11 no size proof (an unguarded `Hi := High(A)` is -1 for an empty A) or a change that is no
/// append, F21..F28 InRange calls that do not bound I to A.</summary>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>BOUNDTAIL25 checks over one generated fixture unit.</summary>
  [TestFixture]
  [Category('v250boundtail25')]
  TDLTV250BoundtailTest = class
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
    procedure V250BoundtailCheck(const pId: string);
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
    'unit T5;', '', 'interface', '', 'uses', '  System.Math;', '', 'type', '  TIntArr = TArray<Integer>;', '',
    'implementation', '', 'procedure Shrink(var A: TIntArr);', 'begin', '  SetLength(A, 0);', 'end;', '',
    'function S01(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  if Length(A) = 0 then Exit;', '  Hi:= High(A);',
    '  for J:= 0 to 3 do', '  begin', '    Inc(Result, A[Hi]);', '    A:= A + [J];', '  end;', 'end;', '',
    'function S02(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  if A = nil then Exit;', '  Hi:= Length(A) - 1;',
    '  for J:= 0 to 3 do', '  begin', '    Inc(Result, A[Hi]);', '    SetLength(A, Length(A) + 1);', '  end;', 'end;',
    '', 'function S03(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, 5);', '  Hi:= High(A);', '  for J:= 0 to 3 do',
    '  begin', '    Inc(Result, A[Hi]);', '    A:= A + [J];', '  end;', 'end;', '',
    'function S04(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, 5);', '  I:= 4;', '  for J:= 0 to 3 do',
    '  begin', '    Inc(Result, A[I]);', '    Insert(J, A, 0);', '  end;', 'end;', '',
    'function S05(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, X);', '  I:= 0;', '  while I < X do', '  begin',
    '    Inc(Result, A[I]);', '    A:= A + [I];', '    Inc(I);', '  end;', 'end;', '',
    'function S06(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  if (Length(A) < 2) or (X < 0) then Exit;',
    '  Hi:= High(A) - 1;', '  for J:= 0 to 3 do', '  begin', '    Inc(Result, A[Hi]);', '    A:= A + [J];', '  end;',
    'end;', '', 'function S11(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if Math.InRange(I, Low(A), High(A)) then Result:= A[I];', 'end;', '',
    'function S12(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if not System.Math.InRange(I, 0, Length(A) - 1) then Exit;', '  Result:= A[I];', 'end;', '',
    'function S13(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if (X > 0) and Math.InRange(I, 0, High(A)) and (A[I] > 3) then Result:= 1;', 'end;', '',
    'function S14(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if (X > 0) or not Math.InRange(I, 0, High(A)) then Exit;', '  J:= I;', '  Result:= A[J];', 'end;', '',
    'function S15(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, 9);', '  I:= Pos(''x'', S) * 7;',
    '  if not Math.InRange(I, 0, 8) then Exit;', '  J:= I div 2;', '  Result:= A[J];', 'end;', '',
    'function S16(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if InRange(I, Low(A), High(A)) then Result:= A[I];', 'end;', '',
    'function S17(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if not InRange(I, 0, Length(A) - 1) then Exit;', '  Result:= A[I];', 'end;', '',
    'function F01(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  Hi:= High(A);', '  for J:= 0 to 3 do', '  begin',
    '    Inc(Result, A[Hi]);', '    A:= A + [J];', '  end;', 'end;', '',
    'function F02(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  if Length(A) = 0 then Exit;', '  Hi:= High(A);',
    '  for J:= 0 to 3 do', '  begin', '    Inc(Result, A[Hi]);', '    SetLength(A, Length(A) - 1);', '  end;', 'end;',
    '', 'function F03(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, 5);', '  I:= 4;', '  for J:= 0 to 3 do',
    '  begin', '    Inc(Result, A[I]);', '    Delete(A, 0, 1);', '  end;', 'end;', '',
    'function F04(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  if Length(A) = 0 then Exit;', '  Hi:= High(A);',
    '  for J:= 0 to 3 do', '  begin', '    Inc(Result, A[Hi]);', '    A:= A + [J];', '    Shrink(A);', '  end;',
    'end;', '', 'function F05(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, 5);', '  I:= 4;', '  for J:= 0 to 3 do',
    '  begin', '    Inc(Result, A[I]);', '    A:= A + [J];', '    Shrink(A);', '  end;', 'end;', '',
    'function F06(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, 5);', '  I:= 4;', '  for J:= 0 to 3 do',
    '  begin', '    Inc(Result, A[I]);', '    A:= B + [J];', '  end;', 'end;', '',
    'function F07(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, 5);', '  I:= 4;', '  for J:= 0 to 3 do',
    '  begin', '    Inc(Result, A[I]);', '    SetLength(A, Length(A) + X);', '  end;', 'end;', '',
    'function F08(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  SetLength(A, Length(A) + 1);', '  A:= A + [X];',
    '  I:= Length(A);', '  Result:= A[I];', 'end;', '',
    'function F09(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  if Length(A) = 0 then Exit;', '  SetLength(A, X);',
    '  Hi:= High(A);', '  for J:= 0 to 3 do', '  begin', '    Inc(Result, A[Hi]);', '    A:= A + [J];', '  end;',
    'end;', '', 'function F10(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  if Length(A) < 2 then Exit;', '  Hi:= High(A) - 2;',
    '  for J:= 0 to 3 do', '  begin', '    Inc(Result, A[Hi]);', '    A:= A + [J];', '  end;', 'end;', '',
    'function F11(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  for J:= 0 to 3 do', '  begin',
    '    if Length(A) = 0 then Exit;', '    Hi:= High(A);', '    Inc(Result, A[Hi + 0] + A[Hi]);',
    '    SetLength(A, X);', '    Hi:= High(A);', '    Inc(Result, A[Hi]);', '  end;', 'end;', '',
    'function F21(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if InRange(I, 0, Length(A)) then Result:= A[I];', 'end;', '',
    'function F22(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if Math.InRange(I, 0, Length(A)) then Result:= A[I];', 'end;', '',
    'function F23(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if Math.InRange(I, Low(B), High(B)) then Result:= A[I];', 'end;', '',
    'function F24(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if Math.InRange(I, 0, High(A)) then Exit;', '  Result:= A[I];', 'end;', '',
    'function F25(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if Math.InRange(I, 0, High(A)) or (X > 0) then Result:= A[I];', 'end;', '',
    'function F26(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) - 1;',  { can be -1; Pos * 7 never is }
    '  if Math.InRange(I, -1, High(A)) then Result:= A[I];', 'end;', '',
    'function F27(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if Math.InRange(J, 0, High(A)) then Result:= A[I];', 'end;', '',
    'function F28(var A: TIntArr; const B: TIntArr; X: Integer; const S: string): Integer;', 'var',
    '  I, J, Hi: Integer;', 'begin', '  Result:= 0;', '  I:= Pos(''x'', S) * 7;',
    '  if Other.InRange(I, 0, High(A)) then Result:= A[I];', 'end;', '', 'end.'];
  { each check id names its fixture routine as its second word }
  CFireIds: TArray<string> = [
    'fires: F01 append with no guard (an empty A reads A[-1])',
    'fires: F02 a shrink in the loop behind the guard',
    'fires: F03 Delete in the loop',
    'fires: F04 append plus a var-parameter call behind the guard',
    'fires: F05 append plus a var-parameter call after SetLength',
    'fires: F06 another array plus an element assigned',
    'fires: F07 SetLength(A, Length(A) + X), X unknown',
    'fires: F08 an index read after the append',
    'fires: F09 A resized between the guard and High(A)',
    'fires: F10 High(A) - 2 behind a two-element guard',
    'fires: F11 a resize later in the loop',
    'fires: F21 InRange up to Length(A)',
    'fires: F22 Math.InRange up to Length(A)',
    'fires: F23 Math.InRange with the bounds of B',
    'fires: F24 the leaving branch inverted',
    'fires: F25 Math.InRange in an or-chain',
    'fires: F26 Math.InRange from -1',
    'fires: F27 Math.InRange of another variable',
    'fires: F28 an InRange of another qualifier'];
  CSilentIds: TArray<string> = [
    'silent: S01 append after a non-empty guard',
    'silent: S02 SetLength + 1 after an A = nil guard',
    'silent: S03 append after SetLength(A, 5), High(A)',
    'silent: S04 Insert after SetLength(A, 5), a constant index',
    'silent: S05 append after SetLength(A, X), a while counter',
    'silent: S06 append, High(A) - 1 behind a two-element guard',
    'silent: S11 if Math.InRange(I, Low(A), High(A))',
    'silent: S12 not System.Math.InRange(..) then Exit',
    'silent: S13 Math.InRange in an and-chain',
    'silent: S14 or not Math.InRange(..) then Exit, copied index',
    'silent: S15 Math.InRange with constant bounds of a sized array',
    'silent: S16 control: unqualified InRange',
    'silent: S17 control: not InRange then Exit'];
  CExactId = 'exact findings: the F routines and nothing else';
  CWant = ',F01,F02,F03,F04,F05,F06,F07,F08,F09,F10,F11,F21,F22,F23,F24,F25,F26,F27,F28,';  { the routines of CFireIds, in report order }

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

procedure TDLTV250BoundtailTest.SetupFixture;
var
  Fx: TC4Fx;
  R: TDLRunResult;
  Got, Id: string;
begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('v250boundtail25');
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

procedure TDLTV250BoundtailTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250BoundtailTest.V250BoundtailCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250BoundtailCheck', CFireIds + CSilentIds + [CExactId]);
  TDUnitX.RegisterTestFixture(TDLTV250BoundtailTest);

end.