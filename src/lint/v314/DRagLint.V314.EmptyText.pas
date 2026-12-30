unit DRagLint.V314.EmptyText;

{ character-of-empty-string: `if S[Length(S)] <> '\' then` without a look at S = ''. An empty string is a nil pointer, so the access is
  an access violation (or a range error where range checks are on). }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Rule id: the first or last character of a text that may be empty.</summary>
  RULE_EMPTY_TEXT = 'character-of-empty-string';

/// <summary>Reports a character S[1] or S[Length(S)] of a local variable or parameter that is compared, assigned or classified when nothing before
/// in the routine looks whether S is empty.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings, one per variable and routine.</param>
/// <remarks>Silent for a parameter when every caller is known and passes a text that is filled or that it tested.
/// Silent for S[1] as the start of a buffer (Move, FillChar, @S[1]) and in anonymous methods. Not path sensitive: any earlier look at the length or the content of S in the routine keeps the rule silent.</remarks>
procedure ScanEmptyText(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx  // TRegEx knows the letters of every alphabet
  , TreeSitter
  , DRagLint.V311.CallFacts
  , DRagLint.V314.Callers
  , DRagLint.V314.GapText
  ;

const
  FIRST = '1';
  { routines that look at one character }
  CHARACTER_CALLS: array[0..9] of string = ('charinset', 'upcase', 'ord', 'isdigit', 'isletter', 'isletterordigit', 'iswhitespace', 'isupper',
    'islower', 'isnumber');
  { what follows or stands before the name when the routine has looked at the text or filled it }
  LOOKS_AFTER = '\s*(?:<>|=|<|>|\bin\b|\.\s*(?:isempty|length|chars|startswith|endswith|contains|trim))';
  LOOKS_BEFORE = '\b(?:length|high|setlength|setstring|pos|ansipos|posex|fileexists|directoryexists|same\w+|compare\w+|match\w+|val|' +
    'trystrto\w+|str|strto\w+|is\w+|starts\w+|ends\w+|contains\w+|insert|uniquestring|include\w+)\s*\([^;]*?';
  TRIMMED = '\btrim\w*\s*\(\s*';
  { a value that is never empty }
  FILLED = '\s*:=\s*(?:''[^'']|[^;]*(?:\+\s*''[^'']|''\s*\+|\bformat\s*\(|\binttostr\b|\bfloattostr\b|\bexename\b|\bgetcurrentdir|' +
    '\bincludetrailing|\bdatetostr|\btimetostr|\bexpandfilename\b|\binttohex\b|\bstringofchar\b))';
  { what a caller must ask: a look that an empty text passes, such as DirectoryExists(Root + S), says nothing about the routine it calls }
  TESTED_AFTER = '\s*\)?\s*(?:(?:<>|=)\s*''''(?!'')|\.\s*isempty\b)';
  TESTED_BEFORE = '\blength\s*\(\s*';
  { stands for the parameter when an argument is read as its value }
  PASSED = 'passed';
  MSG = '%s fails when %s is empty: an empty string has no characters, and nothing before in this routine looks at that. Test %1:s <> '''' first';

{ True when the subscript asks for the first or the last character. }
function IsEdge(const AUnit: TV210Unit; const ANode: TTSNode; const AName: string): Boolean;
begin
  var LArgs: TArray<TTSNode>:= V210Args(ANode);
  if Length(LArgs) <> 1 then Exit(False);
  var LIndex: string:= TRegEx.Replace(AUnit.Low(LArgs[0]), '\s', '');
  Result:= (LIndex = FIRST) or (LIndex = 'length(' + AName + ')');
end;

{ True when the character itself is wanted and not the place in memory. }
function IsValueWanted(const AUnit: TV210Unit; const ANode: TTSNode): Boolean;
begin
  var LUp: TTSNode:= ANode.Parent;
  while (not LUp.IsNull) and MatchStr(LUp.NodeType, ['exprParens', 'exprArgs']) do LUp:= LUp.Parent;
  if LUp.IsNull then Exit(False);
  if LUp.NodeType = V210_CALL then Exit(MatchStr(AUnit.Low(V210Leaf(LUp)), CHARACTER_CALLS));
  if LUp.NodeType = V210_ASSIGN then Exit(ANode.StartByte >= LUp.ChildByField(V210_F_RHS).StartByte);
  Result:= MatchStr(LUp.NodeType, [V210_BINARY, 'case']);
end;

{ True when the source before the access looks at the text, or gives it a value that is not empty. }
function IsKnownFilled(const AText: TGapText; const ANode: TTSNode; const AName: string): Boolean;
begin
  var LBefore: string:= AText.Before(ANode);
  if GapNamed(LBefore, LOOKS_BEFORE, AName, '') or GapNamed(LBefore, '', AName, LOOKS_AFTER) or GapNamed(LBefore, TRIMMED, AName, '') then Exit(True);
  Result:= GapNamed(LBefore, '', AName, FILLED) or GapNamed(LBefore, '', AName, '\s*\[');
end;

{ True when an argument is a text that is never empty, or one the caller has compared with ''. }
function IsFilledArgument(const AText: TGapText; const AArgument: TTSNode): Boolean;
begin
  var LName: string:= AText.Source.Name(AArgument);
  if LName <> '' then
  begin
    var LBefore: string:= AText.Before(AArgument);
    Result:= GapNamed(LBefore, '', LName, TESTED_AFTER) or GapNamed(LBefore, TESTED_BEFORE, LName, '') or GapNamed(LBefore, '', LName, FILLED);
  end
  else
    Result:= GapNamed(PASSED + ':=' + AText.Slice(AArgument.StartByte, AArgument.EndByte), '', PASSED, FILLED);
end;

procedure ScanEmptyText(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LText: TGapText:= TGapText.Create(AUnit);
  try
    for var LNode: TTSNode in NodesOf(AUnit.Root, GAP_SUBSCRIPT) do
    begin
      var LName: string:= AUnit.Name(LNode.ChildByField(V210_F_ENTITY));
      if (LName = '') or not IsEdge(AUnit, LNode, LName) or not GapIsText(DeclaredType(AUnit, LName, LNode)) then Continue;
      if not IsValueWanted(AUnit, LNode) or (V210Routine(LNode).NodeType = V210_LAMBDA) or IsKnownFilled(LText, LNode, LName) then Continue;
      if GapCallersAllPass(AUnit, LNode, LName, IsFilledArgument) then Continue;
      AOut.Add(AUnit.Finding(RULE_EMPTY_TEXT, V210_WARNING, Format(MSG, [AUnit.Text(LNode), AUnit.Text(LNode.ChildByField(V210_F_ENTITY))]), LNode));
    end;
  finally
    LText.Free;
  end;
end;

end.
