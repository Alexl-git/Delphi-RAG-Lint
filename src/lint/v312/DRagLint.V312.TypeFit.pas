unit DRagLint.V312.TypeFit;  // dl:ok cycle-participant-unit@dfd1 -- REVIEWED 2026-12-29 EMPTYARGS312: Autofix, FixProof and the proofs of single rules are one group; every way back is an implementation-section uses

{ EMPTYARGS312: two questions of the compiler about types that a fix has to answer first (dcc32 37.0).
  `X is not C` takes the name of a class and no class reference: `X is not Box.ItemClass` is E2010 or E2012, where `X is Box.ItemClass`
  compiles. And `if C then A else B` needs two branches of types that fit each other, while two assignments need only the target:
  TComponent and Pointer, a Variant and anything else, a class and an interface, a PChar and a literal are E2010. }

interface

uses
  TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Lint.FixProof
  ;

/// <summary>Does `X is not C` compile for a finding of is-not-operator: is C the name of a class?</summary>
/// <param name="AFinding">A finding at `not (X is C)`.</param>
/// <param name="AReason">Out: why not; '' when it does.</param>
/// <returns>False for a class reference, and when no index declares a class of the name.</returns>
/// <remarks>Reads AutofixStore and the libraries of SetFixProofLibraries.</remarks>
function IsNotCompiles(const AFinding: TLintFinding; out AReason: string): Boolean;

/// <summary>Can both values be the branches of one if expression that goes to a target of type ATarget?</summary>
/// <param name="AProof">The opened unit; its Why gets the reason.</param>
/// <param name="ATarget">The type of the target, normalised (NormType).</param>
/// <param name="AThen">The first value.</param>
/// <param name="AElse">The second value.</param>
/// <returns>False when the types do not fit, when one is not known, or when a cast can stop dcc32 with an internal error.</returns>
/// <remarks>Reads AutofixStore and the libraries of SetFixProofLibraries.</remarks>
function BranchesFit(var AProof: TProof; const ATarget: string; const AThen, AElse: TTSNode): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V312.StyleProof  // dl:ok circular-uses@0592 -- REVIEWED 2026-12-29 EMPTYARGS312: FixProof asks this unit from its implementation section, as one rule of its list
  ;

const
  BASE_CLASS   = 'class';
  BASE_POINTER = 'pointer';
  { what TypeOfBranch answers for a value without a declared type }
  OF_NIL       = 'nil';
  OF_NUMBER    = 'number';
  OF_TEXT      = 'text';
  OF_BOOLEAN   = 'boolean';
  NUMBERS: array[0..32] of string = (OF_NUMBER, 'integer', 'cardinal', 'int64', 'uint64', 'byte', 'word', 'shortint', 'smallint', 'longint',
    'longword', 'nativeint', 'nativeuint', 'fixedint', 'fixeduint', 'int8', 'int16', 'int32', 'uint8', 'uint16', 'uint32', 'dword',
    'double', 'single', 'extended', 'currency', 'real', 'comp', 'tdatetime', 'tdate', 'ttime', 'thandle', 'hwnd');
  WIDE_NUMBERS: array[0..1] of string = ('int64', 'uint64');
  STRINGS: array[0..5] of string = ('string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string');
  { what fits a string, and each other, on the way into a string }
  TEXTS: array[0..9] of string = (OF_TEXT, 'char', 'widechar', 'ansichar', 'string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string');
  WIDE_CHARS: array[0..1] of string = ('char', 'widechar');
  CHAR_PARTS: array[0..2] of string = (OF_TEXT, 'char', 'widechar');
  BOOLEANS: array[0..3] of string = (OF_BOOLEAN, 'bytebool', 'wordbool', 'longbool');
  { the types that take nil }
  NIL_BASES: array[0..10] of string = (BASE_CLASS, 'tobject', 'interface', BASE_POINTER, 'array', 'classref', 'tclass', 'pchar', 'pwidechar', 'pansichar', 'routine');
  ARITHMETIC: array[0..9] of string = ('kAdd', 'kSub', 'kMul', 'kFdiv', 'kDiv', 'kMod', 'kShl', 'kShr', 'kAnd', 'kOr');
  COMPARISONS: array[0..8] of string = ('kEq', 'kNeq', 'kLt', 'kGt', 'kLte', 'kGte', 'kIn', 'kIs', 'kIsNot');
  CLASS_KINDS  = [skClass, skForm];

