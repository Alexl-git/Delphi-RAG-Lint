unit DRagLint.V210.HidesRtl;

{ Rule hides-rtl-name. A declaration named like a routine, type or constant of the System unit hides it for the rest of its
  scope: the code below compiles against the new meaning, or stops compiling far from the cause. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.RecordFacts
  ;

const
  /// <summary>Rule id: a declaration that hides a name of the System unit.</summary>
  RULE_HIDES_RTL = 'hides-rtl-name';

/// <summary>Finds variables, parameters, constants, types, enum values and plain routines named like a System routine, type
/// or constant.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <param name="ATypes">The type reader; supplies the tree.</param>
/// <returns>One finding per name. Silent for members of classes and records, for parameters of a heading without a body, and
/// for an alias of the same name (`Integer = System.Integer`).</returns>
function CheckHidesRtl(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  { Names the compiler resolves in System without a uses entry. }
  ROUTINES: array[0..44] of string = ('abs', 'assert', 'assigned', 'break', 'chr', 'continue', 'copy', 'dec', 'default',
    'delete', 'dispose', 'exclude', 'exit', 'fillchar', 'finalize', 'freemem', 'getmem', 'halt', 'hi', 'high', 'inc', 'include',
    'initialize', 'insert', 'length', 'lo', 'low', 'move', 'new', 'odd', 'ord', 'pi', 'pos', 'pred', 'ptr', 'round', 'setlength',
    'sizeof', 'sqr', 'str', 'succ', 'trunc', 'typeinfo', 'uniquestring', 'val');
  TYPES: array[0..24] of string = ('boolean', 'byte', 'cardinal', 'char', 'ansichar', 'widechar', 'currency', 'double', 'extended',
    'int64', 'integer', 'longint', 'longword', 'nativeint', 'nativeuint', 'pointer', 'shortint', 'single', 'smallint', 'uint64',
    'variant', 'word', 'tobject', 'tdatetime', 'ansistring');
  CONSTANTS: array[0..1] of string = ('maxint', 'maxlongint');
  MSG = '%s hides the System name of the same spelling from here to the end of its scope. Choose another name';
  N_PROC = 'declProc';

{ Reports the plain identifiers directly below a declaration node. }
procedure AddNames(AUnit: TBugShapeUnit; const ADecl: TTSNode; AFirstOnly: Boolean; var AFindings: TArray<TLintFinding>);
begin
  for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
  begin
    var LName: TTSNode:= ADecl.NamedChild(I);
    if LName.NodeType <> 'identifier' then Continue;
    var LKey: string:= AUnit.Key(LName);
    if MatchStr(LKey, ROUTINES) or MatchStr(LKey, TYPES) or MatchStr(LKey, CONSTANTS) then
      AFindings:= AFindings + [AUnit.Finding(RULE_HIDES_RTL, LName, Format(MSG, [AUnit.Text(LName)]))];
    if AFirstOnly then Exit;
  end;
end;

procedure Walk(AUnit: TBugShapeUnit; const ANode: TTSNode; var AFindings: TArray<TLintFinding>);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    var LKind: string:= LChild.NodeType;
    if MatchStr(LKind, ['declClass', 'declIntf', 'declProcRef']) then Continue;
    if MatchStr(LKind, ['declVar', 'varDef', 'varAssignDef', 'declArg']) then AddNames(AUnit, LChild, False, AFindings)
    else if MatchStr(LKind, ['declConst', 'declEnumValue', N_PROC]) then AddNames(AUnit, LChild, True, AFindings)
    else if (LKind = 'declType') and not AUnit.Key(LChild).TrimRight([';']).EndsWith('.' + AUnit.Key(LChild.NamedChild(0))) then
      AddNames(AUnit, LChild, True, AFindings);
    if (LKind <> N_PROC) or (ANode.NodeType = 'defProc') then Walk(AUnit, LChild, AFindings);
  end;
end;

function CheckHidesRtl(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;
begin
  Result:= nil;
  Walk(AUnit, ATypes.Root, Result);
end;

end.
