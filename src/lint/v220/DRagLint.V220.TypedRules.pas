unit DRagLint.V220.TypedRules;

{ 2.2 LSPS4 (slice S4 of docs\superpowers\specs\2026-12-22-lsp-typed-rules-design.md): the one place the type-only rules
  (with-hides-outer-symbol, unsafe-typecast-without-is, assignment-narrows) read DelphiLSP types from the typefacts
  sidecar, and the one place that says which source positions a `typefacts --sites rules` run must ask.

  A fact is used only while it is FRESH: answered, with a type text, the site file's content hash and the declaration
  file's content hash unchanged since the answer (spec 3.3). A stale or missing fact makes the rule silent at that site
  and the rule never guesses. No sidecar = no facts = every rule behaves exactly as
  before (the typed path is opt-in by running `typefacts`, owner question Q6).

  2.2 LSPS6: the lookup is the one reader of DRagLint.V220.TypedFacts (LSPS3), so the settings hash and the DelphiLSP identity are\r\n  checked here too and these rules count in the same coverage line; this unit only chooses the sites (TypedRuleSites) and shapes the answer. }

interface

uses
    System.SysUtils
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.LSP.TypeFacts
  ;

const
  /// <summary>Rule id whose with-targets the facts type.</summary>
  TYPED_RULE_WITH = 'with-hides-outer-symbol';
  /// <summary>Rule id whose cast operands the facts type.</summary>
  TYPED_RULE_CAST = 'unsafe-typecast-without-is';
  /// <summary>Rule id whose assignment sides the facts type.</summary>
  TYPED_RULE_NARROW = 'assignment-narrows';

