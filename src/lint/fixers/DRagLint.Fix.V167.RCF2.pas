unit DRagLint.Fix.V167.RCF2;

{ Wave v167 lane RC-F2 -- the three CODED fixers of PLAN-RULES-167 P1.2 (F2.1, F2.2, F2.3). None is risky: each one
  removes or re-spaces blanks and empty statements, which never changes what the unit does.

  Each fixer returns TEXT EDITS only; ApplyEditsGated (DRagLint.CLI) hands them to the compile gate (ApplyGated,
  GATE-A CONTRACT section 5), so no fixer writes a file the gate did not prove. The refusal cases are decided HERE,
  before the gate, from the lines of the file alone; a declined finding returns no edit. Every fixer declines a line
  that holds a character above #127 (the applier may decode it differently from the ANSI view a fixer is handed).

    superfluous-semicolon  F2.1: removes the ';' at the finding column (ExpectText ';'); a line left blank is deleted
                           instead. Tidy-ups that keep the edit on its own ';': a ';' that ends the line also takes the
                           blanks before and after it; a ';' between blanks (`begin ; X`) also takes the blanks after
                           it. DECLINED: the finding column does not hold ';' (stale).
    tab-character          F2.2: every TAB of the line expanded to spaces up to the next multiple of the tab width
                           named in the finding message (column-preserving), whole line (tekReplaceLines, ExpectText =
                           the old line). DECLINED: a TAB inside a '...' literal (data), or the line opens, closes or
                           sits inside a ''' multi-line string (its blanks are data or set the indentation the
                           compiler strips).
    trailing-whitespace    F2.3: the trailing spaces / TABs of the line removed (tekReplaceLines, ExpectText = the old
                           line). DECLINED: the line is a content line of a ''' multi-line string; the trimmed line
                           would end in an odd run of 3+ quotes (it would turn into a multi-line string opener).
  Idempotent: the fixed text raises no finding of the same rule.

  Self-registering from the initialization section; nothing uses this unit. }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  , System.Math
  , System.RegularExpressions, DRagLint.Core.DelphiName
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  , DRagLint.Lint.Autofix
  , DRagLint.V167.RCF2 // dl:unit DRagLint.V167.RCF2 accepted -- the fixers and the rules travel together: the three rule ids, the tab-width default and the shared ScanLines lexer
  ;

