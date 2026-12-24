unit DLT.V260boundleft26.Shapes;

/// <summary>BOUNDLEFT26 (index-possibly-out-of-range). F01..F06: an index copied once from the size of A (`Hi := High(A)`) while A
/// is shortened before the read or later in the loop around it. S01..S08: the condition of an if / while around the read proves
/// how many elements A holds. S11..S14: an array literal does. F11..F23 must keep firing: a condition or literal that proves too
/// little, or a shrink after it. S21..S30 are controls of F01..F06: the shrink never reaches the read.</summary>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>BOUNDLEFT26 checks over one generated fixture unit.</summary>
  [TestFixture]
  [Category('v260boundleft26')]
  TDLTV260BoundleftTest = class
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
    procedure V260BoundleftCheck(const pId: string);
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
    'unit T5;',
    '',
    'interface',
    '',
    'type',
    '  TIntArr = TArray<Integer>;',
    '',
    'implementation',
    '',
    'function F01(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  for J:= 0 to 3 do begin Inc(Result, A[Hi]); SetLength(A, Length(A) - 1); end;',
    'end;',
    '',
    'function F02(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= Length(A) - 1;',
    '  if Hi < 0 then Exit;',
    '  while X > 0 do begin Inc(Result, A[Hi]); Delete(A, 0, 1); Dec(X); end;',
    'end;',
    '',
    'function F03(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi >= 0 then',
    '    for J:= 0 to 3 do begin Inc(Result, A[Hi]); SetLength(A, Length(A) - 1); end;',
    'end;',
    '',
    'function F04(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  repeat Inc(Result, A[Hi]); A:= nil; Dec(X); until X < 0;',
    'end;',
    '',
    'function F05(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  for J:= 0 to 3 do begin SetLength(A, Length(A) - 1); Inc(Result, A[Hi]); end;',
    'end;',
    '',
    'function F06(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  SetLength(A, Hi);',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function F11(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) > 0 then begin Hi:= High(A) - 1; Result:= A[Hi]; end;',
    'end;',
    '',
    'function F12(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) >= 0 then begin Hi:= High(A); Result:= A[Hi]; end;',
    'end;',
    '',
    'function F13(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if (X > 0) or (Length(A) > 0) then begin Hi:= High(A); Result:= A[Hi]; end;',
    'end;',
    '',
    'function F14(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) > 0 then begin SetLength(A, X); Hi:= High(A); Result:= A[Hi]; end;',
    'end;',
    '',
    'function F15(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) > 0 then begin Hi:= High(A); for J:= 0 to 3 do begin Inc(Result, A[Hi]); SetLength(A, Length(A) - 1); end; end;',
    'end;',
    '',
    'function F16(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= [];',
    '  Hi:= High(A);',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function F17(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= [1, 2, 3];',
    '  Hi:= High(A) - 3;',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function F18(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= [1, 2, 3];',
    '  Hi:= 3;',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function F19(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if X > 0 then A:= [1];',
    '  Hi:= High(A);',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function F20(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) > 0 then Inc(X) else begin Hi:= High(A); Result:= A[Hi]; end;',
    'end;',
    '',
    'function F21(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= [1, 2, 3];',
    '  if X > 0 then A:= nil;',
    '  Hi:= High(A);',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function F22(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= [1, 2, 3];',
    '  Delete(A, 0, X);',
    '  Hi:= High(A);',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function F23(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if not (Length(A) > 0) then begin Hi:= High(A); Result:= A[Hi]; end;',
    'end;',
    '',
    'function S01(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) > 0 then',
    '  begin',
    '    Hi:= High(A);',
    '    Result:= A[Hi];',
    '  end;',
    'end;',
    '',
    'function S02(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) > 0 then',
    '  begin',
    '    Hi:= High(A);',
    '    for J:= 0 to 3 do begin Inc(Result, A[Hi]); A:= A + [J]; end;',
    '  end;',
    'end;',
    '',
    'function S03(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if (X > 0) and (Length(A) >= 2) then',
    '  begin',
    '    Hi:= High(A) - 1;',
    '    Result:= A[Hi];',
    '  end;',
    'end;',
    '',
    'function S04(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if A <> nil then',
    '  begin',
    '    Hi:= Length(A) - 1;',
    '    Result:= A[Hi];',
    '  end;',
    'end;',
    '',
    'function S05(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) = 0 then Result:= 1 else begin Hi:= High(A); Result:= A[Hi]; end;',
    'end;',
    '',
    'function S06(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  while Length(A) > 0 do begin Hi:= High(A); Inc(Result, A[Hi]); SetLength(A, Hi); end;',
    'end;',
    '',
    'function S07(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if High(A) >= 0 then begin Hi:= High(A); Result:= A[Hi]; end;',
    'end;',
    '',
    'function S08(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  if Length(A) <> 0 then begin Hi:= High(A); Result:= A[Hi]; end;',
    'end;',
    '',
    'function S11(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= [1, 2, 3];',
    '  Hi:= High(A);',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function S12(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= [1, 2, 3];',
    '  Hi:= High(A) - 2;',
    '  for J:= 0 to 3 do begin Inc(Result, A[Hi]); A:= A + [J]; end;',
    'end;',
    '',
    'function S13(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= [1, 2, 3];',
    '  I:= 2;',
    '  Result:= A[I];',
    'end;',
    '',
    'function S14(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  A:= TIntArr.Create(1, 2, 3);',
    '  Hi:= High(A);',
    '  Result:= A[Hi];',
    'end;',
    '',
    'function S21(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  for J:= 0 to 3 do begin Inc(Result, A[Hi]); A:= A + [J]; end;',
    'end;',
    '',
    'function S22(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  for J:= 0 to 3 do Inc(Result, A[Hi]);',
    '  SetLength(A, 0);',
    'end;',
    '',
    'function S23(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  while Hi >= 0 do begin Inc(Result, A[Hi]); SetLength(A, Length(A) - 1); Hi:= High(A); end;',
    'end;',
    '',
    'function S24(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  while Hi >= 0 do begin Inc(Result, A[Hi]); SetLength(A, Length(A) - 1); Dec(Hi); end;',
    'end;',
    '',
    'function S25(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  if X > 0 then SetLength(A, 0) else Result:= A[Hi];',
    'end;',
    '',
    'function S26(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  for J:= 0 to 3 do begin Inc(Result, A[Hi]); if X > J then begin SetLength(A, 0); Exit; end; end;',
    'end;',
    '',
    'function S27(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  for J:= 0 to 3 do begin Inc(Result, A[Hi]); if X > J then begin SetLength(A, 0); Break; end; end;',
    'end;',
    '',
    'function S28(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= High(A);',
    '  if Hi < 0 then Exit;',
    '  for J:= 0 to 3 do begin if Hi >= Length(A) then Exit; Inc(Result, A[Hi]); SetLength(A, Length(A) - 1); end;',
    'end;',
    '',
    'function S29(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  Hi:= Length(A);',
    '  SetLength(A, Hi + 1);',
    '  A[Hi]:= X;',
    'end;',
    '',
    'function S30(var A: TIntArr; X: Integer): Integer;',
    'var',
    '  I, J, Hi: Integer;',
    'begin',
    '  Result:= 0;',
    '  for J:= 1 to 2 do begin',
    '    Hi:= Length(A);',
    '    if X > 0 then begin SetLength(A, Hi + 1); A[Hi]:= X; end',
    '    else SetLength(A, Hi + X * X);',
    '  end;',
    'end;',
    '',
    'end.'];
  { each check id names its fixture routine as its second word }
  CFireIds: TArray<string> = [
    'fires: F01 Hi < 0 leaves, SetLength - 1 in the for loop (missed on the base)',
    'fires: F02 Length(A) - 1, Delete in the while loop (missed on the base)',
    'fires: F03 if Hi >= 0 around the shrinking loop (missed on the base)',
    'fires: F04 A := nil in a repeat loop (missed on the base)',
    'fires: F05 the shrink ahead of the read in the loop (missed on the base)',
    'fires: F06 SetLength(A, Hi) straight after the guard (missed on the base)',
    'fires: F11 High(A) - 1 inside Length(A) > 0',
    'fires: F12 Length(A) >= 0 says nothing',
    'fires: F13 Length(A) > 0 in an or',
    'fires: F14 A resized inside the guard',
    'fires: F15 a shrinking loop inside the guard',
    'fires: F16 the empty literal',
    'fires: F17 High(A) - 3 of three elements',
    'fires: F18 constant index 3 of three elements',
    'fires: F19 a literal assigned on one branch only',
    'fires: F20 the else branch of Length(A) > 0',
    'fires: F21 A := nil after the literal',
    'fires: F22 Delete after the literal',
    'fires: F23 not (Length(A) > 0)'];
  CSilentIds: TArray<string> = [
    'silent: S01 High(A) inside if Length(A) > 0',
    'silent: S02 appends in a loop inside the guard',
    'silent: S03 Length(A) >= 2 in an and, High(A) - 1',
    'silent: S04 if A <> nil',
    'silent: S05 the else branch of Length(A) = 0',
    'silent: S06 while Length(A) > 0, shrunk after the read',
    'silent: S07 if High(A) >= 0',
    'silent: S08 if Length(A) <> 0',
    'silent: S11 High(A) after a literal',
    'silent: S12 High(A) - 2 of three elements, appends after',
    'silent: S13 a constant index within the literal',
    'silent: S14 TIntArr.Create(1, 2, 3)',
    'silent: S21 control: appends only behind Hi < 0',
    'silent: S22 control: the shrink after the loop',
    'silent: S23 control: Hi read again after the shrink',
    'silent: S24 control: Hi and A shrink together',
    'silent: S25 control: the shrink on the other branch',
    'silent: S26 control: the shrink leaves by Exit',
    'silent: S27 control: the shrink leaves by Break',
    'silent: S28 control: Hi checked against Length(A) in the loop',
    'silent: S29 control: SetLength(A, Hi + 1) grows from the copy',
    'silent: S30 control: the same in a loop, one branch each'];
  CExactId = 'exact findings: the F routines and nothing else';
  CWant = ',F01,F02,F03,F04,F05,F06,F11,F12,F13,F14,F15,F16,F17,F18,F19,F20,F21,F22,F23,';  { the routines of CFireIds, in report order }

{ The routines the rule reports in a lint run, as `,R1,R2,..,` in report order. }
function FiredIn(const pOut: string): string;
const
  CTag = '(in ';
var
  Line: string;
  P: Integer;
  Q: Integer;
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

procedure TDLTV260BoundleftTest.SetupFixture;
var
  Fx: TC4Fx;
  R: TDLRunResult;
  Got: string;
  Id: string;
begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('v260boundleft26');
  try
    Fx.Put('t5\T5.pas', String.Join(#13#10, CT));
    R:= TTwinKit.Eng(Fx, ['lint', Fx.P('t5\T5.pas'), '--rule', CRule, '--no-budget']);
    Got:= FiredIn(R.StdOut);
    for Id in CFireIds do
      FRec.Add(Id, ContainsStr(Got, ',' + RoutineOf(Id) + ','), 'fired ' + Got);
    for Id in CSilentIds do
      FRec.Add(Id, not ContainsStr(Got, ',' + RoutineOf(Id) + ','), 'fired ' + Got);
    FRec.Add(CExactId, SameStr(Got, CWant), 'fired ' + Got + ' want ' + CWant);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260BoundleftTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260BoundleftTest.V260BoundleftCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260BoundleftCheck', CFireIds + CSilentIds + [CExactId]);
  TDUnitX.RegisterTestFixture(TDLTV260BoundleftTest);

end.