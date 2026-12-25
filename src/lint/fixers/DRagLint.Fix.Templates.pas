unit DRagLint.Fix.Templates;

{ The GENERIC sidecar fixer (autofix wave A0, 2026-10-27). A .scm rule whose
  rules\<id>.json carries a "fix" key gets its fix with no Pascal at all: the
  loader (TQueryRule.AttachFix) expands the template onto the finding
  (TLintFinding.FixKind / FixText / FixUses) and this unit turns that into
  guarded text edits. Grammar of the key: TSidecarFix in
  DRagLint.Lint.QueryRules (the rules\README.md "Sidecar fixes" section is added at integration). }

interface

uses
  System.Classes
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  ;

/// <summary>The guarded text edits for one finding that carries a sidecar fix
/// (TLintFinding.FixKind / FixText).</summary>
/// <param name="AFinding">The finding; its FixKind / FixText come from the rule's
/// rules\&lt;id&gt;.json "fix" key.</param>
/// <param name="ALines">The finding's file, one string per line; read only.</param>
/// <returns>One edit, or none when the span is not in the file or the fix cannot be
/// placed safely.</returns>
/// <remarks>
/// The generic sidecar fixer, registered from this unit's initialization. A
/// registered per-rule fixer that only VETOES some shapes (nonminimal-bool in
/// DRagLint.Fix.Expr) calls it for the shapes it accepts. When the span already
/// sits in a grouping pair of its own and the replacement is one call, or is
/// itself wrapped in one parenthesis pair, the doubled pair is collapsed
/// (`(not (A = B))` becomes `(A &lt;&gt; B)`, never `((A &lt;&gt; B))`). Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Fix.Expr.FixNonminimalBool (DRagLint.Fix.Expr.pas), DRagLint.Fix.Templates.initialization (DRagLint.Fix.Templates.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.Fix.Templates.IsAtomicCall, DRagLint.Fix.Templates.IsGroupedSpan, DRagLint.Fix.Templates.IsWrappedInParens, DRagLint.Lint.Autofix.DeleteStatement, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.Replace/2</para>
/// <para>Returns: nil; [E]</para>
/// <para>Complexity: 22 (cyclomatic, outer body), 57 lines (full implementation)</para>
/// <seealso cref="DRagLint.Fix.Templates.IsAtomicCall"/>
/// <seealso cref="DRagLint.Fix.Templates.IsGroupedSpan"/>
/// <seealso cref="DRagLint.Fix.Templates.IsWrappedInParens"/>
/// <seealso cref="DRagLint.Lint.Autofix.DeleteStatement"/>
/// <seealso cref="System.Classes.TStrings.Get"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildSidecarFixEdits(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;

implementation

uses
  System.SysUtils
  , System.RegularExpressions
  , DRagLint.Lint.Autofix
  , DRagLint.Lint.FixProof
  ;

{ ---- redundant parentheses around an atomic replacement ---- }

