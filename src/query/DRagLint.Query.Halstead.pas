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
  /// <remarks>
  /// A value type; the derived measures are computed on demand.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Query.Halstead.pas) ?, DRagLint.Query.Halstead.THalsteadWalker.Count (DRagLint.Query.Halstead.pas), DRagLint.Query.Halstead.THalsteadWalker.CountNode (DRagLint.Query.Halstead.pas) ?</para>
  /// <para>Used in units: DRagLint.Query.Halstead</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Query.Halstead.THalsteadCounts.Effort (DRagLint.Query.Halstead.pas), DRagLint.Query.Metrics.TMetricsLoader.LoadHalstead (DRagLint.Query.Metrics.pas)</para>
    /// <para>Calls: System.Math.Log2/1</para>
    /// <para>Returns: if LVocabulary &lt; 2 then 0.0</para>
    /// <para>Reads: DistinctOperators, DistinctOperands, TotalOperators, TotalOperands</para>
    /// <seealso cref="System.Math.Log2"/>
    /// <seealso cref="DRagLint.Query.Halstead.THalsteadCounts.Difficulty"/>
    /// <seealso cref="DRagLint.Query.Halstead.THalsteadCounts.Effort"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Volume: Double;
    /// <summary>Halstead difficulty D = (n1 / 2) * (N2 / n2).</summary>
    /// <returns>The difficulty; 0 when there is no operand.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Query.Halstead.THalsteadCounts.Effort (DRagLint.Query.Halstead.pas), DRagLint.Query.Metrics.TMetricsLoader.LoadHalstead (DRagLint.Query.Metrics.pas)</para>
    /// <para>Returns: if DistinctOperands = 0 then 0.0</para>
    /// <para>Reads: DistinctOperands, DistinctOperators, TotalOperands</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Query.Halstead.THalsteadCounts.Effort"/>
    /// <seealso cref="DRagLint.Query.Halstead.THalsteadCounts.Volume"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Difficulty: Double;
    /// <summary>Halstead effort E = D * V.</summary>
    /// <returns>The effort.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Query.Metrics.TMetricsLoader.LoadHalstead (DRagLint.Query.Metrics.pas)</para>
    /// <para>Calls: DRagLint.Query.Halstead.THalsteadCounts.Difficulty, DRagLint.Query.Halstead.THalsteadCounts.Volume</para>
    /// <para>Returns: Difficulty * Volume</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Query.Halstead.THalsteadCounts.Difficulty"/>
    /// <seealso cref="DRagLint.Query.Halstead.THalsteadCounts.Volume"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Effort: Double;
  end;

  /// <summary>The Halstead counts of one routine of a parse tree, with the lines its definition spans.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Query.Halstead.pas) ?, DRagLint.Query.Halstead.FindHalsteadSpan (DRagLint.Query.Halstead.pas), DRagLint.Query.Halstead.HalsteadOfRoutines (DRagLint.Query.Halstead.pas) ?, DRagLint.Query.Halstead.THalsteadWalker.Collect (DRagLint.Query.Halstead.pas) ?, DRagLint.Query.Metrics.TMetricsLoader.LoadHalstead (DRagLint.Query.Metrics.pas) ?</para>
  /// <para>Used in units: DRagLint.Query.Halstead, DRagLint.Query.Metrics</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THalsteadSpan = record
    /// <summary>1-based first line of the routine definition (its header).</summary>
    FirstLine: Integer;
    /// <summary>1-based last line of the routine definition.</summary>
    LastLine: Integer;
    /// <summary>Counts of the routine body.</summary>
    Counts: THalsteadCounts;
  end;

/// <summary>One span per routine definition (defProc) in a parse tree, nested routines included.</summary>
/// <param name="pSrc">The bytes the tree was parsed from (UTF-8).</param>
/// <param name="pRoot">The root node of the unit.</param>
/// <returns>The spans in source order; a routine without a begin..end body (asm) has none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Query.Metrics.TMetricsLoader.LoadHalstead (DRagLint.Query.Metrics.pas)</para>
/// <para>Calls: DRagLint.Query.Halstead.THalsteadWalker.Collect, DRagLint.Query.Halstead.THalsteadWalker.Create, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSNodeHelper.IsNull</para>
/// <para>Returns: nil; LList.ToArray</para>
/// <seealso cref="DRagLint.Query.Halstead.THalsteadWalker.Collect"/>
/// <seealso cref="DRagLint.Query.Halstead.THalsteadWalker.Create"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HalsteadOfRoutines(const pSrc: TBytes; const pRoot: TTSNode): TArray<THalsteadSpan>;

