unit DRagLint.Fix.V165.RCA;

{ Wave v165 lane RC-A -- the autofix of loop-var-too-narrow (PLAN-RULES-166 RC-A.2).

  Widens the declaration of the for-loop counter to Integer: the type token on its own declaration line inside the
  enclosing routine's var section is replaced (tekReplaceInLine, guarded by the old type text). DECLINED, with no
  edit, when the name shares a declaration (`i, j: Byte`), when the declaration is not found in the routine's own
  var section above the loop, or when the counter is passed as an argument to any routine other than Inc / Dec
  anywhere in the routine (a var / out parameter would change its meaning). Registered RISKY. Two findings on the
  same counter produce ONE edit.

  Self-registering from the initialization section; nothing uses this unit. }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  , System.RegularExpressions, DRagLint.Core.DelphiName
  , System.Math
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  , DRagLint.Lint.Autofix
  ;

const
  RULE_ID = 'loop-var-too-narrow';
  NARROW_TYPES = '(?:System\.)?(?:Byte|ShortInt|SmallInt|Word|UInt8|Int8|Int16|UInt16|AnsiChar)';
  ROUTINE_HEAD = '^\s*(?:class\s+)?(?:procedure|function|constructor|destructor)\b';
  WIDE_TYPE = 'Integer';

{ Last line (1-based) of the routine that starts at AHead: the first later line that is `end;` at the header's
  indentation, else the last line. }
function RoutineEnd(ALines: TStringList; AHead: Integer): Integer;
begin
  var LIndent: Integer:= Length(ALines[AHead - 1]) - Length(TrimLeft(ALines[AHead - 1]));
  Result:= ALines.Count;
  for var I: Integer:= AHead + 1 to ALines.Count do
  begin
    var L: string:= ALines[I - 1];
    if (Length(L) - Length(TrimLeft(L)) = LIndent) and TNameRegEx.IsMatch(L, '^\s*end\s*;', [roIgnoreCase]) then Exit(I);
  end;
end;

{ True when AName is handed to a call other than Inc / Dec in lines AFrom..ATo, as an argument at any nesting depth and on
  any continuation line: the lines are joined, so Foo(Bar(x), i) and a call split over two lines both count (REVFIX-165). }
function PassedAsArgument(ALines: TStringList; const AName: string; AFrom, ATo: Integer): Boolean;
begin
  Result:= False;
  var LText: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= AFrom to ATo do
      LText.Append(ALines[I - 1]).Append(' ');
    for var M: TMatch in TNameRegEx.Matches(LText.ToString, '(?:\b(\w+)\s*\(\s*|,\s*)\b' + TNameRegEx.Escape(AName) + '\b\s*(?=[,)])', [roIgnoreCase]) do
    begin
      { the ", name" form has no call head: its group 1 did not take part and Groups[1] is out of range }
      var LHead: string:= if M.Groups.Count > 1 then M.Groups[1].Value else '';
      if not (SameText(LHead, 'Inc') or SameText(LHead, 'Dec')) then Exit(True);
    end;
  finally
    LText.Free;
  end;
end;

{ The loop header of the finding: counter name and the routine head above it; False when it is not a for line. }
function FindLoop(ALines: TStringList; ALine: Integer; out AName: string; out AHead: Integer): Boolean;
begin
  AName:= '';
  AHead:= ALine;
  Result:= InRange(ALine, 1, ALines.Count);
  if Result then
  begin
    var LFor: TMatch:= TNameRegEx.Match(ALines[ALine - 1], '\bfor\s+([A-Za-z_]\w*)\s*:=', [roIgnoreCase]);
    Result:= LFor.Success;
    if Result then
    begin
      AName:= LFor.Groups[1].Value;
      while (AHead >= 1) and not TNameRegEx.IsMatch(ALines[AHead - 1], ROUTINE_HEAD, [roIgnoreCase]) do Dec(AHead);
      Result:= AHead >= 1;
    end;
  end;
end;

{ The single-name declaration `Name: <narrow type>;` between AHead and ALine; ADeclLine 0 when there is none. }
function FindDecl(ALines: TStringList; const AName: string; AHead, ALine: Integer; out ADeclLine: Integer): TMatch;
begin
  ADeclLine:= 0;
  var LDecl: string:= '^(\s*' + TNameRegEx.Escape(AName) + '\s*:\s*)(' + NARROW_TYPES + ')(\s*;)';
  Result:= TNameRegEx.Match('', LDecl);
  for var I: Integer:= AHead to ALine do
  begin
    var LMatch: TMatch:= TNameRegEx.Match(ALines[I - 1], LDecl, [roIgnoreCase]);
    if LMatch.Success then
    begin
      ADeclLine:= I;
      Exit(LMatch);
    end;
  end;
end;

{ True when an earlier loop of the same counter sits between the declaration and the finding: that loop's finding owns the one
  edit of the declaration. Stateless, so a second --fix pass in the same process (dry run then apply, LSP, MCP) is not suppressed. }
function HasEarlierLoop(ALines: TStringList; const AName: string; ADeclLine, ALine: Integer): Boolean;
begin
  Result:= False;
  var LRx: string:= '\bfor\s+' + TNameRegEx.Escape(AName) + '\s*:=';
  for var I: Integer:= ADeclLine + 1 to ALine - 1 do
    if TNameRegEx.IsMatch(ALines[I - 1], LRx, [roIgnoreCase]) then Exit(True);
end;

function FixLoopVarTooNarrow(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
begin
  Result:= nil;
  var LName: string;
  var LHead, LDeclLine: Integer;
  if not FindLoop(ALines, AFinding.StartLine, LName, LHead) then Exit;
  var LMatch: TMatch:= FindDecl(ALines, LName, LHead, AFinding.StartLine, LDeclLine);
  if (LDeclLine = 0) or PassedAsArgument(ALines, LName, LHead, RoutineEnd(ALines, LHead))
    or HasEarlierLoop(ALines, LName, LDeclLine, AFinding.StartLine) then Exit;
  var E: TTextEdit:= Default(TTextEdit);
  E.FilePath  := AFinding.FilePath;
  E.Kind      := tekReplaceInLine;
  E.Line      := LDeclLine;
  E.Col       := LMatch.Groups[2].Index;
  E.EndCol    := LMatch.Groups[2].Index + LMatch.Groups[2].Length;
  E.ExpectText:= LMatch.Groups[2].Value;
  E.Text      := WIDE_TYPE;
  Result:= [E];
end;

initialization
  RegisterFixer(RULE_ID, FixLoopVarTooNarrow, True);

end.
