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

implementation

uses
  System.SysUtils
  , System.StrUtils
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

end.