/// <summary>Finds the span of the routine whose definition starts on or contains a line.</summary>
/// <param name="pSpans">Result of HalsteadOfRoutines.</param>
/// <param name="pLine">1-based line of the routine's implementation header.</param>
/// <param name="pSpan">Out: the innermost span that contains pLine.</param>
/// <returns>False when no span contains pLine.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Query.Metrics.TMetricsLoader.LoadHalstead (DRagLint.Query.Metrics.pas)</para>
/// <para>Calls: Default, System.Math.InRange/3</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: pSpan (out)</para>
/// <seealso cref="System.Math.InRange"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindHalsteadSpan(const pSpans: TArray<THalsteadSpan>; pLine: Integer; out pSpan: THalsteadSpan): Boolean;

/// <summary>The maintainability index on the 0..100 scale.</summary>
/// <param name="pVolume">Halstead volume of the routine.</param>
/// <param name="pCyclomatic">Cyclomatic complexity of the routine.</param>
/// <param name="pLoc">Body lines of the routine.</param>
/// <returns>max(0, (171 - 5.2 ln V - 0.23 CC - 16.2 ln LOC) * 100 / 171); V and LOC below 1 count as 1.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Query.Metrics.TMetricsLoader.LoadHalstead (DRagLint.Query.Metrics.pas)</para>
/// <para>Calls: Ln, System.Math.Max/2</para>
/// <para>Returns: Max(0.0, LRaw * MI_SCALE / MI_BASE)</para>
/// <seealso cref="System.Math.Max"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MaintainabilityIndex(pVolume: Double; pCyclomatic, pLoc: Integer): Double;

implementation

uses
  System.Math, System.StrUtils, System.Generics.Collections;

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
  OPERAND_KINDS: array[0..6] of string = (NODE_IDENTIFIER, 'literalNumber', 'literalString', 'literalChar', 'kNil', 'kTrue', 'kFalse');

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
  Result:= MatchStr(pKind, OPERAND_KINDS);
end;