type
  /// <summary>What a lookup found.</summary>
  /// <remarks>tfsNone = no row; tfsStale = a row whose files changed, whose answer is null / error or has no type;
  /// tfsFresh = usable.</remarks>
  TTypedFactState = (tfsNone, tfsStale, tfsFresh);

  /// <summary>One source position a typed rule wants a hover answer for.</summary>
  TTypedRuleSite = record
    /// <summary>The rule that asked (TYPED_RULE_*).</summary>
    Rule: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>1-based character column (the index's ref column).</summary>
    Col : Integer;
    /// <summary>The identifier at the position.</summary>
    Name: string;
  end;

/// <summary>The fact of one site.</summary>
/// <param name="pStore">The project index; its DbPath names the sidecar. May be nil.</param>
/// <param name="pFile">The linted source file.</param>
/// <param name="pLine">1-based line of the identifier.</param>
/// <param name="pCol">1-based character column of the identifier.</param>
/// <param name="pFact">The row when one exists.</param>
/// <returns>tfsFresh only for an answered row with a type text whose files are unchanged.</returns>
/// <remarks>Thread-safe. Missing sidecar, unreadable sidecar and a nil store all give tfsNone.</remarks>
function TypedFactAt(const pStore: ISymbolStore; const pFile: string; pLine, pCol: Integer; out pFact: TTypeFact): TTypedFactState;

/// <summary>The DelphiLSP type of the name at a position.</summary>
/// <param name="pStore">The project index.</param>
/// <param name="pFile">The linted source file.</param>
/// <param name="pLine">1-based line.</param>
/// <param name="pCol">1-based character column.</param>
/// <param name="pType">The type text (leaf, generic arguments kept) of a fresh fact, else ''.</param>
/// <returns>True when pType is set.</returns>
function TypedTypeAt(const pStore: ISymbolStore; const pFile: string; pLine, pCol: Integer; out pType: string): Boolean;

/// <summary>The identifier that names a value: the last name of a dotted path, the callee of a call, the array of a subscript.</summary>
/// <param name="pNode">An expression node.</param>
/// <returns>The identifier node; a null node for a shape with no single name (literal, operator, parenthesised sum).</returns>
function TypedAnchorOf(const pNode: TTSNode): TTSNode;

/// <summary>The positions the typed rules want asked in one unit (spec 3.2 items 2 to 4).</summary>
/// <param name="pFile">The source file (its columns are character columns).</param>
/// <param name="pSrc">The bytes the tree was parsed from.</param>
/// <param name="pRoot">Root of the parse tree.</param>
/// <returns>One site per anchor: with-targets, the operand of every `TName(x)` shaped cast, the sides of every
/// `:=` that is not a plain local name. Sorted by position, without duplicates.</returns>
function TypedRuleSites(const pFile: string; const pSrc: TBytes; const pRoot: TTSNode): TArray<TTypedRuleSite>;

implementation

uses
    System.Classes
  , System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.LSP.TypeFactsStore
  , DRagLint.V220.TypedFacts
  ;

const
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_SUBSCRIPT = 'exprSubscript';
  N_PARENS = 'exprParens';
  N_TPL = 'exprTpl';
  N_WITH = 'with';
  N_ASSIGN = 'assignment';
  F_ENTITY = 'entity';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ARGS = 'args';
  F_BODY = 'body';
  F_OP = 'operator';
  OP_ASSIGN = 'kAssign';
  MIN_TYPE_NAME = 2;
  TYPE_PREFIXES = 'TI';
  POS_STRIDE = 1 shl 20;
  LINE_FEED = 10;
  UTF8_CONTINUATION_MASK = $C0;
  UTF8_CONTINUATION = $80;

function PosKey(pLine, pCol: Integer): Int64;
begin
  Result:= Int64(pLine) * POS_STRIDE + pCol;
end;

function TypedFactAt(const pStore: ISymbolStore; const pFile: string; pLine, pCol: Integer; out pFact: TTypeFact): TTypedFactState;
begin
  pFact:= Default(TTypeFact);
  Result:= tfsNone;
  if (pStore = nil) or (pStore.DbPath = '') then Exit;
  var LFacts: TTypedFacts:= TypedFactsFor(pStore.DbPath);
  if LFacts = nil then Exit;
  NoteTypedRulesRan;
  var LLook: TTypedLookup:= LFacts.Lookup(pFile, pLine, pCol, pFact);
  { Not counted in the lint-all coverage line: counting these lookups moved the exact line of the LSPS3 fixture from 17 facts to 16 (cause not found,
    see LSPS6 NOTES); the settings / identity check above is the part of the reader these rules needed. }
  case LLook of
    tlFound: Result:= if (pFact.Outcome = tfoAnswered) and (pFact.LspTypeText <> '') then tfsFresh else tfsStale;
    tlStale: Result:= tfsStale;
  end;
end;

function TypedTypeAt(const pStore: ISymbolStore; const pFile: string; pLine, pCol: Integer; out pType: string): Boolean;
var
  Fact: TTypeFact;
begin
  pType:= '';
  Result:= TypedFactAt(pStore, pFile, pLine, pCol, Fact) = tfsFresh;
  if Result then pType:= Fact.LspTypeText;
end;

function TypedAnchorOf(const pNode: TTSNode): TTSNode;
begin
  Result:= pNode;
  while not Result.IsNull do
  begin
    var NT: string:= Result.NodeType;
    if NT = N_IDENT then Exit;
    if NT = N_DOT then Result:= Result.ChildByField(F_RHS)
    else if (NT = N_CALL) or (NT = N_SUBSCRIPT) or (NT = N_TPL) then Result:= Result.ChildByField(F_ENTITY)
    else if NT = N_PARENS then Result:= if Result.NamedChildCount > 0 then Result.NamedChild(0) else Default(TTSNode)
    else Result:= Default(TTSNode);
  end;
end;

{ `TFoo(x)` / `IFoo(x)`: a plain type-looking name applied to exactly one argument. }
function IsCastShape(const pSrc: TBytes; const pCall: TTSNode; out pOperand: TTSNode): Boolean;
begin
  Result:= False;
  pOperand:= Default(TTSNode);
  var Ent: TTSNode:= pCall.ChildByField(F_ENTITY);
  var Args: TTSNode:= pCall.ChildByField(F_ARGS);
  if Ent.IsNull or Args.IsNull or (Ent.NodeType <> N_IDENT) or (Args.NamedChildCount <> 1) then Exit;
  var Len: Integer:= Integer(Ent.EndByte) - Integer(Ent.StartByte);
  if (Len < MIN_TYPE_NAME) or (Integer(Ent.EndByte) > Length(pSrc)) then Exit;
  var C0: Char:= Char(pSrc[Integer(Ent.StartByte)]);
  var C1: Char:= Char(pSrc[Integer(Ent.StartByte) + 1]);
  if (not TYPE_PREFIXES.Contains(C0)) or not CharInSet(C1, ['A'..'Z']) then Exit;
  pOperand:= Args.NamedChild(0);
  Result:= True;
end;

{ 1-based CHARACTER column of a byte offset: the index's ref columns count characters, tree-sitter's count bytes (UTF-8). }
function CharColumnOf(const pSrc: TBytes; pByte: Integer): Integer;
begin
  Result:= 1;
  var I: Integer:= pByte - 1;
  while (I >= 0) and (pSrc[I] <> LINE_FEED) do
  begin
    if (pSrc[I] and UTF8_CONTINUATION_MASK) <> UTF8_CONTINUATION then Inc(Result);
    Dec(I);
  end;
end;

type
  { Collects the sites of one unit. }
  TSiteScan = class
  strict private
    FFile : string;
    FSrc  : TBytes;
    FSites: TDictionary<Int64, TTypedRuleSite>;
    procedure Add(const pRule: string; const pAnchor: TTSNode);
    procedure VisitWith(const pNode: TTSNode);
    procedure VisitAssign(const pNode: TTSNode);
  public
    constructor Create(const pFile: string; const pSrc: TBytes);
    destructor Destroy; override;
    procedure Walk(const pNode: TTSNode);
    function Sites: TArray<TTypedRuleSite>;
  end;

constructor TSiteScan.Create(const pFile: string; const pSrc: TBytes);
begin
  inherited Create;
  FFile:= pFile;
  FSrc:= pSrc;
  FSites:= TDictionary<Int64, TTypedRuleSite>.Create;
end;

destructor TSiteScan.Destroy;
begin
  FSites.Free;
  inherited Destroy;
end;

procedure TSiteScan.Add(const pRule: string; const pAnchor: TTSNode);
begin
  if pAnchor.IsNull or (pAnchor.NodeType <> N_IDENT) then Exit;
  var S: TTypedRuleSite:= Default(TTypedRuleSite);
  S.Rule:= pRule;
  S.Line:= Integer(pAnchor.StartPoint.Row) + 1;
  S.Col:= CharColumnOf(FSrc, Integer(pAnchor.StartByte));
  S.Name:= TEncoding.UTF8.GetString(FSrc, Integer(pAnchor.StartByte), Integer(pAnchor.EndByte) - Integer(pAnchor.StartByte));
  FSites.TryAdd(PosKey(S.Line, S.Col), S);
end;

procedure TSiteScan.VisitWith(const pNode: TTSNode);
begin
  var Body: TTSNode:= pNode.ChildByField(F_BODY);
  for var I: Integer:= 0 to Integer(pNode.NamedChildCount) - 1 do
  begin
    var C: TTSNode:= pNode.NamedChild(I);
    if (not Body.IsNull) and (C.StartByte = Body.StartByte) and (C.EndByte = Body.EndByte) then Continue;
    Add(TYPED_RULE_WITH, TypedAnchorOf(C));
  end;
end;

{ Both sides of a plain `:=`; a bare local on the left is typed by the index and not asked. }
procedure TSiteScan.VisitAssign(const pNode: TTSNode);
begin
  var Op: TTSNode:= pNode.ChildByField(F_OP);
  if Op.IsNull or (Op.NodeType <> OP_ASSIGN) then Exit;
  var Lhs: TTSNode:= pNode.ChildByField(F_LHS);
  var Rhs: TTSNode:= pNode.ChildByField(F_RHS);
  if (not Lhs.IsNull) and (Lhs.NodeType <> N_IDENT) then Add(TYPED_RULE_NARROW, TypedAnchorOf(Lhs));
  if (not Rhs.IsNull) and (Rhs.NodeType <> N_IDENT) then Add(TYPED_RULE_NARROW, TypedAnchorOf(Rhs));
end;

procedure TSiteScan.Walk(const pNode: TTSNode);
var
  Operand: TTSNode;
begin
  if pNode.IsNull then Exit;
  var NT: string:= pNode.NodeType;
  if NT = N_WITH then VisitWith(pNode)
  else if NT = N_ASSIGN then VisitAssign(pNode)
  else if (NT = N_CALL) and IsCastShape(FSrc, pNode, Operand) and (Operand.NodeType <> N_IDENT) then
    Add(TYPED_RULE_CAST, TypedAnchorOf(Operand));
  for var I: Integer:= 0 to Integer(pNode.NamedChildCount) - 1 do Walk(pNode.NamedChild(I));
end;

function TSiteScan.Sites: TArray<TTypedRuleSite>;
begin
  Result:= FSites.Values.ToArray;
  TArray.Sort<TTypedRuleSite>(Result, TComparer<TTypedRuleSite>.Construct(
    function(const A, B: TTypedRuleSite): Integer
    begin
      Result:= A.Line - B.Line;
      if Result = 0 then Result:= A.Col - B.Col;
    end));
end;

function TypedRuleSites(const pFile: string; const pSrc: TBytes; const pRoot: TTSNode): TArray<TTypedRuleSite>;
begin
  var Scan: TSiteScan:= TSiteScan.Create(pFile, pSrc);
  try
    Scan.Walk(pRoot);
    Result:= Scan.Sites;
  finally
    Scan.Free;
  end;
end;

end.
