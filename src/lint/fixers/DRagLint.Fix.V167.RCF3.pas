unit DRagLint.Fix.V167.RCF3;

{ Wave v167 lane RC-F3 -- the four `lint --fix` fixers of PLAN-RULES-167 P1.3 (F3.1-F3.4). The rules are coded in
  DRagLint.V167.RCF3 (consecutive-declaration-section, empty-declaration-section, uses-not-alphabetical) and in
  rules\legacy-initialization-section.scm.

  Each fixer returns TEXT EDITS only; ApplyEditsGated (DRagLint.CLI) hands them to the compile gate (ApplyGated, GATE-A
  CONTRACT section 5), so no fixer writes a file the gate did not prove. The refusal cases are decided HERE, before the
  gate, from the file's lines and its parse tree (re-derived with the rule unit's own helpers); a declined finding returns
  no edit. The tree is parsed from PREPROCESSED text, so every directive test reads the on-disk bytes (RawSrc).

    consecutive-declaration-section  F3.1: the second section's keyword line is deleted (the sections merge). Not risky.
                           DECLINED: the keyword(s) share the line with anything else; a directive inside either section
                           (a dead branch may hold members of another kind); a class section pair where the merge would
                           put a field after a method / property or into a nested type / const / var section of the first
                           (E2169, or a field silently becoming a class var); a type section pair where the first section's
                           text names a type the second declares (`PStamp = ^TDateTime` would rebind to the local type).
    empty-declaration-section        F3.2 (a): the empty visibility keyword line is deleted. Not risky. DECLINED: the
                           keyword(s) share the line or span two lines; the next non-blank line does not open another
                           section or end the class. Parts (b) empty unit and (c) empty var section are report-only.
    legacy-initialization-section    F3.3: `begin` alone on its line -> `initialization` when the block holds anything
                           (statements, comments, directives), the begin line deleted when it holds nothing (`end.` stays
                           valid). Not risky (the two forms are equivalent). DECLINED: begin shares its line; a directive
                           right before begin (a conditional begin).
    uses-not-alphabetical            F3.4: the unit names of the clause are sorted in place (each name moves into the slot
                           of the one it replaces: layout, commas and indentation stay). RISKY and MANUAL-ONLY: the last unit
                           wins a name both declare and the order is the initialization order -- the gate catches a type
                           clash (build 2), never a silent rebinding of a compatible name. DECLINED: a comment or directive
                           anywhere in the clause, an `in` path, a name over two lines, a layout that is neither all on one
                           line nor one unit per line, a non-ASCII line, two equal names.
  Idempotent: the fixed text raises no finding of the same rule.

  Self-registering from the initialization section; nothing uses this unit. }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  , System.Math
  , System.Generics.Collections
  , System.Generics.Defaults
  , System.RegularExpressions, DRagLint.Core.DelphiName
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Refactor.TextEdit
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.Autofix
  , DRagLint.V151.CMP.Support
  , DRagLint.V167.RCF3
  ;

const
  N_SECTION = 'declSection';
  N_TYPES = 'declTypes';
  N_VARS = 'declVars';
  N_CONSTS = 'declConsts';
  N_TYPE_DECL = 'declType';
  N_FIELD = 'declField';
  N_USES = 'declUses';
  N_USES_UNIT = 'declUsesUnit';
  N_MODULE_NAME = 'moduleName';
  N_KW_USES = 'kUses';
  N_KW_BEGIN = 'kBegin';
  N_KW_END = 'kEnd';
  F_NAME = 'name';
  KW_BEGIN = 'begin';
  KW_INITIALIZATION = 'initialization';
  RX_VISIBILITY = '^(strict )?(private|protected|public|published)$';
  RX_NEXT_SECTION = '^(?:strict|private|protected|public|published|end)\b';
  MAX_ASCII = #127;

function NewEdit(const AFinding: TLintFinding; AKind: TTextEditKind; ALine: Integer): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= AFinding.FilePath;
  Result.Kind    := AKind;
  Result.Line    := ALine;