type
  { What a node kind is to the count. Decided ONCE per grammar symbol from its kind name (the text
    rules of the unit header), so the walk compares a small integer per node instead of building
    and matching a kind string for every node. }
  TKindClass = (kcUnknown, kcSkip, kcIdentifier, kcOperand, kcRoutine, kcOther);

  { Lane METRICS-PERF: one walker per parse tree. Iterates with a tree cursor (ts_node_child(i) is
    linear in i, which made the old child-index walk quadratic in a node's child count), caches the
    kind class and kind name per symbol, and reuses the two distinct-token sets across routines. }
  THalsteadWalker = class
  strict private
    FSrc: TBytes;
    FClass: TArray<TKindClass>;
    FName: TArray<string>;
    FOperators: TDictionary<string, Integer>;
    FOperands: TDictionary<string, Integer>;
    function ClassOf(const pNode: TTSNode): TKindClass;
    function Count(const pBody: TTSNode): THalsteadCounts;
    procedure CountNode(const pCursor: TTSTreeCursor; pClass: TKindClass; var pCounts: THalsteadCounts);
  public
    constructor Create(const pSrc: TBytes);
    destructor Destroy; override;
    procedure Collect(const pRoot: TTSNode; pOut: TList<THalsteadSpan>);
  end;

constructor THalsteadWalker.Create(const pSrc: TBytes);
begin
  inherited Create;
  FSrc:= pSrc;
  FOperators:= TDictionary<string, Integer>.Create;
  FOperands:= TDictionary<string, Integer>.Create;
end;

destructor THalsteadWalker.Destroy;
begin
  FOperands.Free;
  FOperators.Free;
  inherited;
end;

function THalsteadWalker.ClassOf(const pNode: TTSNode): TKindClass;
begin
  var LSymbol: TSSymbol:= pNode.Symbol;  // dl:ok index-possibly-out-of-range@f7de -- REVIEWED 2026-12-01 METRICS-PERF: LSymbol is a TSSymbol (UInt16, never below 0) and the SetLength right below grows FClass / FName to LSymbol + 1 before the access
  if LSymbol >= Length(FClass) then
  begin
    SetLength(FClass, LSymbol + 1);
    SetLength(FName, LSymbol + 1);
  end;
  Result:= FClass[LSymbol];
  if Result <> kcUnknown then Exit;
  var LKind: string:= pNode.NodeType;
  if (LKind = NODE_COMMENT) or LKind.StartsWith(PP_PREFIX) then Result:= kcSkip
  else if LKind = NODE_IDENTIFIER then Result:= kcIdentifier
  else if IsOperandKind(LKind) then Result:= kcOperand
  else if LKind = NODE_ROUTINE then Result:= kcRoutine
  else Result:= kcOther;
  FClass[LSymbol]:= Result;
  FName[LSymbol]:= LKind;
end;

{ One node under the cursor: an operand, a leaf operator, or (kcSkip) nothing. Inner nodes are
  not counted themselves; the caller descends into them. }
procedure THalsteadWalker.CountNode(const pCursor: TTSTreeCursor; pClass: TKindClass; var pCounts: THalsteadCounts);
begin
  var LNode: TTSNode:= pCursor.CurrentNode;
  if pClass in [kcIdentifier, kcOperand] then
  begin
    var LKey: string:= NodeText(FSrc, LNode);
    if pClass = kcIdentifier then LKey:= LowerCase(LKey);
    Inc(pCounts.TotalOperands);
    FOperands.TryAdd(LKey, 0);
  end
  else if (pClass <> kcSkip) and (LNode.EndByte > LNode.StartByte) then  // zero width = a MISSING token
  begin
    Inc(pCounts.TotalOperators);
    FOperators.TryAdd(FName[LNode.Symbol], 0);
  end;
end;

{ The Halstead counts of every token under pBody: comments and preprocessor nodes are skipped with
  their subtree, an operand is not descended into, every other leaf is an operator. }
function THalsteadWalker.Count(const pBody: TTSNode): THalsteadCounts;
begin
  Result:= Default(THalsteadCounts);
  FOperators.Clear;
  FOperands.Clear;
  var LCursor: TTSTreeCursor:= TTSTreeCursor.Create(pBody);
  try
    var LDepth: Integer:= 0;
    repeat
      var LClass: TKindClass:= ClassOf(LCursor.CurrentNode);
      if (LClass in [kcRoutine, kcOther]) and LCursor.GotoFirstChild then
      begin
        Inc(LDepth);
        Continue;
      end;
      CountNode(LCursor, LClass, Result);
      while (LDepth > 0) and not LCursor.GotoNextSibling do
      begin
        LCursor.GotoParent;
        Dec(LDepth);
      end;
    until LDepth = 0;
  finally
    LCursor.Free;
  end;
  Result.DistinctOperators:= FOperators.Count;
  Result.DistinctOperands:= FOperands.Count;
end;

{ Every routine definition (defProc) with a begin..end body, nested ones included, in source order. }
procedure THalsteadWalker.Collect(const pRoot: TTSNode; pOut: TList<THalsteadSpan>);
begin
  var LCursor: TTSTreeCursor:= TTSTreeCursor.Create(pRoot);
  try
    var LDepth: Integer:= 0;
    repeat
      var LNode: TTSNode:= LCursor.CurrentNode;
      if ClassOf(LNode) = kcRoutine then
      begin
        var LBody: TTSNode:= LNode.ChildByField('body');
        if (not LBody.IsNull) and (LBody.NodeType = NODE_BLOCK) then
        begin
          var LSpan: THalsteadSpan;
          LSpan.FirstLine:= Integer(LNode.StartPoint.Row) + 1;
          LSpan.LastLine:= Integer(LNode.EndPoint.Row) + 1;
          LSpan.Counts:= Count(LBody);
          pOut.Add(LSpan);
        end;
      end;
      if LCursor.GotoFirstChild then
        Inc(LDepth)
      else
        while (LDepth > 0) and not LCursor.GotoNextSibling do
        begin
          LCursor.GotoParent;
          Dec(LDepth);
        end;
    until LDepth = 0;
  finally
    LCursor.Free;
  end;
end;

function HalsteadOfRoutines(const pSrc: TBytes; const pRoot: TTSNode): TArray<THalsteadSpan>;
begin
  Result:= nil;
  if pRoot.IsNull then Exit;
  var LList: TList<THalsteadSpan>:= TList<THalsteadSpan>.Create;
  var LWalker: THalsteadWalker:= THalsteadWalker.Create(pSrc);
  try
    LWalker.Collect(pRoot, LList);
    Result:= LList.ToArray;
  finally
    LWalker.Free;
    LList.Free;
  end;
end;

function FindHalsteadSpan(const pSpans: TArray<THalsteadSpan>; pLine: Integer; out pSpan: THalsteadSpan): Boolean;
begin
  Result:= False;
  pSpan:= Default(THalsteadSpan);
  for var LSpan: THalsteadSpan in pSpans do
    if InRange(pLine, LSpan.FirstLine, LSpan.LastLine) and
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
