unit DRagLint.V210.ComString;

{ Rule com-string-ownership. Delphi owns the buffer of a string variable; SysAllocString and SysFreeString hand a buffer
  over by hand. Mixing the two frees a buffer twice or never. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: a COM string allocated or freed against the owner of its buffer.</summary>
  RULE_COM_STRING_OWNERSHIP = 'com-string-ownership';

/// <summary>Finds SysFreeString / CoTaskMemFree on the buffer of a Delphi string, and SysAllocString whose result is copied
/// into a Delphi string.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per call. Silent for PWideChar and TBStr variables, and for an operand of unknown type.</returns>
function CheckComString(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  N_CALL = 'exprCall';
  F_ENTITY = 'entity';
  POINTER_CASTS: array[0..6] of string = ('pwidechar', 'pchar', 'pwchar', 'pointer', 'tbstr', 'polestr', 'lpwstr');
  MSG_FREE = '%s frees the buffer of the string %s, which the compiler frees as well: the heap is corrupted. Leave the string alone';
  MSG_LEAK = '%s:= %s copies the new string and loses the original: nothing can free it. Assign the Delphi string directly, or ' +
    'keep the result in a PWideChar and free that';

{ The Delphi string behind a pointer cast, or the string itself; a null node when the operand is neither. }
function StringBehind(AUnit: TBugShapeUnit; const ANode: TTSNode): TTSNode;
begin
  Result:= TBugShapeUnit.Strip(ANode);
  if Result.IsNull then Exit;
  if (Result.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(Result) = 1)
      and MatchStr(AUnit.Key(Result.ChildByField(F_ENTITY)), POINTER_CASTS) then Result:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(Result, 0));
  if not AUnit.IsString(Result) then Result:= Default(TTSNode);
end;

function CheckComString(AUnit: TBugShapeUnit): TArray<TModernHit>;
begin
  Result:= nil;
  for var LCall: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    if not MatchStr(TModern.CalledName(AUnit, LCall), ['sysfreestring', 'cotaskmemfree']) then Continue;
    var LText: TTSNode:= StringBehind(AUnit, TBugShapeUnit.Arg(LCall, 0));
    if not LText.IsNull then
      Result:= Result + [TModern.Hit(AUnit, RULE_COM_STRING_OWNERSHIP, PLATFORM_SEVERITY, LCall,
        Format(MSG_FREE, [AUnit.Text(LCall.ChildByField(F_ENTITY)), AUnit.Text(LText)]))];
  end;
  for var LAssign: TTSNode in AUnit.Nodes('assignment') do
  begin
    var LValue: TTSNode:= TBugShapeUnit.Strip(LAssign.ChildByField('rhs'));
    if LValue.IsNull or (LValue.NodeType <> N_CALL)
        or not MatchStr(TModern.CalledName(AUnit, LValue), ['sysallocstring', 'sysallocstringlen', 'sysallocstringbytelen']) then Continue;
    var LTarget: TTSNode:= TModern.Assigned(LAssign);
    if AUnit.IsString(LTarget) then
      Result:= Result + [TModern.Hit(AUnit, RULE_COM_STRING_OWNERSHIP, PLATFORM_SEVERITY, LAssign,
        Format(MSG_LEAK, [AUnit.Text(LTarget), AUnit.Text(LValue)]))];
  end;
end;

end.