end;

function DeleteLine(const AFinding: TLintFinding; ALine: Integer): TTextEdit;
begin
  Result:= NewEdit(AFinding, tekDeleteLines, ALine);
  Result.EndLine:= ALine;
end;

{ Lower-cased, trimmed, every blank run collapsed to one space. }
function Collapse(const S: string): string;
begin
  Result:= LowerCase(Trim(TNameRegEx.Replace(S, '\s+', ' ')));
end;

function RawOf(const AParsed: TParsedFile): TBytes;
begin
  Result:= if AParsed.RawSrc <> nil then AParsed.RawSrc else AParsed.Src;
end;

{ The on-disk text of [AFrom, ATo). }
function RawText(const ARaw: TBytes; AFrom, ATo: UInt32): string;
begin
  Result:= '';
  if (ATo <= AFrom) or (ATo > UInt32(Length(ARaw))) then Exit;
  Result:= TEncoding.UTF8.GetString(ARaw, AFrom, ATo - AFrom);
end;

function HasDirectiveText(const S: string): Boolean;
begin
  Result:= S.Contains('{$') or S.Contains('(*$');
end;

function HasCommentText(const S: string): Boolean;
begin
  Result:= S.Contains('{') or S.Contains('(*') or S.Contains('//');
end;


{ ---- F3.1 consecutive-declaration-section ---- }

{ Merging two class sections keeps every member where it was and compiles: the first holds fields only, or the second holds
  no field and the first does not end with a nested type / const / var section that would swallow it. }
function ClassMergeSafe(const AFirst, ASecond: TTSNode): Boolean;
begin
  var LFirst: TArray<TTSNode>:= TRcf3Checks.Members(AFirst);
  var LOnlyFields: Boolean:= True;
  for var M: TTSNode in LFirst do
    if M.NodeType <> N_FIELD then LOnlyFields:= False;
  if LOnlyFields then Exit(True);
  for var M: TTSNode in TRcf3Checks.Members(ASecond) do
    if M.NodeType = N_FIELD then Exit(False);
  if Length(LFirst) = 0 then Exit(True);
  var LLast: string:= LFirst[High(LFirst)].NodeType;
  Result:= (LLast <> N_TYPES) and (LLast <> N_CONSTS) and (LLast <> N_VARS);
end;

