unit DRagLint.Fix.V166.AFA;

{ Wave v166 lane AUTOFIX-A -- `lint --fix` for four EXISTING rules (PLAN-RULES-166 section 7, F1/F2/F4/F7; F3 is a "fix" entry
  in rules\pos-arguments-swapped.json, the same section).

  Each fixer returns TEXT EDITS only; ApplyEditsGated (DRagLint.CLI) hands them to the compile gate (ApplyGated, GATE-A
  CONTRACT section 5), so no fixer writes a file the gate did not prove. The refusal cases are decided HERE, before the gate,
  from the lines of the file alone (a fixer cannot see the index); a declined finding returns no edit.

    missing-begin-end      F1: `begin` / `end` lines at the head's indent around the body. Comments stay where they are; an `else` behind the
                           body goes to the line of the `end`. DECLINED: a simple body of one line on the head line, a conditional
                           directive that starts inside the body and ends outside (2.20: on one line too), a comment that goes on below the head or the body.
    redundant-begin-end    F2: `begin` and `end`/`end;` each alone on a line round exactly ONE statement line -> both lines
                           go, the statement's `;` is fixed up to the terminator the removed `end` had. DECLINED: comments
                           on the lines, a statement of more than one line, a lone `if` before an `else` (dangling else).
    inherited-without-ancestor
                           F4: the finding line is exactly `inherited;` -> deleted (a bare inherited with no ancestor
                           method is a no-op). DECLINED: any other text on the line.
    redundant-field-init   F7: `F := <default>;` alone on its line, in the constructor's top-level statement list, F declared
                           in the SAME class declaration of this file -> the line is deleted. DECLINED otherwise.
  None is registered risky: every edit is behaviour-neutral. Idempotent: the fixed text raises no finding.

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
  , DRagLint.Lint.FixProof
  ;

const
  RULE_MISSING_BEGIN_END   = 'missing-begin-end';
  RULE_REDUNDANT_BEGIN_END = 'redundant-begin-end';
  RULE_INHERITED_NO_ANC    = 'inherited-without-ancestor';
  RULE_FIELD_INIT          = 'redundant-field-init';
  { the code before a body ends with one of these words }
  RX_HEAD_LAST = '\b(?:then|do|else)\s*$';
  { the line starts the statement of the head, so its indent is that of begin and end }
  RX_HEAD_FIRST = '^\s*(?:end\s+)?(?:else|if|for|while|with)\b';
  RX_DIRECTIVE = '(?:\{|\(\*)\$(ifdef|ifndef|ifopt|ifend|if|elseif|else|endif)\b';
  BODY_INDENT = 2; { of a body whose line is made here }
  RX_COMPOUND = '^(?:if|for|while|repeat|with|try|case)\b';
  RX_IF      = '\bif\b';
  RX_INLINE_DECL = '^\s*(?:var|const)\b';
  RX_ASSIGN  = '^\s*(?:Self\.)?(\w+)\s*:=\s*(?:0|0\.0|\$0{1,2}|nil|False|'''')\s*;\s*$';
  RX_CTOR    = '^\s*constructor\s+([\w.<>,]+)\.\w+';
  RX_OTHER_ROUTINE = '^\s*(?:procedure|function|destructor|class\s+(?:procedure|function))\s';
  RX_OPENER  = '\b(?:begin|try|case|asm)\b';
  RX_CLOSER  = '\bend\b';
  CLOSE_ORDER_BASE = 1000; { > any indent: Col of an F1 closing insert is CLOSE_ORDER_BASE - indent }
  CLASS_SCAN_LIMIT = 400;  { lines scanned inside one class declaration }

function HasComment(const S: string): Boolean;
begin
  Result:= S.Contains('//') or S.Contains('{') or S.Contains('(*');
end;

function LeadingBlanks(const S: string): string;
var
  N: Integer;
begin
  N:= 0;
  while (N < Length(S)) and CharInSet(S[N + 1], [' ', #9]) do Inc(N);
  Result:= Copy(S, 1, N);
end;

function NewEdit(const AFinding: TLintFinding; AKind: TTextEditKind; ALine: Integer): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= AFinding.FilePath;
  Result.Kind    := AKind;
  Result.Line    := ALine;
end;

{ ---- F1 missing-begin-end ---- }

{ The lines up to pLast without comments and directives, each character left out replaced by a blank, so that columns stay. Text in quotes stays.
  pInComment: for each line, whether a comment goes on below it. }
function CodeLines(const pLines: TStrings; pLast: Integer; out pInComment: TArray<Boolean>): TArray<string>;
begin
  SetLength(Result, pLast);
  SetLength(pInComment, pLast);
  var Closer: string:= ''; { '' outside of a comment }
  for var I: Integer:= 0 to pLast - 1 do
  begin
    var Line: string:= pLines[I];
    var InText: Boolean:= False;
    var At: Integer:= 1;
    while At <= Length(Line) do
    begin
      if Closer <> '' then
      begin
        var Stop: Boolean:= Copy(Line, At, Length(Closer)) = Closer;
        for var K: Integer:= At to At + (if Stop then Length(Closer) else 1) - 1 do Line[K]:= ' ';
        if Stop then
        begin
          Inc(At, Length(Closer) - 1);
          Closer:= '';
        end;
      end
      else if Line[At] = '''' then InText:= not InText
      else if not InText then
      begin
        if Copy(Line, At, 2) = '//' then
        begin
          Line:= Copy(Line, 1, At - 1);
          Break;
        end;
        Closer:= if Line[At] = '{' then '}' else if Copy(Line, At, 2) = '(*' then '*)' else '';
        if Closer <> '' then
        begin
          Line[At]:= ' ';
          if Closer = '*)' then
          begin
            Inc(At); { the star of the opener does not close }
            Line[At]:= ' ';
          end;
        end;
      end;
      Inc(At);
    end;
    Result[I]:= Line;
    pInComment[I]:= Closer <> '';
  end;
end;

{ begin and end may stand round the text from column pFirstCol of line pFirst up to column pLastCol of line pLast: no part of a conditional block starts inside and
  ends outside, or the other way round. }
function DirectivesStayWhole(const pLines: TStrings; pFirst, pFirstCol, pLast, pLastCol: Integer): Boolean;
begin
  var Directive: TNameRegEx:= TNameRegEx.Create(RX_DIRECTIVE, [roIgnoreCase]);
  var Depth: Integer:= 0;
  for var I: Integer:= pFirst - 1 to pLast - 1 do
    for var Hit: TMatch in Directive.Matches(pLines[I]) do
    begin
      if ((I = pFirst - 1) and (Hit.Index < pFirstCol)) or ((I = pLast - 1) and (Hit.Index > pLastCol)) then Continue;
      var Word: string:= LowerCase(Hit.Groups[1].Value);
      if Word.StartsWith('if') then Inc(Depth)
      else if Depth = 0 then Exit(False)
      else if Word.StartsWith('end') or (Word = 'ifend') then Dec(Depth);
    end;
  Result:= Depth = 0;
end;

{ The first column behind a body pFinding and its `;`. }
function BodyStop(const pFinding: TLintFinding; const pCode: TArray<string>): Integer;
begin
  Result:= pFinding.EndCol;
  var Line: string:= pCode[pFinding.EndLine - 1];
  if ((Result < 2) or (Copy(Line, Result - 1, 1) <> ';')) and Copy(Line, Result, MaxInt).TrimLeft.StartsWith(';') then Result:= Pos(';', Line, Result) + 1;
end;

{ Whether there is code behind a body on its last line; then the end stands in front of that code, else on a line of its own. }
function CodeBehind(const pFinding: TLintFinding; const pCode: TArray<string>): Boolean;
begin
  Result:= Trim(Copy(pCode[pFinding.EndLine - 1], BodyStop(pFinding, pCode), MaxInt)) <> '';
end;

{ The begin of a body pFinding on several lines, or of one that is itself a compound statement; False when the head is not understood. }
function OpenBody(const pFinding: TLintFinding; const pLines: TStrings; const pCode: TArray<string>; out pOpen: TTextEdit; out pIndent: string): Boolean;
begin
  var First: Integer:= pFinding.StartLine;
  var Line: string:= pLines[First - 1];
  var Before: string:= Copy(pCode[First - 1], 1, pFinding.StartCol - 1);
  var Shares: Boolean:= Trim(Before) <> ''; { the body starts on the line of its then / else / do }
  if Shares and (First = pFinding.EndLine) and not TNameRegEx.IsMatch(Copy(Line, pFinding.StartCol, MaxInt), RX_COMPOUND, [roIgnoreCase]) then Exit(False);
  var Head: Integer:= First;
  if not Shares then
  begin
    Dec(Head);
    while (Head > 0) and (Trim(pCode[Head - 1]) = '') do Dec(Head);
    if Head = 0 then Exit(False);
    Before:= pCode[Head - 1];
  end;
  if not TNameRegEx.IsMatch(Before, RX_HEAD_LAST, [roIgnoreCase]) then Exit(False);
  if not DirectivesStayWhole(pLines, if Shares then First else Head + 1, if Shares then pFinding.StartCol else 1, pFinding.EndLine,
    if CodeBehind(pFinding, pCode) then BodyStop(pFinding, pCode) - 1 else MaxInt) then Exit(False);
  pIndent:= LeadingBlanks(pLines[Head - 1]);
  { the last line of a condition on several lines is indented further than its if }
  if not Shares and not TNameRegEx.IsMatch(Before, RX_HEAD_FIRST, [roIgnoreCase]) then
    pIndent:= Copy(LeadingBlanks(Line), 1, Max(0, Length(LeadingBlanks(Line)) - BODY_INDENT));
  Result:= True;
  if not Shares then
  begin
    pOpen:= NewEdit(pFinding, tekInsertLines, Head);
    pOpen.Text:= pIndent + 'begin';
    Exit;
  end;
  pOpen:= NewEdit(pFinding, tekReplaceLines, First);
  pOpen.EndLine   := First;
  pOpen.ExpectText:= Line;
  pOpen.Text      := TrimRight(Copy(Line, 1, pFinding.StartCol - 1)) + sLineBreak + pIndent + 'begin' + sLineBreak
    + pIndent + StringOfChar(' ', BODY_INDENT) + Copy(Line, pFinding.StartCol, MaxInt);
end;

{ The end of a body pFinding. Code behind the body on its last line, an else for example, goes to the line of the end; a comment stays. }
function CloseBody(const pFinding: TLintFinding; const pLines: TStrings; const pCode: TArray<string>; const pIndent: string): TTextEdit;
begin
  var Last: Integer:= pFinding.EndLine;
  var Line: string:= pLines[Last - 1];
  var Stop: Integer:= BodyStop(pFinding, pCode);
  var Word: string:= pIndent + 'end' + (if (Stop >= 2) and (Copy(Line, Stop - 1, 1) = ';') then ';' else '');
  if not CodeBehind(pFinding, pCode) then
  begin
    Result:= NewEdit(pFinding, tekInsertLines, Last);
    { inserts after one line apply larger Col first and land lower: a shallower (outer) closing line must land BELOW a deeper one }
    Result.Col := CLOSE_ORDER_BASE - Length(pIndent);
    Result.Text:= Word;
    Exit;
  end;
  Result:= NewEdit(pFinding, tekReplaceLines, Last);
  Result.EndLine   := Last;
  Result.ExpectText:= Line;
  Result.Text      := TrimRight(Copy(Line, 1, Stop - 1)) + sLineBreak + Word + ' ' + TrimLeft(Copy(Line, Stop, MaxInt));
end;

function FixMissingBeginEnd(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
begin
  Result:= nil;
  if (AFinding.StartLine < 1) or (AFinding.EndLine < AFinding.StartLine) or (AFinding.EndLine > ALines.Count) then Exit;
  var InComment: TArray<Boolean>;
  var Code: TArray<string>:= CodeLines(ALines, AFinding.EndLine, InComment);
  if InComment[AFinding.EndLine - 1] then Exit; { the line of the end would be part of the comment }
  var Opening: TTextEdit;
  var Indent: string;
  if not OpenBody(AFinding, ALines, Code, Opening, Indent) then Exit;
  if (Opening.Kind = tekInsertLines) and InComment[Opening.Line - 1] then Exit;
  Result:= [Opening, CloseBody(AFinding, ALines, Code, Indent)];
end;

{ ---- F2 redundant-begin-end ---- }

function FixRedundantBeginEnd(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  LBegin, LEnd: Integer;
  LEndText, LInner: string;
  LElseNext, LInnerSemi: Boolean;
  E: TTextEdit;
begin
  Result:= nil;
  LBegin:= AFinding.StartLine;
  LEnd  := AFinding.EndLine;
  if (LBegin < 1) or (LEnd <> LBegin + 2) or (LEnd > ALines.Count) then Exit;
  LEndText:= Trim(ALines[LEnd - 1]);
  if not SameText(Trim(ALines[LBegin - 1]), 'begin') or (not SameText(LEndText, 'end') and not SameText(LEndText, 'end;')) then Exit;
  LInner:= ALines[LBegin];
  if (Trim(LInner) = '') or HasComment(LInner) then Exit;
  LElseNext:= ElseFollows(ALines, LEnd, Length(ALines[LEnd - 1]) + 1);
  if LElseNext and TNameRegEx.IsMatch(LInner, RX_IF, [roIgnoreCase]) then
  begin
    NoteFixRefused(AFinding, 'the else behind the block would belong to the inner if');
    Exit;
  end;
  if TNameRegEx.IsMatch(LInner, RX_INLINE_DECL, [roIgnoreCase]) then
  begin
    NoteFixRefused(AFinding, 'the block limits the life of a variable declared in it');
    Exit;
  end;
  LInnerSemi:= TrimRight(LInner).EndsWith(';');
  { the removed `end` / `end;` decided the terminator: a statement before an else carries none, otherwise `;` }
  if SameText(LEndText, 'end;') and not LInnerSemi then LInner:= TrimRight(LInner) + ';'
  else if LElseNext and SameText(LEndText, 'end') and LInnerSemi then
  begin
    LInner:= TrimRight(LInner);
    SetLength(LInner, Length(LInner) - 1);
  end;
  E:= NewEdit(AFinding, tekReplaceLines, LBegin);
  E.EndLine   := LEnd;
  E.ExpectText:= ALines[LBegin - 1];
  E.Text      := LInner;
  Result:= [E];
end;

{ ---- F4 inherited-without-ancestor ---- }

function FixInheritedWithoutAncestor(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  E: TTextEdit;
  LWhy: string;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  if not SameText(Trim(ALines[AFinding.StartLine - 1]), 'inherited;') then Exit;
  if not StatementCanGo(ALines, AFinding.StartLine, Length(LeadingBlanks(ALines[AFinding.StartLine - 1])) + 1, LWhy) then
  begin
    NoteFixRefused(AFinding, LWhy);
    Exit;
  end;
  E:= NewEdit(AFinding, tekDeleteLines, AFinding.StartLine);
  E.EndLine:= AFinding.StartLine;
  Result:= [E];
end;

{ ---- F7 redundant-field-init ---- }

{ The class name of the constructor whose header is at ALine (1-based), '' when it is not a plain one. }
function CtorClassName(const ALine: string): string;
var
  M: TMatch;
begin
  Result:= '';
  M:= TNameRegEx.Match(ALine, RX_CTOR, [roIgnoreCase]);
  if not M.Success then Exit;
  Result:= M.Groups[1].Value;
  var P: Integer:= LastDelimiter('.', Result);
  if P > 0 then Result:= Copy(Result, P + 1, MaxInt);
  P:= Pos('<', Result);
  if P > 0 then Result:= Copy(Result, 1, P - 1);
end;

{ True when AField is declared (`F,` or `F:` at a line start) inside the declaration of class AClass in this file. }
function FieldDeclaredInClass(ALines: TStringList; const AClass, AField: string): Boolean;
var
  I, LStop: Integer;
begin
  Result:= False;
  for I:= 0 to ALines.Count - 1 do
    if TNameRegEx.IsMatch(ALines[I], '^\s*' + TNameRegEx.Escape(AClass) + '(?:<[^>]*>)?\s*=\s*class\b', [roIgnoreCase]) then
    begin
      LStop:= Min(ALines.Count - 1, I + CLASS_SCAN_LIMIT);
      for var J: Integer:= I + 1 to LStop do
      begin
        if TNameRegEx.IsMatch(ALines[J], '^\s*end\s*;', [roIgnoreCase]) then Exit;
        if TNameRegEx.IsMatch(ALines[J], '^\s*' + TNameRegEx.Escape(AField) + '\s*(,|:)', [roIgnoreCase]) then Exit(True);
      end;
      Exit;
    end;
end;

function FixRedundantFieldInit(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@9654 -- REVIEWED 2026-12-03 AUTOFIX-A: every Exit is one named decline condition of the spec (F7); merging them into one predicate hides which case declined
var
  LAt, LCtor, I, LDepth: Integer;
  M: TMatch;
  LWhy, LClass: string;
  E: TTextEdit;
begin
  Result:= nil;
  LAt:= AFinding.StartLine;
  if not InRange(LAt, 2, ALines.Count) then Exit;
  M:= TNameRegEx.Match(ALines[LAt - 1], RX_ASSIGN, [roIgnoreCase]);
  if not M.Success then Exit;
  if not StatementCanGo(ALines, LAt, Length(LeadingBlanks(ALines[LAt - 1])) + 1, LWhy) then  { a one-statement branch body }
  begin
    NoteFixRefused(AFinding, LWhy);
    Exit;
  end;
  { walk up to the constructor header; no other routine header may come first }
  LCtor:= 0;
  for I:= LAt - 2 downto 0 do
  begin
    if TNameRegEx.IsMatch(ALines[I], RX_CTOR, [roIgnoreCase]) then
    begin
      LCtor:= I + 1;
      Break;
    end;
    if TNameRegEx.IsMatch(ALines[I], RX_OTHER_ROUTINE, [roIgnoreCase]) then Exit;
  end;
  if LCtor = 0 then Exit;
  { top-level statement list: exactly the constructor's own begin is open }
  LDepth:= 0;
  for I:= LCtor to LAt - 2 do
  begin
    Inc(LDepth, TNameRegEx.Matches(ALines[I], RX_OPENER, [roIgnoreCase]).Count);
    Dec(LDepth, TNameRegEx.Matches(ALines[I], RX_CLOSER, [roIgnoreCase]).Count);
  end;
  if LDepth <> 1 then Exit;
  LClass:= CtorClassName(ALines[LCtor - 1]);
  if (LClass = '') or not FieldDeclaredInClass(ALines, LClass, M.Groups[1].Value) then Exit;
  E:= NewEdit(AFinding, tekDeleteLines, LAt);
  E.EndLine:= LAt;
  Result:= [E];
end;

initialization
  RegisterFixer(RULE_MISSING_BEGIN_END, FixMissingBeginEnd);
  RegisterFixer(RULE_REDUNDANT_BEGIN_END, FixRedundantBeginEnd);
  RegisterFixer(RULE_INHERITED_NO_ANC, FixInheritedWithoutAncestor);
  RegisterFixer(RULE_FIELD_INIT, FixRedundantFieldInit);

end.