const
  { words after which a '(' opens a grouping, never a call's argument list }
  GROUPING_WORDS = '|if|while|until|not|and|or|xor|then|else|do|of|in|to|downto|case|with|';

{ True when AText is ONE call expression `Name(...)` whose first '(' closes at the very last
  character (so wrapping it in parentheses adds nothing). }
function IsAtomicCall(const AText: string): Boolean;
var
  I    : Integer;
  Depth: Integer;
  Open : Integer;
begin
  Result:= False;
  Open:= Pos('(', AText);
  if (Open < 2) or (AText[Length(AText)] <> ')') then Exit;
  for I:= 1 to Open - 1 do
    if not (CharInSet(AText[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.'])) then Exit;
  Depth:= 0;
  for I:= Open to Length(AText) do
  begin
    if AText[I] = '''' then Exit;   { a string literal: do not guess where its parentheses are }
    if AText[I] = '(' then Inc(Depth)
    else if AText[I] = ')' then
    begin
      Dec(Depth);
      if (Depth = 0) and (I < Length(AText)) then Exit;
    end;
  end;
  Result:= Depth = 0;
end;

{ True when AText is `( ... )` whose first '(' closes at the very last character. }
function IsWrappedInParens(const AText: string): Boolean;
var
  I    : Integer;
  Depth: Integer;
  InStr: Boolean;
begin
  Result:= False;
  if (Length(AText) < 2) or (AText[1] <> '(') or (AText[Length(AText)] <> ')') then Exit;
  Depth:= 0;
  InStr:= False;
  for I:= 1 to Length(AText) do
  begin
    if AText[I] = '''' then InStr:= not InStr;
    if InStr then Continue;
    if AText[I] = '(' then Inc(Depth)
    else if AText[I] = ')' then
    begin
      Dec(Depth);
      if (Depth = 0) and (I < Length(AText)) then Exit;
    end;
  end;
  Result:= (Depth = 0) and not InStr;
end;

{ True when the '(' at ALine[AOpen] groups an expression (so it may go) rather than opening a call's
  argument list, an indexer or a typecast (so it must stay). }
function OpensGrouping(const ALine: string; AOpen: Integer): Boolean;
var
  P, Q: Integer;
begin
  P:= AOpen - 1;
  while (P >= 1) and (ALine[P] = ' ') do Dec(P);
  if P < 1 then Exit(True);
  if CharInSet(ALine[P], [')', ']', '^', '@', '''']) then Exit(False);
  if not CharInSet(ALine[P], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Exit(True);
  Q:= P;
  while (Q > 1) and CharInSet(ALine[Q - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Dec(Q);
  Result:= GROUPING_WORDS.Contains('|' + LowerCase(Copy(ALine, Q, P - Q + 1)) + '|');
end;
{ True when the span [AStart, AEnd) of ALine sits exactly inside a grouping pair of its own. }
function IsGroupedSpan(const ALine: string; AStart, AEnd: Integer): Boolean;
begin
  Result:= (AStart > 1) and (AEnd <= Length(ALine)) and (ALine[AStart - 1] = '(') and (ALine[AEnd] = ')') and
    OpensGrouping(ALine, AStart - 1);
end;

{ The text of the finding's span, lines joined with #10. }
function SpanText(const AFinding: TLintFinding; ALines: TStringList): string;
var
  R: Integer;
begin
  if AFinding.StartLine = AFinding.EndLine then
    Exit(Copy(ALines[AFinding.StartLine - 1], AFinding.StartCol, AFinding.EndCol - AFinding.StartCol));
  Result:= Copy(ALines[AFinding.StartLine - 1], AFinding.StartCol, MaxInt);
  for R:= AFinding.StartLine + 1 to AFinding.EndLine - 1 do Result:= Result + #10 + ALines[R - 1];  // dl:ok concat-in-loop@4143 -- REVIEWED 2026-12-25 CLAIMS27-B: the few lines of one statement
  Result:= Result + #10 + Copy(ALines[AFinding.EndLine - 1], 1, AFinding.EndCol - 1);
end;

{ Is the next code behind the finding's span an `else`? Blanks and comments between them do not count. }
function ElseFollows(const AFinding: TLintFinding; ALines: TStringList): Boolean;
var
  Rest: string ;
  R   : Integer;
begin
  Rest:= Copy(ALines[AFinding.EndLine - 1], AFinding.EndCol, MaxInt);
  R   := AFinding.EndLine;
  repeat
    Rest:= TrimLeft(TRegEx.Replace(Rest, '^\s*(//.*|\{[^}]*\}|\(\*.*?\*\))', ''));  // dl:ok regex-created-in-loop@2eee -- REVIEWED 2026-12-25 CLAIMS27-B: runs per fix, not per line of a project
    if (Rest = '') and (R < ALines.Count) then
    begin
      Rest:= ALines[R];
      Inc(R);
    end
    else if not TRegEx.IsMatch(Rest, '^(//|\{[^}]*\}|\(\*.*?\*\))') then Break;  // dl:ok regex-created-in-loop@8188 -- REVIEWED 2026-12-25 CLAIMS27-B: runs per fix, not per line of a project
  until (Rest = '') and (R >= ALines.Count);
  Result:= TRegEx.IsMatch(Rest, '^else\b', [roIgnoreCase]);
end;
{ The edits for one finding that carries a sidecar fix: one edit, or none when
  the span is not in the file (a stale finding) or the fix cannot be placed
  safely. A single-line span with single-line replacement text becomes a
  tekReplaceInLine guarded by the span's own text; anything that spans lines
  becomes a tekReplaceLines over StartLine..EndLine guarded by the first line.
  lfkDeleteStatement goes through Autofix.DeleteStatement. Pure. Lane A1 adds
  only rules\*.json "fix" keys -- never Pascal here. }
function BuildSidecarFixEdits(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  E      : TTextEdit;
  First  : string   ;
  Last   : string   ;
  NewText: string   ;
begin
  Result:= nil;
  if AFinding.FixKind = lfkNone then Exit;
  if AFinding.FixKind = lfkDeleteStatement then
  begin
    var Why: string;
    if not CallPartsRunNoCode(AFinding, Why) then NoteFixRefused(AFinding, Why)
    else if DeleteStatement(AFinding, ALines, E) then Result:= [E];
    Exit;
  end;
  if (AFinding.StartLine < 1) or (AFinding.EndLine < AFinding.StartLine) or (AFinding.EndLine > ALines.Count) then Exit;
  First:= ALines[AFinding.StartLine - 1];
  Last := ALines[AFinding.EndLine - 1];
  if (AFinding.StartCol < 1) or (AFinding.StartCol > Length(First) + 1) or
     (AFinding.EndCol < 1) or (AFinding.EndCol > Length(Last) + 1) then Exit;
  NewText:= if AFinding.FixKind = lfkReplace then AFinding.FixText else '';
  NewText:= NewText.Replace(#13#10, #10).Replace(#10, sLineBreak);
  // 1.52 INT14: a template that closes its statement with ';' after a capture that
  // already ends in one (collapsible-if over a begin/end body: the block node holds
  // `end;`) expanded to `end;;`. One terminator is meant; keep one.
  if NewText.EndsWith(';;') then SetLength(NewText, Length(NewText) - 1);
  // 2.7 CLAIMS27-B: a terminator before an `else` does not compile (E2153)
  if NewText.EndsWith(';') and ElseFollows(AFinding, ALines) then SetLength(NewText, Length(NewText) - 1);
  E:= Default(TTextEdit);
  E.FilePath:= AFinding.FilePath;
  if (AFinding.StartLine = AFinding.EndLine) and (not NewText.Contains(#10)) then
  begin
    if AFinding.EndCol <= AFinding.StartCol then Exit;   { zero-width span: nothing to guard }
    E.Kind      := tekReplaceInLine;
    E.Line      := AFinding.StartLine;
    E.Col       := AFinding.StartCol;
    E.EndCol    := AFinding.EndCol;
    E.Text      := NewText;
    E.ExpectText:= Copy(First, AFinding.StartCol, AFinding.EndCol - AFinding.StartCol);
    { the replacement is one call and the span sat in a grouping pair of its own: the pair is now redundant }
    if (AFinding.FixKind = lfkReplace) and IsGroupedSpan(First, AFinding.StartCol, AFinding.EndCol) and IsAtomicCall(NewText) then
    begin
      E.Col       := AFinding.StartCol - 1;
      E.EndCol    := AFinding.EndCol + 1;
      E.ExpectText:= Copy(First, E.Col, E.EndCol - E.Col);
    end
    { the template brings its own grouping pair and the span already sat in one: keep one pair }
    else if (AFinding.FixKind = lfkReplace) and IsGroupedSpan(First, AFinding.StartCol, AFinding.EndCol) and
      IsWrappedInParens(NewText) then
      E.Text:= Copy(NewText, 2, Length(NewText) - 2);
  end
  else
  begin
    E.Kind      := tekReplaceLines;
    E.Line      := AFinding.StartLine;
    E.EndLine   := AFinding.EndLine;
    E.Text      := Copy(First, 1, AFinding.StartCol - 1) + NewText + Copy(Last, AFinding.EndCol, MaxInt);
    E.ExpectText:= First;
  end;
  Result:= [E];
end;

{ ---- collapsible-if: carry the comment the template would drop (N31 F8) ---- }

{ collapsible-if: the sidecar template rebuilds `if A then if B then S` as `if (A) and (B) then S;` from
  its captures, so a comment between them -- the outer line's trailing `// dl:ok ...` marker above all --
  was dropped and the reviewed finding came back. One lost comment is carried, byte for byte, to the end
  of the merged statement's first line; with two or more (their order and lines cannot be kept) or a
  first line that already ends in a `//` comment, the merge is not made and the finding stays. }
function FixCollapsibleIf(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  E   : TTextEdit     ;
  Lost: TArray<string>;
  Br  : Integer       ;
begin
  Result:= BuildSidecarFixEdits(AFinding, ALines);
  if Length(Result) <> 1 then Exit;
  E:= Result[0];
  Lost:= LostComments(SpanText(AFinding, ALines), E.Text);
  if Length(Lost) = 0 then Exit;
  Result:= nil;
  if (Length(Lost) > 1) or (E.Kind <> tekReplaceLines) then Exit;
  Br:= Pos(sLineBreak, E.Text);
  if Br = 0 then Br:= Length(E.Text) + 1;
  if Copy(E.Text, 1, Br - 1).Contains('//') then Exit;
  E.Text:= TrimRight(Copy(E.Text, 1, Br - 1)) + ' ' + Lost[0] + Copy(E.Text, Br, MaxInt);
  Result:= [E];
end;

initialization
  RegisterSidecarFixer(BuildSidecarFixEdits);
  RegisterFixer('collapsible-if', FixCollapsibleIf);

end.