{ Merging two type sections binds nothing new: no type the second declares is named in the first's on-disk text. }
function TypeMergeSafe(const ASrc, ARaw: TBytes; const AFirst, ASecond: TTSNode): Boolean;
begin
  var LFirstText: string:= RawText(ARaw, AFirst.StartByte, AFirst.EndByte);
  for var M: TTSNode in TRcf3Checks.Members(ASecond) do
  begin
    if M.NodeType <> N_TYPE_DECL then Continue;
    var LName: string:= CmpLeaf(CmpText(ASrc, M.ChildByField(F_NAME)));
    if (LName = '') or TNameRegEx.IsMatch(LFirstText, '\b' + TNameRegEx.Escape(LName) + '\b', [roIgnoreCase]) then Exit(False);
  end;
  Result:= True;
end;

function FixConsecutiveSection(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@270c -- REVIEWED 2026-12-05 v167 RC-F3: every Exit is one named decline of the spec (F3.1); one predicate would hide which case declined
var
  PF: TParsedFile;
  LPair: TRcf3SectionPair;
  LRaw: TBytes;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  PF:= TAstParseCache.Get(AFinding.FilePath);
  if (PF.Tree = nil) or (PF.Src = nil) then Exit;
  LRaw:= RawOf(PF);
  LPair:= Default(TRcf3SectionPair);
  for var P: TRcf3SectionPair in TRcf3Checks.SectionPairs(PF.Src, LRaw, PF.Tree.RootNode) do
    if Integer(P.Second.StartPoint.Row) + 1 = AFinding.StartLine then
    begin
      LPair:= P;
      Break;
    end;
  if LPair.Second.IsNull then Exit;
  if Collapse(ALines[AFinding.StartLine - 1]) <> TRcf3Checks.KeywordText(PF.Src, LPair.Second) then Exit;
  if HasDirectiveText(RawText(LRaw, LPair.First.StartByte, LPair.Second.EndByte)) then Exit;
  var LKind: string:= LPair.Second.NodeType;
  if (LKind = N_SECTION) and not ClassMergeSafe(LPair.First, LPair.Second) then Exit;
  if (LKind = N_TYPES) and not TypeMergeSafe(PF.Src, LRaw, LPair.First, LPair.Second) then Exit;
  Result:= [DeleteLine(AFinding, AFinding.StartLine)];
end;

{ ---- F3.2 empty-declaration-section (part a) ---- }

function FixEmptySection(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;
begin
  Result:= nil;
  if (AFinding.StartLine <> AFinding.EndLine) or not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  if not TNameRegEx.IsMatch(Collapse(ALines[AFinding.StartLine - 1]), RX_VISIBILITY) then Exit;
  var LNext: Integer:= AFinding.StartLine;
  while (LNext < ALines.Count) and (Trim(ALines[LNext]) = '') do Inc(LNext);
  if (LNext >= ALines.Count) or not TNameRegEx.IsMatch(Trim(ALines[LNext]), RX_NEXT_SECTION, [roIgnoreCase]) then Exit;
  Result:= [DeleteLine(AFinding, AFinding.StartLine)];
end;

{ ---- F3.3 legacy-initialization-section ---- }

function FixLegacyInitialization(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@8920 -- REVIEWED 2026-12-05 v167 RC-F3: every Exit is one named decline of the spec (F3.3)
var
  PF: TParsedFile;
  LRaw: TBytes;
  LBegin, LEnd: TTSNode;
begin
  Result:= nil;
  if not InRange(AFinding.StartLine, 1, ALines.Count) then Exit;
  var LLine: string:= ALines[AFinding.StartLine - 1];
  if not SameText(Trim(LLine), KW_BEGIN) then Exit;
  PF:= TAstParseCache.Get(AFinding.FilePath);
  if (PF.Tree = nil) or (PF.Src = nil) then Exit;
  LRaw:= RawOf(PF);
  var LBlock: TTSNode:= TRcf3Checks.LegacyBlock(PF.Tree.RootNode);
  if LBlock.IsNull or (Integer(LBlock.StartPoint.Row) + 1 <> AFinding.StartLine) then Exit;
  var LPrev: TTSNode:= LBlock.PrevNamedSibling;
  if LPrev.IsNull or HasDirectiveText(RawText(LRaw, LPrev.EndByte, LBlock.StartByte)) then Exit;
  LBegin:= Default(TTSNode);
  LEnd:= Default(TTSNode);
  for var I: Integer:= 0 to LBlock.NamedChildCount - 1 do
  begin
    var C: TTSNode:= LBlock.NamedChild(I);
    if (C.NodeType = N_KW_BEGIN) and LBegin.IsNull then LBegin:= C;
    if C.NodeType = N_KW_END then LEnd:= C;
  end;
  if LBegin.IsNull or LEnd.IsNull then Exit;
  if TRcf3Checks.BlankGap(LRaw, LBegin.EndByte, LEnd.StartByte) then
  begin
    Result:= [DeleteLine(AFinding, AFinding.StartLine)];
    Exit;
  end;
  var LCol: Integer:= Pos(KW_BEGIN, LowerCase(LLine));
  var E: TTextEdit:= NewEdit(AFinding, tekReplaceInLine, AFinding.StartLine);
  E.Col       := LCol;
  E.EndCol    := LCol + Length(KW_BEGIN);
  E.Text      := KW_INITIALIZATION;
  E.ExpectText:= KW_BEGIN;
  Result:= [E];
end;

{ ---- F3.4 uses-not-alphabetical ---- }

type
  TUsesSlot = record
    Row, Col, Len: Integer;
    Name: string;
  end;

{ The clause's entries as slots; False when the clause is not a plain list of single-line module names. }
function ReadSlots(const APath: string; const ASrc: TBytes; const AClause: TTSNode; ALines: TStringList; out ASlots: TArray<TUsesSlot>): Boolean;
begin
  ASlots:= nil;
  Result:= False;
  for var I: Integer:= 0 to AClause.NamedChildCount - 1 do
  begin
    var C: TTSNode:= AClause.NamedChild(I);
    if C.NodeType = N_KW_USES then Continue;
    if (C.NodeType <> N_USES_UNIT) or (C.NamedChildCount <> 1) or (C.NamedChild(0).NodeType <> N_MODULE_NAME) then Exit;
    var M: TTSNode:= C.NamedChild(0);
    if M.StartPoint.Row <> M.EndPoint.Row then Exit;
    var S: TUsesSlot;
    S.Row := Integer(M.StartPoint.Row);
    S.Col := TAstParseCache.CharCol(APath, M.StartPoint) - 1;
    S.Name:= CmpText(ASrc, M);
    S.Len := Length(S.Name);
    if (S.Row >= ALines.Count) or (Copy(ALines[S.Row], S.Col + 1, S.Len) <> S.Name) then Exit;
    ASlots:= ASlots + [S];
  end;
  Result:= Length(ASlots) >= 2;
end;

{ All slots on one row, or every slot on a row of its own. }
function LayoutKept(const ASlots: TArray<TUsesSlot>): Boolean;
begin
  var LSame: Boolean:= True;
  var LDistinct: Boolean:= True;
  for var I: Integer:= 1 to High(ASlots) do
  begin
    if ASlots[I].Row <> ASlots[0].Row then LSame:= False;
    if ASlots[I].Row = ASlots[I - 1].Row then LDistinct:= False;
  end;
  Result:= LSame or LDistinct;
end;

function UsesKeyOf(const AName: string): string;
begin
  Result:= TNameRegEx.Replace(AName, '\s+', '');
end;

{ Two adjacent slots of one uses group: no blank line between them and one namespace root (the rule's groups; a comment
  in the clause already declined the fix). }
function SameGroup(const AEarlier, ALater: TUsesSlot): Boolean;
begin
  Result:= (ALater.Row - AEarlier.Row <= 1)
    and (TRcf3Checks.UsesRoot(UsesKeyOf(AEarlier.Name)) = TRcf3Checks.UsesRoot(UsesKeyOf(ALater.Name)));
end;

function FixUsesNotAlphabetical(const AFinding: TLintFinding; ALines: TStringList): TArray<TTextEdit>;  // dl:ok too-many-exit-points@0d8b -- REVIEWED 2026-12-25 v167 RC-F3 + 1.70.1 USESALPHA: every Exit is one named decline of the spec (F3.4), two more for a finding whose group is not found
var
  PF: TParsedFile;
  LSlots: TArray<TUsesSlot>;

  { Notes why the clause stays when AStays is True; the answer is AStays. }
  function Stays(AStays: Boolean; const AWhy: string): Boolean;
  begin
    Result:= AStays;
    if AStays then NoteFixRefused(AFinding, AWhy);
  end;

begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFinding.FilePath);
  if (PF.Tree = nil) or (PF.Src = nil) then Exit;
  var LUnit: TTSNode:= TRcf3Checks.UnitNode(PF.Tree.RootNode);
  if LUnit.IsNull then Exit;
  var LClause: TTSNode:= Default(TTSNode);
  var LClauses: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(LUnit, N_USES, LClauses);
    for var C: TTSNode in LClauses do
      if InRange(AFinding.StartLine - 1, Integer(C.StartPoint.Row), Integer(C.EndPoint.Row)) then LClause:= C;
  finally
    LClauses.Free;
  end;
  if Stays(LClause.IsNull, 'no uses clause was found at that line; reindex the file') then Exit;
  if Stays(HasCommentText(RawText(RawOf(PF), LClause.StartByte, LClause.EndByte)), 'a comment or directive in the uses clause belongs to one of its units') then Exit;
  if Stays(not ReadSlots(AFinding.FilePath, PF.Src, LClause, ALines, LSlots), 'the uses clause is not a plain list of unit names') then Exit;
  if Stays(not LayoutKept(LSlots), 'some lines of the uses clause hold one unit and others several') then Exit;
  { only the finding's GROUP moves (1.70.1 USESALPHA): a blank line or a change of namespace root bounds it, exactly
    as the rule's groups; the rule already declined a group with an order-dependent pair }
  var LHit: Integer:= -1;
  for var I: Integer:= 0 to High(LSlots) do
    if (LSlots[I].Row = AFinding.StartLine - 1) and ((LHit < 0)
      or (Abs(LSlots[I].Col + 1 - AFinding.StartCol) < Abs(LSlots[LHit].Col + 1 - AFinding.StartCol))) then LHit:= I;
  if LHit < 0 then Exit;
  var LLo: Integer:= LHit;
  while (LLo > 0) and SameGroup(LSlots[LLo - 1], LSlots[LLo]) do Dec(LLo);
  var LHi: Integer:= LHit;
  while (LHi < High(LSlots)) and SameGroup(LSlots[LHi], LSlots[LHi + 1]) do Inc(LHi);
  LSlots:= Copy(LSlots, LLo, LHi - LLo + 1);
  if Length(LSlots) < 2 then Exit;
  var LFirstRow: Integer:= LSlots[0].Row;
  var LLastRow: Integer:= LSlots[High(LSlots)].Row;
  for var R: Integer:= LFirstRow to LLastRow do
    for var Ch: Char in ALines[R] do
      if Stays(Ch > MAX_ASCII, 'a non-ASCII character stands in the uses clause') then Exit;
  var LSorted: TArray<string>:= nil;
  for var S: TUsesSlot in LSlots do LSorted:= LSorted + [S.Name];
  TArray.Sort<string>(LSorted, TComparer<string>.Construct(
    function(const L, R: string): Integer
    begin
      Result:= CompareText(UsesKeyOf(L), UsesKeyOf(R));
    end));
  var LChanged: Boolean:= False;
  for var I: Integer:= 0 to Min(High(LSorted), High(LSlots)) do
  begin
    if (I > 0) and (CompareText(UsesKeyOf(LSorted[I]), UsesKeyOf(LSorted[I - 1])) = 0) and Stays(True, 'the clause names a unit twice') then Exit;
    if LSorted[I] <> LSlots[I].Name then LChanged:= True;
  end;
  if not LChanged then Exit;
  { slots of one row are rewritten right to left, so the earlier columns stay valid }
  var LNew: TStringList:= TStringList.Create;
  try
    for var R: Integer:= LFirstRow to LLastRow do
    begin
      var S: string:= ALines[R];
      for var I: Integer:= High(LSlots) downto 0 do
        if LSlots[I].Row = R then
          S:= Copy(S, 1, LSlots[I].Col) + LSorted[Min(I, High(LSorted))] + Copy(S, LSlots[I].Col + LSlots[I].Len + 1, MaxInt);
      LNew.Add(S);
    end;
    var E: TTextEdit:= NewEdit(AFinding, tekReplaceLines, LFirstRow + 1);
    E.EndLine   := LLastRow + 1;
    E.ExpectText:= ALines[LFirstRow];
    E.Text      := string.Join(#13#10, LNew.ToStringArray);
    Result:= [E];
  finally
    LNew.Free;
  end;
end;

initialization
  RegisterFixer(RULE_CONSECUTIVE_SECTION, FixConsecutiveSection);
  RegisterFixer(RULE_EMPTY_SECTION, FixEmptySection);
  RegisterFixer(RULE_LEGACY_INIT, FixLegacyInitialization);
  RegisterFixer(RULE_USES_NOT_ALPHA, FixUsesNotAlphabetical, True);
  MarkFixManualOnly(RULE_USES_NOT_ALPHA);

end.
