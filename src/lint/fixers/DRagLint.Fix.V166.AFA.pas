unit DRagLint.Fix.V166.AFA;

{ Wave v166 lane AUTOFIX-A -- `lint --fix` for four EXISTING rules (PLAN-RULES-166 section 7, F1/F2/F4/F7; F3 is a "fix" entry
  in rules\pos-arguments-swapped.json, the same section).

  Each fixer returns TEXT EDITS only; ApplyEditsGated (DRagLint.CLI) hands them to the compile gate (ApplyGated, GATE-A
  CONTRACT section 5), so no fixer writes a file the gate did not prove. The refusal cases are decided HERE, before the gate,
  from the lines of the file alone (a fixer cannot see the index); a declined finding returns no edit.

    missing-begin-end      F1: the body sits alone on the line(s) below an if/else/for/while/with head, or is a compound statement on the head line -> `begin` / `end`
                           lines at the head's indent around it. DECLINED: body on the head line, body sharing its last
                           line with an `else` or a comment, a head line that is itself not a plain if/else/for/while/with.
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
  { a plain if / else / else-if / for / while / with head line, nothing after the then / do / else }
  RX_HEAD    = '^\s*(?:(?:end\s+)?else(?:\s+if\b.*\bthen)?|(?:if|for|while|with)\b.*\b(?:then|do))\s*$';
  RX_HEAD_END = '\b(?:then|do|else)\b';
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

{ `if A then while B do ...`: the compound body starts on the line of its head. The head line becomes head, begin and the first line of the
  body; the other lines stay. One `then` / `do` only: an inner body of the same line waits for the next run. }
function SplitHeadLine(const AFinding: TLintFinding; const ALine: string): TArray<TTextEdit>;
const
  BODY_INDENT = 2;
begin
  Result:= nil;
  var Head: string:= Copy(ALine, 1, AFinding.StartCol - 1);
  var Body: string:= Copy(ALine, AFinding.StartCol, MaxInt);
  if HasComment(Head) or not TNameRegEx.IsMatch(Head, RX_HEAD, [roIgnoreCase]) or not TNameRegEx.IsMatch(Body, RX_COMPOUND, [roIgnoreCase]) then Exit;
  if TNameRegEx.Matches(Head, RX_HEAD_END, [roIgnoreCase]).Count <> 1 then Exit;
  var Indent: string:= LeadingBlanks(ALine);
  var Open: TTextEdit:= NewEdit(AFinding, tekReplaceLines, AFinding.StartLine);
  Open.EndLine   := AFinding.StartLine;
  Open.ExpectText:= ALine;
  Open.Text      := TrimRight(Head) + sLineBreak + Indent + 'begin' + sLineBreak + Indent + StringOfChar(' ', BODY_INDENT) + Body;
  Result:= [Open];
end;

function FixMissingBeginEnd(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  LFirst, LLast: Integer;
  LHead, LLastText, LIndent: string;
  LSemi: Boolean;
  LOpen, LClose: TTextEdit;
begin
  Result:= nil;
  LFirst:= AFinding.StartLine;
  LLast := AFinding.EndLine;
  if (LFirst < 2) or (LLast < LFirst) or (LLast > ALines.Count) then Exit;
  LHead:= ALines[LFirst - 2];
  var Split: TArray<TTextEdit>:= nil;
  if Trim(Copy(ALines[LFirst - 1], 1, AFinding.StartCol - 1)) <> '' then  { body shares the head line }
  begin
    LHead:= ALines[LFirst - 1];
    Split:= SplitHeadLine(AFinding, LHead);
    if Split = nil then Exit;
  end
  else if HasComment(LHead) or not TNameRegEx.IsMatch(LHead, RX_HEAD, [roIgnoreCase]) then Exit;
  LLastText:= ALines[LLast - 1];
  if Trim(Copy(LLastText, AFinding.EndCol, MaxInt)) <> '' then Exit;           { an else or a comment follows }
  LSemi  := (AFinding.EndCol >= 2) and (AFinding.EndCol - 1 <= Length(LLastText)) and (LLastText[AFinding.EndCol - 1] = ';');
  LIndent:= LeadingBlanks(LHead);
  if Split <> nil then LOpen:= Split[0]
  else
  begin
    LOpen:= NewEdit(AFinding, tekInsertLines, LFirst - 1);
    LOpen.Text:= LIndent + 'begin';
  end;
  LClose := NewEdit(AFinding, tekInsertLines, LLast);
  { inserts after one line apply larger Col first and land lower: a shallower (outer) closing line must land BELOW a deeper one }
  LClose.Col := CLOSE_ORDER_BASE - Length(LIndent);
  LClose.Text:= LIndent + 'end' + (if LSemi then ';' else '');
  Result:= [LOpen, LClose];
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
