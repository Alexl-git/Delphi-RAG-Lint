unit DRagLint.Query.Halstead;

{ drag-lint 1.63 -- lane Q2RULES2, gap-plan row G-53: Halstead counts and the maintainability index
  of a routine, read from its tree-sitter parse tree (no index fact, no rule; `metrics` prints them).

  What is counted, per routine: every token of the routine BODY (the begin..end block; the header,
  the local declarations and nested routines are not part of it, so a nested routine is never
  counted twice). A token is a leaf of the parse tree; comments and preprocessor nodes are skipped.
    operand   an identifier, a number, a string or character literal, nil, True, False;
              two operands are the same when their text is (identifiers ignore case)
    operator  every other token: keywords (begin, if, then, :=, and, div ...) and punctuation
              (; , . ( ) [ ] ^ @); two operators are the same when their token kind is
  From n1 / n2 (distinct operators / operands) and N1 / N2 (their occurrences):
    volume      V = (N1 + N2) * log2(n1 + n2)           (0 when the vocabulary is below 2)
    difficulty  D = (n1 / 2) * (N2 / n2)                (0 when there is no operand)
    effort      E = D * V
  Maintainability index (the 0..100 form Visual Studio uses):
    MI = max(0, (171 - 5.2 * ln(V) - 0.23 * CC - 16.2 * ln(LOC)) * 100 / 171)
  with CC the routine's cyclomatic complexity and LOC its body_loc; V and LOC below 1 count as 1. }

interface

uses
  System.SysUtils, TreeSitter;

type
  /// <summary>Halstead token counts of one routine body.</summary>
  /// <remarks>A value type; the derived measures are computed on demand.</remarks>
  THalsteadCounts = record
    /// <summary>n1: distinct operators.</summary>
    DistinctOperators: Integer;
    /// <summary>n2: distinct operands.</summary>
    DistinctOperands: Integer;
    /// <summary>N1: operator occurrences.</summary>
    TotalOperators: Integer;
    /// <summary>N2: operand occurrences.</summary>
    TotalOperands: Integer;
    /// <summary>Halstead volume V = N * log2(n).</summary>
    /// <returns>The volume; 0 when the vocabulary n is below 2.</returns>
    function Volume: Double;
    /// <summary>Halstead difficulty D = (n1 / 2) * (N2 / n2).</summary>
    /// <returns>The difficulty; 0 when there is no operand.</returns>
    function Difficulty: Double;
    /// <summary>Halstead effort E = D * V.</summary>
    /// <returns>The effort.</returns>
    function Effort: Double;
  end;

  /// <summary>The Halstead counts of one routine of a parse tree, with the lines its definition spans.</summary>
  THalsteadSpan = record
    /// <summary>1-based first line of the routine definition (its header).</summary>
    FirstLine: Integer;
    /// <summary>1-based last line of the routine definition.</summary>
    LastLine: Integer;
    /// <summary>Counts of the routine body.</summary>
    Counts: THalsteadCounts;
  end;

/// <summary>Counts the Halstead operators and operands of every token under a node.</summary>
/// <param name="pSrc">The bytes the tree was parsed from (UTF-8).</param>
/// <param name="pNode">Usually a routine's body block; a null node gives zero counts.</param>
/// <returns>The counts (see the unit header for what is an operator and an operand).</returns>
function CountHalstead(const pSrc: TBytes; const pNode: TTSNode): THalsteadCounts;

/// <summary>One span per routine definition (defProc) in a parse tree, nested routines included.</summary>
/// <param name="pSrc">The bytes the tree was parsed from (UTF-8).</param>
/// <param name="pRoot">The root node of the unit.</param>
/// <returns>The spans in source order; a routine without a begin..end body (asm) has none.</returns>
function HalsteadOfRoutines(const pSrc: TBytes; const pRoot: TTSNode): TArray<THalsteadSpan>;

/// <summary>Finds the span of the routine whose definition starts on or contains a line.</summary>
/// <param name="pSpans">Result of HalsteadOfRoutines.</param>
/// <param name="pLine">1-based line of the routine's implementation header.</param>
/// <param name="pSpan">Out: the innermost span that contains pLine.</param>
/// <returns>False when no span contains pLine.</returns>
function FindHalsteadSpan(const pSpans: TArray<THalsteadSpan>; pLine: Integer; out pSpan: THalsteadSpan): Boolean;

/// <summary>The maintainability index on the 0..100 scale.</summary>
/// <param name="pVolume">Halstead volume of the routine.</param>
/// <param name="pCyclomatic">Cyclomatic complexity of the routine.</param>
/// <param name="pLoc">Body lines of the routine.</param>
/// <returns>max(0, (171 - 5.2 ln V - 0.23 CC - 16.2 ln LOC) * 100 / 171); V and LOC below 1 count as 1.</returns>
function MaintainabilityIndex(pVolume: Double; pCyclomatic, pLoc: Integer): Double;

implementation

uses
  System.Math, System.Generics.Collections;

const
  NODE_ROUTINE = 'defProc';
  NODE_BLOCK = 'block';
  NODE_COMMENT = 'comment';
  NODE_IDENTIFIER = 'identifier';
  PP_PREFIX = 'pp';
  { The 0..100 maintainability index (Visual Studio form). }
  MI_BASE = 171.0;
  MI_VOLUME = 5.2;
  MI_CYCLOMATIC = 0.23;
  MI_LOC = 16.2;
  MI_SCALE = 100.0;
  HALF = 2.0;

function THalsteadCounts.Volume: Double;
begin
  var LVocabulary: Integer:= DistinctOperators + DistinctOperands;
  Result:= if LVocabulary < 2 then 0.0 else (TotalOperators + TotalOperands) * Log2(LVocabulary);
end;

function THalsteadCounts.Difficulty: Double;
begin
  Result:= if DistinctOperands = 0 then 0.0 else (DistinctOperators / HALF) * (TotalOperands / DistinctOperands);
end;

function THalsteadCounts.Effort: Double;
begin
  Result:= Difficulty * Volume;
end;

function NodeText(const pSrc: TBytes; const pNode: TTSNode): string;
begin
  var LStart: Integer:= Integer(pNode.StartByte);
  var LLen: Integer:= Integer(pNode.EndByte) - LStart;
  if (LLen <= 0) or (LStart < 0) or (LStart + LLen > Length(pSrc)) then Exit('');
  Result:= TEncoding.UTF8.GetString(pSrc, LStart, LLen);
end;

function IsOperandKind(const pKind: string): Boolean;
begin
  Result:= (pKind = NODE_IDENTIFIER) or (pKind = 'literalNumber') or (pKind = 'literalString') or
    (pKind = 'literalChar') or (pKind = 'kNil') or (pKind = 'kTrue') or (pKind = 'kFalse');
end;

procedure Walk(const pSrc: TBytes; const pNode: TTSNode; pOperators, pOperands: TDictionary<string, Integer>;
  var pCounts: THalsteadCounts);
begin
  var LKind: string:= pNode.NodeType;
  if (LKind = NODE_COMMENT) or LKind.StartsWith(PP_PREFIX) then Exit;
  if IsOperandKind(LKind) then
  begin
    var LKey: string:= NodeText(pSrc, pNode);
    if LKind = NODE_IDENTIFIER then LKey:= LowerCase(LKey);
    Inc(pCounts.TotalOperands);
    if not pOperands.ContainsKey(LKey) then pOperands.Add(LKey, 0);
    Exit;
  end;
  if pNode.ChildCount = 0 then
  begin
    if pNode.EndByte <= pNode.StartByte then Exit;  // a MISSING token the parser invented
    Inc(pCounts.TotalOperators);
    if not pOperators.ContainsKey(LKind) then pOperators.Add(LKind, 0);
    Exit;
  end;
  for var I: Integer:= 0 to pNode.ChildCount - 1 do
    Walk(pSrc, pNode.Child(I), pOperators, pOperands, pCounts);
end;

function CountHalstead(const pSrc: TBytes; const pNode: TTSNode): THalsteadCounts;
begin
  Result:= Default(THalsteadCounts);
  if pNode.IsNull then Exit;
  var LOperators: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LOperands: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    Walk(pSrc, pNode, LOperators, LOperands, Result);
    Result.DistinctOperators:= LOperators.Count;
    Result.DistinctOperands:= LOperands.Count;
  finally
    LOperands.Free;
    LOperators.Free;
  end;
end;

procedure CollectRoutines(const pSrc: TBytes; const pNode: TTSNode; pOut: TList<THalsteadSpan>);
begin
  if pNode.NodeType = NODE_ROUTINE then
  begin
    var LBody: TTSNode:= pNode.ChildByField('body');
    if (not LBody.IsNull) and (LBody.NodeType = NODE_BLOCK) then
    begin
      var LSpan: THalsteadSpan;
      LSpan.FirstLine:= Integer(pNode.StartPoint.Row) + 1;
      LSpan.LastLine:= Integer(pNode.EndPoint.Row) + 1;
      LSpan.Counts:= CountHalstead(pSrc, LBody);
      pOut.Add(LSpan);
    end;
  end;
  for var I: Integer:= 0 to pNode.NamedChildCount - 1 do
    CollectRoutines(pSrc, pNode.NamedChild(I), pOut);
end;

function HalsteadOfRoutines(const pSrc: TBytes; const pRoot: TTSNode): TArray<THalsteadSpan>;
begin
  Result:= nil;
  if pRoot.IsNull then Exit;
  var LList: TList<THalsteadSpan>:= TList<THalsteadSpan>.Create;
  try
    CollectRoutines(pSrc, pRoot, LList);
    Result:= LList.ToArray;
  finally
    LList.Free;
  end;
end;

function FindHalsteadSpan(const pSpans: TArray<THalsteadSpan>; pLine: Integer; out pSpan: THalsteadSpan): Boolean;
begin
  Result:= False;
  pSpan:= Default(THalsteadSpan);
  for var LSpan: THalsteadSpan in pSpans do
    if (LSpan.FirstLine <= pLine) and (pLine <= LSpan.LastLine) and
      ((not Result) or (LSpan.LastLine - LSpan.FirstLine < pSpan.LastLine - pSpan.FirstLine)) then
    begin
      pSpan:= LSpan;
      Result:= True;
    end;
end;

function MaintainabilityIndex(pVolume: Double; pCyclomatic, pLoc: Integer): Double;
begin
  var LRaw: Double:= MI_BASE - MI_VOLUME * Ln(Max(pVolume, 1.0)) - MI_CYCLOMATIC * pCyclomatic -
    MI_LOC * Ln(Max(pLoc, 1));
  Result:= Max(0.0, LRaw * MI_SCALE / MI_BASE);
end;

end.