{ Does the file itself declare a class AName, at or below ANode? }
function DeclaresClass(const AProof: TProof; const ANode: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  if ANode.NodeType = 'defProc' then Exit;
  if (ANode.NodeType = 'declType') and SameText(AProof.Txt(ANode.ChildByField('name')), AName) then
    Exit((ANode.ChildByField('type').NamedChildCount > 0) and (ANode.ChildByField('type').NamedChild(0).NodeType = 'declClass'));
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if DeclaresClass(AProof, ANode.NamedChild(I), AName) then Exit(True);
end;

{ Is the right side of an `is` the name of a class? }
function NamesAClass(var AProof: TProof; const AName: TTSNode): Boolean;
var
  S   : TSymbol    ;
  Kind: TSymbolKind;
  Ty  : string     ;
begin
  var Text: string:= AProof.Txt(AName);
  if not MatchStr(AName.NodeType, ['identifier', 'typerefDot', 'typerefTpl']) then Exit(AProof.Fail(Text + ' is not the name of a class'));
  var Leaf: TTSNode:= if AName.NodeType = 'typerefDot' then AName.ChildByField('rhs') else AName;
  if AProof.Symbol(Leaf, S) then
  begin
    if S.Kind in CLASS_KINDS then Exit(True);
    if S.Kind <> skTypeAlias then Exit(AProof.Fail(Text + ' is not the name of a class'));
  end
  else if Declared(AProof, AName, Ty, Kind) then Exit(AProof.Fail(Text + ' is not the name of a class'));
  Result:= not InWithBody(AName) and (MatchStr(BaseOf(AProof, NormType(Text)), [BASE_CLASS, 'tobject']) or DeclaresClass(AProof, AProof.Root, Text));
  if not Result then AProof.Fail(Text + ' is not known to be a class');
end;

function IsNotCompiles(const AFinding: TLintFinding; out AReason: string): Boolean;
var
  P: TProof;
begin
  AReason:= 'the unit cannot be read';
  if not P.Open(AFinding.FilePath) then Exit(False);
  var Test: TTSNode:= NodeOfFinding(P, AFinding, 'exprUnary');
  if not Test.IsNull then Test:= Inner(Test.ChildByField('operand')).ChildByField('rhs');
  Result:= not Test.IsNull and NamesAClass(P, Test);
  AReason:= P.Why;
end;

{ The type of one branch, normalised, or one of the OF_ words; '' when it is not known. }
function TypeOfBranch(var AProof: TProof; const AExpr: TTSNode): string; forward;

{ BaseOf, which does not know the OF_ words }
function BaseOfBranch(const AProof: TProof; const AType: string): string;
begin
  Result:= if MatchStr(AType, [OF_NUMBER, OF_TEXT, OF_NIL]) then AType else BaseOf(AProof, AType);
end;

{ the word for the family of AType, or AType }
function Widened(const AType: string): string;
begin
  Result:= AType;
  if MatchStr(AType, NUMBERS) then Result:= OF_NUMBER
  else if MatchStr(AType, TEXTS) then Result:= OF_TEXT
  else if MatchStr(AType, BOOLEANS) then Result:= OF_BOOLEAN;
end;

{ the family of one operand }
function FamilyOf(var AProof: TProof; const AExpr: TTSNode): string;
begin
  var Ty: string:= TypeOfBranch(AProof, AExpr);
  Result:= Widened(BaseOfBranch(AProof, Ty));
end;

function TypeOfOperation(var AProof: TProof; const N: TTSNode): string;
begin
  Result:= '';
  var Op: string:= N.ChildByField('operator').NodeType;
  if MatchStr(Op, COMPARISONS) then Exit(OF_BOOLEAN);
  if Op = 'kAs' then Exit(NormType(AProof.Txt(N.ChildByField('rhs'))));
  if not MatchStr(Op, ARITHMETIC) then Exit;
  var Left: string:= FamilyOf(AProof, N.ChildByField('lhs'));
  if Left <> FamilyOf(AProof, N.ChildByField('rhs')) then Exit;
  if (Left = OF_NUMBER) or ((Left = OF_TEXT) and (Op = 'kAdd')) or ((Left = OF_BOOLEAN) and MatchStr(Op, ['kAnd', 'kOr'])) then Result:= Left;
end;

function TypeOfBranch(var AProof: TProof; const AExpr: TTSNode): string;  // dl:ok too-many-exit-points@d0d1 -- REVIEWED 2026-12-29 EMPTYARGS312: one guard clause per node kind
begin
  var N: TTSNode:= Inner(AExpr);
  if N.IsNull then Exit('');
  if N.NodeType = 'literalNumber' then Exit(OF_NUMBER);
  if N.NodeType = 'literalString' then Exit(OF_TEXT);
  if N.NodeType = 'kNil' then Exit(OF_NIL);
  if MatchStr(N.NodeType, ['kTrue', 'kFalse']) then Exit(OF_BOOLEAN);
  if N.NodeType = 'exprBinary' then Exit(TypeOfOperation(AProof, N));
  if N.NodeType = 'exprUnary' then
  begin
    var Op: string:= N.ChildByField('operator').NodeType;
    if Op = 'kAt' then Exit(BASE_POINTER);
    if MatchStr(Op, ['kNot', 'kSub', 'kAdd']) then
    begin
      Result:= FamilyOf(AProof, N.ChildByField('operand'));
      Exit(if MatchStr(Result, [OF_NUMBER, OF_BOOLEAN]) then Result else '');
    end;
  end;
  { the signature of a constant holds its value: `Integer = 5`, or only the value }
  if TypeOfValue(AProof, N, Result) then
    Exit(if CharInSet(Result[1], ['0'..'9', '$', '-']) then OF_NUMBER else Result.Split(['='])[0]);
  Result:= '';
  var Called: TTSNode:= if N.NodeType = 'exprCall' then N.ChildByField('entity') else N;
  if Called.IsNull then Exit;
  { TCat.Create is a TCat; TCat(P) too }
  if (Called.NodeType = 'exprDot') and SameText(AProof.Txt(Called.ChildByField('rhs')), 'Create') then Called:= Called.ChildByField('lhs')
  else if N.NodeType <> 'exprCall' then Exit;
  if (Called.NodeType = 'identifier') and (BaseOf(AProof, NormType(AProof.Txt(Called))) <> '') then Result:= NormType(AProof.Txt(Called));
end;

{ Do the types of two branches fit, neither of them nil? }
function TypesFit(const AProof: TProof; const ATarget, ALeft, ARight: string): Boolean;  // dl:ok too-many-exit-points@78c2 -- REVIEWED 2026-12-29 EMPTYARGS312: one guard clause per family of types
begin
  var Goal: string:= BaseOfBranch(AProof, ATarget);
  var A: string:= BaseOfBranch(AProof, ALeft);
  var B: string:= BaseOfBranch(AProof, ARight);
  { two literals or constants are strings, which no PChar takes }
  if MatchStr(A, TEXTS) and MatchStr(B, TEXTS) then
  begin
    if MatchStr(Goal, STRINGS) or ((A = Goal) and (B = Goal)) then Exit(True);
    Exit(MatchStr(Goal, WIDE_CHARS) and MatchStr(A, CHAR_PARTS) and MatchStr(B, CHAR_PARTS));
  end;
  if SameText(ALeft, ARight) then Exit(True);
  if (A = '') or (B = '') then Exit(False);
  if MatchStr(A, NUMBERS) then Exit(MatchStr(B, NUMBERS));
  if MatchStr(A, BOOLEANS) then Exit(MatchStr(B, BOOLEANS));
  if MatchStr(A, [BASE_CLASS, 'tobject']) then Exit(MatchStr(B, [BASE_CLASS, 'tobject']));
  { an untyped pointer beside a typed one }
  Result:= (A = BASE_POINTER) and (B = BASE_POINTER) and MatchStr(BASE_POINTER, [ALeft, ARight]);
end;

{ Is the branch a cast that can stop dcc32 37.0 with an internal error (F2084, optimisation on)? `TObject(I)` of an Int64 does in every
  if expression, `PAnsiChar(S)` beside nil; dcc64 and a cast deeper in the expression do not. }
function IsRiskyCast(var AProof: TProof; const AExpr: TTSNode): Boolean;
var
  Ty  : string     ;
  Kind: TSymbolKind;
begin
  Result:= False;
  var N: TTSNode:= Inner(AExpr);
  if N.NodeType <> 'exprCall' then Exit;
  var Named: TTSNode:= N.ChildByField('entity');
  var Args: TTSNode:= N.ChildByField('args');
  if (Named.NodeType <> 'identifier') or Args.IsNull or (Args.NamedChildCount <> 1) or Declared(AProof, Named, Ty, Kind) then Exit;
  var Target: string:= BaseOf(AProof, NormType(AProof.Txt(Named)));
  if (Target = '') or MatchStr(Target, WIDE_NUMBERS) or (Args.NamedChild(0).NodeType = 'literalNumber') then Exit;
  Ty:= TypeOfBranch(AProof, Args.NamedChild(0));
  Ty:= BaseOfBranch(AProof, Ty);
  Result:= MatchStr(Ty, WIDE_NUMBERS) or MatchStr(Ty, ['', OF_NUMBER]) or (MatchStr(Ty, TEXTS) and MatchStr(Target, ['pchar', 'pwidechar', 'pansichar']));
  if Result then AProof.Fail(Format('dcc32 can stop with an internal error at the cast %s in an if expression', [AProof.Txt(N)]));
end;

function BranchesFit(var AProof: TProof; const ATarget: string; const AThen, AElse: TTSNode): Boolean;
begin
  if IsRiskyCast(AProof, AThen) or IsRiskyCast(AProof, AElse) then Exit(False);
  var Left: string:= TypeOfBranch(AProof, AThen);
  var Right: string:= TypeOfBranch(AProof, AElse);
  if Left = '' then Exit(AProof.Fail(Format('the type of %s is not known', [AProof.Txt(AThen)])));
  if Right = '' then Exit(AProof.Fail(Format('the type of %s is not known', [AProof.Txt(AElse)])));
  if Left = OF_NIL then Result:= (Right = OF_NIL) or MatchStr(BaseOfBranch(AProof, Right), NIL_BASES)
  else if Right = OF_NIL then Result:= MatchStr(BaseOfBranch(AProof, Left), NIL_BASES)
  else Result:= TypesFit(AProof, ATarget, Left, Right);
  if not Result then AProof.Fail(Format('the branches are not known to fit: %s and %s', [Left, Right]));
end;

end.