const
  TAB = #9;
  SEMI = ';';
  QUOTE = '''';
  MIN_OPENER_QUOTES = 3;
  LAST_ASCII = $7F;
  RX_TAB_WIDTH = 'tab width (\d+)';

var
  { one-entry cache of TRcf2Checks.ScanLines: the line strings it was computed from (kept referenced, so an equal
    string pointer means the same, unchanged line) and the result. GScanLock guards both (serve / LSP run fixes in one process). }
  GScanKey: TArray<string>;
  GScanInfo: TArray<TRcf2LineInfo>;
  GScanLock: TObject;

function IsBlank(C: Char): Boolean;
begin
  Result:= (C = ' ') or (C = TAB);
end;

function HasHighChar(const S: string): Boolean;
begin
  Result:= False;
  for var C: Char in S do
    if Ord(C) > LAST_ASCII then Exit(True);
end;

function IsBlankText(const S: string): Boolean;
begin
  Result:= True;
  for var C: Char in S do
    if not IsBlank(C) then Exit(False);
end;

function TrimBlanksRight(const S: string): string;
var
  N: Integer;
begin
  N:= Length(S);
  while (N > 0) and IsBlank(S[N]) do Dec(N);
  Result:= Copy(S, 1, N);
end;

function LineInfo(ALines: TStringList; AIndex: Integer): TRcf2LineInfo;
var
  LSame: Boolean;
begin
  TMonitor.Enter(GScanLock);
  try
    LSame:= Length(GScanKey) = ALines.Count;
    if LSame then
      for var I: Integer:= 0 to High(GScanKey) do
        if Pointer(GScanKey[I]) <> Pointer(ALines[I]) then
        begin
          LSame:= False;
          Break;
        end;
    if not LSame then
    begin
      GScanKey:= ALines.ToStringArray;
      GScanInfo:= TRcf2Checks.ScanLines(GScanKey);
    end;
    Result:= if InRange(AIndex, 0, High(GScanInfo)) then GScanInfo[AIndex] else Default(TRcf2LineInfo);
  finally
    TMonitor.Exit(GScanLock);
  end;
end;

function LineEdit(const AFinding: TLintFinding; const AOld, ANew: string): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= AFinding.FilePath;
  Result.Kind:= tekReplaceLines;
  Result.Line:= AFinding.StartLine;
  Result.EndLine:= AFinding.StartLine;
  Result.Text:= ANew;
  Result.ExpectText:= AOld;
end;

{ ---- F2.1 superfluous-semicolon ---- }

function FixSemicolon(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  S, LRest: string;
  C, LFrom, LUpto: Integer;
  E: TTextEdit;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  S:= ALines[AFinding.StartLine - 1];
  C:= AFinding.StartCol;
  if (not InRange(C, 1, Length(S))) or (S[C] <> SEMI) or HasHighChar(S) then Exit;
  LRest:= Copy(S, C + 1, MaxInt);
  E:= Default(TTextEdit);
  E.FilePath:= AFinding.FilePath;
  E.Line:= AFinding.StartLine;
  if IsBlankText(Copy(S, 1, C - 1) + LRest) then
  begin
    E.Kind:= tekDeleteLines;
    E.EndLine:= AFinding.StartLine;
    Result:= [E];
    Exit;
  end;
  LFrom:= C;
  LUpto:= C + 1;
  if IsBlankText(LRest) then
  begin
    while (LFrom > 1) and IsBlank(S[LFrom - 1]) do Dec(LFrom);
    LUpto:= Length(S) + 1;
  end
  else if ((C = 1) or IsBlank(S[C - 1])) and IsBlank(S[C + 1]) then
    while (LUpto <= Length(S)) and IsBlank(S[LUpto]) do Inc(LUpto);
  E.Kind:= tekReplaceInLine;
  E.Col:= LFrom;
  E.EndCol:= LUpto;
  E.ExpectText:= Copy(S, LFrom, LUpto - LFrom);
  E.Text:= '';
  Result:= [E];
end;

{ ---- F2.2 tab-character ---- }

function ExpandTabs(const S: string; AWidth: Integer): string;
var
  SB: TStringBuilder;
  LCol: Integer;
begin
  SB:= TStringBuilder.Create;
  try
    LCol:= 0;
    for var C: Char in S do
      if C = TAB then
      begin
        var LPad: Integer:= AWidth - (LCol mod AWidth);
        SB.Append(' ', LPad);
        Inc(LCol, LPad);
      end
      else
      begin
        SB.Append(C);
        Inc(LCol);
      end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function FixTabs(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  S: string;
  LInfo: TRcf2LineInfo;
  LWidth: Integer;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  S:= ALines[AFinding.StartLine - 1];
  if (not S.Contains(TAB)) or HasHighChar(S) then Exit;
  LInfo:= LineInfo(ALines, AFinding.StartLine - 1);
  if LInfo.MlContent or LInfo.MlEdge or LInfo.TabInString then Exit;
  var M: TMatch:= TNameRegEx.Match(AFinding.Message, RX_TAB_WIDTH);
  LWidth:= if M.Success then StrToIntDef(M.Groups[1].Value, DEFAULT_TAB_WIDTH) else DEFAULT_TAB_WIDTH;
  if LWidth < 1 then LWidth:= DEFAULT_TAB_WIDTH;
  Result:= [LineEdit(AFinding, S, ExpandTabs(S, LWidth))];
end;

{ ---- F2.3 trailing-whitespace ---- }

function FixTrailing(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
var
  S, T: string;
  Q: Integer;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  S:= ALines[AFinding.StartLine - 1];
  T:= TrimBlanksRight(S);
  if (T = S) or HasHighChar(S) then Exit;
  if LineInfo(ALines, AFinding.StartLine - 1).MlContent then Exit;
  Q:= 0;
  while (Q < Length(T)) and (T[Length(T) - Q] = QUOTE) do Inc(Q);
  if (Q >= MIN_OPENER_QUOTES) and Odd(Q) then Exit;  { `S := '''` + blanks would become a multi-line opener }
  Result:= [LineEdit(AFinding, S, T)];
end;

initialization
  GScanLock:= TObject.Create;
  RegisterFixer(RULE_SUPERFLUOUS_SEMICOLON, FixSemicolon);
  RegisterFixer(RULE_TAB_CHARACTER, FixTabs);
  RegisterFixer(RULE_TRAILING_WHITESPACE, FixTrailing);

finalization
  GScanLock.Free;

end.
