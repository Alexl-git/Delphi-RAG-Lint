unit DLT.V210medbug1.EqualsRules;

/// <summary>Tests of the Equals family: equals-constant-result, equals-without-nil-check, equals-unrelated-types.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210medbug1')]
  TDLV210EqualsRulesTest = class
  public
    /// <summary>An override with one constant answer is reported; a computed answer or a non-override is silent.</summary>
    [Test] procedure ConstantAnswer;
    /// <summary>An unchecked read of the argument is reported; any nil or class test makes it silent.</summary>
    [Test] procedure NoNilCheck;
    /// <summary>Unrelated classes are reported with an index; related, unknown and interface operands are silent.</summary>
    [Test] procedure UnrelatedTypes;
  end;

implementation

// positive-control: equals-constant-result
// positive-control: equals-unrelated-types
// positive-control: equals-without-nil-check

uses
  DLT.V210medbug1.Common;

const
  BODIES: array[0..66] of string = (
    'unit uFx;',
    'interface',
    'type',
    '  TYes = class function Equals(Obj: TObject): Boolean; override; end;',
    '  TNo<T> = class',
    '  public',
    '    function Equals(Obj: TObject): Boolean; override;',
    '  end;',
    '  TPair = class(TEqualityComparer<string>)',
    '    function Equals(const L, R: string): Boolean; override;',
    '  end;',
    '  TOther = class function Equals(A: Integer): Boolean; reintroduce; end;',
    '  TCast = class FId: Integer; function Equals(Obj: TObject): Boolean; override; end;',
    '  TAs = class FId: Integer; function Equals(Obj: TObject): Boolean; override; end;',
    '  TLocal = class FId: Integer; function Equals(Obj: TObject): Boolean; override; end;',
    '  TTyped = class FId: Integer; function Equals(Obj: TObject): Boolean; override; end;',
    '  TIs = class FId: Integer; function Equals(Obj: TObject): Boolean; override; end;',
    '  TNil = class FId: Integer; function Equals(Obj: TObject): Boolean; override; end;',
    '  TAssigned = class FId: Integer; function Equals(Obj: TObject): Boolean; override; end;',
    '  TSame = class FId: Integer; function Equals(Obj: TObject): Boolean; override; end;',
    'implementation',
    'function TYes.Equals(Obj: TObject): Boolean;',
    'begin  // note',
    '  Result:= True;',
    'end;',
    'function TNo<T>.Equals(Obj: TObject): Boolean;',
    'begin',
    '  Exit(False);',
    'end;',
    'function TPair.Equals(const L, R: string): Boolean;',
    'begin',
    '  Result:= L = R;',
    'end;',
    'function TOther.Equals(A: Integer): Boolean;',
    'begin',
    '  Result:= True;',
    'end;',
    'function TCast.Equals(Obj: TObject): Boolean;',
    'begin',
    '  Result:= FId = TCast(Obj).FId;  // NIL',
    'end;',
    'function TAs.Equals(Obj: TObject): Boolean;',
    'begin',
    '  Result:= FId = (Obj as TAs).FId;  // NIL',
    'end;',
    'function TLocal.Equals(Obj: TObject): Boolean;',
    'begin',
    '  var LOther: TLocal:= TLocal(Obj);',
    '  Result:= FId = LOther.FId;  // NIL',
    'end;',
    'function TTyped.Equals(Obj: TObject): Boolean;',
    'begin',
    '  Result:= (Obj.ClassType = ClassType) and (TTyped(Obj).FId = FId);  // NIL',
    'end;',
    'function TIs.Equals(Obj: TObject): Boolean;',
    'begin Result:= (Obj is TIs) and (TIs(Obj).FId = FId); end;',
    'function TNil.Equals(Obj: TObject): Boolean;',
    'begin Result:= (Obj <> nil) and (TNil(Obj).FId = FId); end;',
    'function TAssigned.Equals(Obj: TObject): Boolean;',
    'begin Result:= Assigned(Obj) and (TAssigned(Obj).FId = FId); end;',
    'function TSame.Equals(Obj: TObject): Boolean;',
    'begin Result:= Obj = Self; end;',
    '',
    '',
    '',
    '',
    'end.');

// positive-control: equals-constant-result
procedure TDLV210EqualsRulesTest.ConstantAnswer;
begin
  var LLines: array[0..High(BODIES)] of string;
  for var I: Integer:= 0 to High(BODIES) do
  begin
    LLines[I]:= BODIES[I];
    if (BODIES[I] = 'function TYes.Equals(Obj: TObject): Boolean;') or (BODIES[I] = 'function TNo<T>.Equals(Obj: TObject): Boolean;') then
      LLines[I]:= BODIES[I] + '  // CONST';
  end;
  TShapeFixture.Check('equals-constant-result', '// CONST', LLines, False, False);
end;

// positive-control: equals-without-nil-check
procedure TDLV210EqualsRulesTest.NoNilCheck;
begin
  TShapeFixture.Check('equals-without-nil-check', '// NIL', BODIES);
end;

// positive-control: equals-unrelated-types
procedure TDLV210EqualsRulesTest.UnrelatedTypes;
begin
  TShapeFixture.Check('equals-unrelated-types', '// HIT', [
    'unit uFx;',
    'interface',
    'type',
    '  IThing = interface end;',
    '  TBase = class end;',
    '  TChild = class(TBase) end;',
    '  TOther = class end;',
    '  TOwn = class function Equals(A: TOther): Boolean; reintroduce; overload; end;',
    'implementation',
    'function TOwn.Equals(A: TOther): Boolean; begin Result:= A <> nil; end;',
    'procedure P(B: TBase; C: TChild; O: TOther; W: TOwn; T: TObject; I: IThing; M: TMissing);',
    'begin',
    '  if B.Equals(O) then Exit;  // HIT',
    '  if O.Equals(C) then Exit;  // HIT',
    '  if C.ClassType = TOther then Exit;  // HIT',
    '  if C.ClassType <> TBase then Exit;  // HIT',
    '  if B.Equals(C) then Exit;',
    '  if C.Equals(B) then Exit;',
    '  if T.Equals(O) then Exit;',
    '  if W.Equals(O) then Exit;',
    '  if B.Equals(M) then Exit;',
    '  if M.Equals(B) then Exit;',
    '  if B.ClassType = TChild then Exit;',
    '  if B.ClassType = TBase then Exit;',
    '  if T.ClassType = TOther then Exit;',
    'end;',
    'end.'], True);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210EqualsRulesTest);

end.
