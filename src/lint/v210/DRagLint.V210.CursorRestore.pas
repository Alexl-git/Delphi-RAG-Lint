unit DRagLint.V210.CursorRestore;

{ Rule screen-cursor-not-restored. `Screen.Cursor:= crHourGlass` turns the busy cursor on for the whole application.
  When the restore is a plain statement after the work, an exception or an Exit leaves the hourglass on for good. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a busy Screen.Cursor whose restore is not in a finally.</summary>
  RULE_SCREEN_CURSOR_NOT_RESTORED = 'screen-cursor-not-restored';

/// <summary>Finds `Screen.Cursor:= crHourGlass` (also crSQLWait, crAppStart) that no try..finally restores.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per busy assignment. Silent when the assignment is followed, in the same statement list, by a
/// try whose finally assigns Screen.Cursor (and no Exit or raise comes in between), or sits inside a try whose finally
/// does. A cursor guard (an interface that restores on release) assigns nothing and is never reported.</returns>
/// <remarks>The rule is OFF by default. Only the assignment of Screen.Cursor is read: Form.Cursor and a saved-cursor
/// variable assigned in the finally are covered by the same test (any Screen.Cursor assignment in the finally).</remarks>
function CheckCursorRestore(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  N_TRY = 'try';
  N_FINALLY = 'kFinally';
  N_STATEMENTS = 'statements';
  N_BLOCK = 'block';
  EXIT_WORD = 'exit';
  SCREEN_CURSOR = 'screen.cursor';
  BUSY_CURSORS: array[0..2] of string = ('crhourglass', 'crsqlwait', 'crappstart');
  MSG = '%s turns the busy cursor on and no try..finally restores it: an exception or Exit leaves it on. Restore it in a finally';

function IsScreenCursor(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  var LKey: string:= AUnit.Key(ANode);
  Result:= (LKey = SCREEN_CURSOR) or LKey.EndsWith('.' + SCREEN_CURSOR);
end;

function IsBusy(AUnit: TBugShapeUnit; const ARhs: TTSNode): Boolean;
begin
  var LKey: string:= AUnit.Key(ARhs);
  Result:= False;
  for var LName: string in BUSY_CURSORS do Result:= Result or (LKey = LName) or LKey.EndsWith('.' + LName);
end;

{ The finally keyword of a try, or a null node. }
function FinallyOf(const ATry: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  for var I: Integer:= 0 to Integer(ATry.ChildCount) - 1 do
    if ATry.Child(I).NodeType = N_FINALLY then Exit(ATry.Child(I));
end;

{ True when a Screen.Cursor assignment lies inside ATry after its finally keyword. }
function RestoresInFinally(AUnit: TBugShapeUnit; const ATry: TTSNode; const AAssigns: TArray<TTSNode>): Boolean;
begin
  Result:= False;
  var LFinally: TTSNode:= FinallyOf(ATry);
  if LFinally.IsNull then Exit;
  for var LAssign: TTSNode in AAssigns do
    if (LAssign.StartByte > LFinally.StartByte) and (LAssign.EndByte <= ATry.EndByte)
        and IsScreenCursor(AUnit, LAssign.ChildByField('lhs')) and not IsBusy(AUnit, LAssign.ChildByField('rhs')) then
      Exit(True);
end;

{ The ancestor of ANode whose parent is a statement list or a block. }
function ListMember(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.Parent.IsNull) and (Result.Parent.NodeType <> N_STATEMENTS) and (Result.Parent.NodeType <> N_BLOCK) do
    Result:= Result.Parent;
end;

{ True when ANode is a try that holds a restore in its finally. }
function IsRestoringTry(AUnit: TBugShapeUnit; const ANode: TTSNode; const AAssigns: TArray<TTSNode>): Boolean;
begin
  Result:= (ANode.NodeType = N_TRY) and RestoresInFinally(AUnit, ANode, AAssigns);
end;

{ The restoring try that is, or is wrapped in, the list member AMember. }
function TryIn(AUnit: TBugShapeUnit; const AMember: TTSNode; const AAssigns: TArray<TTSNode>): Boolean;
begin
  Result:= IsRestoringTry(AUnit, AMember, AAssigns);
  if (not Result) and (AMember.NodeType <> N_TRY) and (AMember.NamedChildCount = 1) then
    Result:= IsRestoringTry(AUnit, AMember.NamedChild(0), AAssigns);
end;

{ True when the text before an `exit` ends a word or is a keyword: the key has no blanks, `ifbadthenexit;`. }
function WordEnds(const ABefore: string): Boolean;
begin
  Result:= (ABefore = '') or not CharInSet(ABefore[Length(ABefore)], ['a'..'z', '0'..'9', '_']);
  for var LWord: string in ['then', 'else', 'do', 'begin'] do Result:= Result or ABefore.EndsWith(LWord);
end;

{ True when the text leaves the routine: a raise, or Exit not part of a longer name. }
function LeavesRoutine(const AKey: string): Boolean;
begin
  Result:= AKey.Contains('raise');
  var LAt: Integer:= Pos(EXIT_WORD, AKey);
  while (LAt > 0) and not Result do
  begin
    var LEnd: Integer:= LAt + Length(EXIT_WORD);
    Result:= WordEnds(AKey.Substring(0, LAt - 1)) and ((LEnd > Length(AKey)) or not CharInSet(AKey[LEnd], ['a'..'z', '0'..'9', '_']));
    LAt:= PosEx(EXIT_WORD, AKey, LAt + 1);
  end;
end;
{ True when a try..finally with a restore follows AAssign in its statement list with no Exit or raise in between. }
function RestoredAfter(AUnit: TBugShapeUnit; const AAssign: TTSNode; const AAssigns: TArray<TTSNode>): Boolean;
begin
  Result:= False;
  var LMember: TTSNode:= ListMember(AAssign);
  var LList: TTSNode:= LMember.Parent;
  if LList.IsNull then Exit;
  for var I: Integer:= 0 to Integer(LList.NamedChildCount) - 1 do
  begin
    var LNext: TTSNode:= LList.NamedChild(I);
    if LNext.StartByte < LMember.EndByte then Continue;
    if TryIn(AUnit, LNext, AAssigns) then Exit(True);
    if LeavesRoutine(AUnit.Key(LNext)) then Exit;
  end;
end;

{ True when AAssign stands in the body of a try whose finally restores. }
function RestoredAround(AUnit: TBugShapeUnit; const AAssign: TTSNode; const AAssigns: TArray<TTSNode>): Boolean;
begin
  Result:= False;
  var LUp: TTSNode:= AAssign.Parent;
  while (not LUp.IsNull) and (LUp.NodeType <> 'defProc') do
  begin
    if IsRestoringTry(AUnit, LUp, AAssigns) and (AAssign.StartByte < FinallyOf(LUp).StartByte) then Exit(True);
    LUp:= LUp.Parent;
  end;
end;

function CheckCursorRestore(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  var LAssigns: TArray<TTSNode>:= AUnit.Nodes('assignment');
  for var LAssign: TTSNode in LAssigns do
  begin
    var LLhs: TTSNode:= LAssign.ChildByField('lhs');
    var LRhs: TTSNode:= LAssign.ChildByField('rhs');
    if LLhs.IsNull or LRhs.IsNull or not IsScreenCursor(AUnit, LLhs) or not IsBusy(AUnit, LRhs) then Continue;
    if RestoredAround(AUnit, LAssign, LAssigns) or RestoredAfter(AUnit, LAssign, LAssigns) then Continue;
    Result:= Result + [AUnit.Finding(RULE_SCREEN_CURSOR_NOT_RESTORED, LAssign, Format(MSG, [AUnit.Text(LAssign)]))];
  end;
end;

end.
