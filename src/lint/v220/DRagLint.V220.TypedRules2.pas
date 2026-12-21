unit DRagLint.V220.TypedRules2;  // dl:ok cycle-participant-unit@9abc -- REVIEWED 2026-12-21 LZ22-1: the cycle runs through AstChecks, which is already the reviewed circular-uses edge of the V220 typed lane (implementation-section edge, no interface cycle); this unit only reads the parse cache

{ 2.2 LSPS5 (slice S5 of docs\superpowers\specs\2026-12-22-lsp-typed-rules-design.md): the typed rules R5, R6, R11, R12 and R13.

  NEW RULES (a lane of the v151 dispatcher, both OFF, both silent without a repository / fact):
    enum-ord-out-of-domain  (R5)  a FieldByName of an enumeration column of the field repository (ENUMTYPE) is assigned a number
                                  that is no value of the enumeration, or Ord(X) of an enumeration other than the column's.
    param-type-mismatch     (R6)  ParamByName('P').AsXxx := v where the SQL binds :P to a column of another kind, or where the
                                  type of v is wider than the accessor holds.
  WIDENED RULES (no new id; the checks live in DRagLint.Diagnostics.AstChecks and ask this unit for a type the index cannot give):
    float-equality-comparison (R12), format-specifier-type-mismatch (R11), interface-object-mixing (R13).

  SITES: CollectTypedSites2 is the ONE list of positions these rules ask a fact at; `typefacts --sites rules` and the rules call
  it, so a site is asked exactly where it is judged. A fact is used only while the shared reader (DRagLint.V220.TypedFacts)
  calls it valid; a stale fact, a row that failed or no row leaves the rule silent at that site and counted. }

interface

uses
    System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.V151.Api
  ;

const
  /// <summary>R5: a number or Ord() written to an enumeration column that is not in the enumeration.</summary>
  RULE_ENUM_ORD = 'enum-ord-out-of-domain';
  /// <summary>R6: a ParamByName accessor that does not fit the column the SQL binds the parameter to, or a value it narrows.</summary>
  RULE_PARAM_TYPE = 'param-type-mismatch';

type
  /// <summary>Where a typed rule asks for a fact.</summary>
  /// <remarks>ts2Operand: a dotted or called operand of = / &lt;&gt; (R12). ts2FormatArg: a non-literal argument of Format (R11).
  /// ts2OrdArg: the argument of Ord (R5). ts2ParamValue: the value assigned to a ParamByName accessor (R6).
  /// ts2AliasSource: the object an interface variable is given (I := X, I := X as IFoo, Supports(X, IFoo, I)) in a
  /// routine that also frees something by hand (R13).</remarks>
  TTypedSite2Kind = (ts2Operand, ts2FormatArg, ts2OrdArg, ts2ParamValue, ts2AliasSource);

  /// <summary>One position a fact is asked at.</summary>
  TTypedSite2 = record
    /// <summary>The site class.</summary>
    Kind    : TTypedSite2Kind;
    /// <summary>1-based line of the anchor identifier.</summary>
    Line    : Integer;
    /// <summary>1-based character column of the anchor identifier.</summary>
    Col     : Integer;
    /// <summary>1-based end column of the anchor identifier.</summary>
    EndCol  : Integer;
    /// <summary>The anchor identifier's text.</summary>
    Name    : string;
    /// <summary>The accessor of a ts2ParamValue site (AsInteger); '' otherwise.</summary>
    Accessor: string;
    /// <summary>The expression the site stands in (the operand, the argument, the assigned value).</summary>
    Expr    : TTSNode;
  end;

  /// <summary>The checker entry points of lane LSPS5; every method is called by TV151Dispatch.</summary>
  /// <remarks>Stateless; class methods only. A method with nothing to check returns nil.</remarks>
  TV220TypedRules2 = class
  public
    /// <summary>Declares the two rule ids of the lane (both OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas.</summary>
    /// <param name="ACtx">The file being linted; Store may be nil (then nothing is reported).</param>
    /// <returns>Findings of the rules ACtx wants; nil when none.</returns>
    /// <remarks>Reads the typefacts sidecar of the index and the field repository; writes nothing.</remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>No form check.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>nil.</returns>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>No raw-byte check.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content.</param>
    /// <returns>nil.</returns>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>No project-wide check.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

/// <summary>The positions of one unit that need a fact for R5, R6, R11, R12 and R13.</summary>
/// <param name="pFile">The .pas file.</param>
/// <returns>Sites in source order, one per position; empty for an unreadable file.</returns>
function CollectTypedSites2(const pFile: string): TArray<TTypedSite2>;

/// <summary>The static type DelphiLSP gave for the name an expression ends in.</summary>
/// <param name="pStore">The project index; its typefacts sidecar is read. nil: no fact.</param>
/// <param name="pFile">The unit the expression is in.</param>
/// <param name="pExpr">A dotted path, a call or a plain name.</param>
/// <param name="pType">The type text; '' when none.</param>
/// <returns>True only for a VALID answered fact of a value (a stale fact, a failed row or no row: False and counted).</returns>
/// <remarks>Used by the widened checks of DRagLint.Diagnostics.AstChecks. Silent and uncounted without a sidecar.</remarks>
function TypedTypeOfExpr(const pStore: ISymbolStore; const pFile: string; const pExpr: TTSNode; out pType: string): Boolean;

/// <summary>Whether a Format specifier cannot take an argument of this type (EConvertError at run time).</summary>
/// <param name="pType">The argument's type text (Double, Integer, string ...); unknown kinds are never bad.</param>
/// <param name="pSpec">The conversion character, any case (d u x f g e n m s).</param>
/// <returns>True when the pair raises.</returns>
function FormatSpecRejects(const pType: string; pSpec: Char): Boolean;

/// <summary>Why a value of this type does not fit a ParamByName accessor.</summary>
/// <param name="pAccessor">AsInteger, AsSmallInt ... (any case).</param>
/// <param name="pType">The value's type text.</param>
/// <returns>'' when it fits or either side is not an integer / float kind; else a short reason.</returns>
function ParamNarrowing(const pAccessor, pType: string): string;  // dl:ok unused-public-symbol@c3fd -- REVIEWED 2026-12-21 LSPS5: public for the DLTester area v220lsps5 (tests are not in the project index)

implementation

uses
    System.Classes
  , System.StrUtils
  , System.RegularExpressions
  , System.Generics.Defaults
  , DRagLint.Diagnostics.ParseCache  // dl:ok circular-uses@c2c5 -- REVIEWED 2026-12-21 LSPS5: implementation-section edge; AstChecks asks this unit for a type, this unit reads the same parse cache; compiles, no interface cycle
  , DRagLint.Storage.SQLite
  , DRagLint.LSP.TypeFacts
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V154.SqlText
  , DRagLint.V154.SCHEMA.Support
  , DRagLint.V164.RepoFacts
  , DRagLint.V220.TypedFacts
  ;

const
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_BINARY = 'exprBinary';
  N_ASSIGN = 'assignment';
  N_BRACKETS = 'exprBrackets';
  N_COMMENT = 'comment';
  N_LIT_STRING = 'literalString';
  N_LIT_NUMBER = 'literalNumber';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  F_OPERATOR = 'operator';
  OP_EQ = 'kEq';
  OP_NEQ = 'kNeq';
  N_DEFPROC = 'defProc';
  SUPPORTS_OUT_ARGS = 3;
  SEVERITY_WARN = 'warning';
  CATEGORY = 'project-wide';
  DATABASE_CLASSES = '^T(FD|IB|pFIB|FIB|UIB|Uni|Z(Read|Update|Query|Table|Connection)|SQL(Query|DataSet|Table|Connection))';
  INT_TYPES: array[0..11] of string = ('integer', 'longint', 'cardinal', 'longword', 'smallint', 'word', 'byte', 'shortint', 'int64', 'uint64',
    'nativeint', 'nativeuint');
  FLOAT_TYPES: array[0..5] of string = ('double', 'single', 'extended', 'real', 'real48', 'currency');
  STRING_TYPES: array[0..6] of string = ('string', 'ansistring', 'unicodestring', 'widestring', 'shortstring', 'utf8string', 'rawbytestring');
  BITS_8 = 8;
  BITS_16 = 16;
  BITS_32 = 32;
  BITS_64 = 64;
  UNKNOWN_BITS = 0;
  NOT_A_VALUE: array[0..2] of string = ('type', 'procedure', 'unit');
  INTEGER_ACCESSORS: array[0..6] of string = ('asinteger', 'assmallint', 'aslargeint', 'asword', 'asbyte', 'aslongword', 'asshortint');
  FLOAT_ACCESSORS: array[0..5] of string = ('asfloat', 'ascurrency', 'asbcd', 'assingle', 'asextended', 'asfmtbcd');
  TEXT_ACCESSORS: array[0..3] of string = ('asstring', 'asansi', 'aswidestring', 'asmemo');
  DATE_ACCESSORS: array[0..3] of string = ('asdatetime', 'asdate', 'astime', 'assqltimestamp');
  ORD_CALL = 'Ord(';
  BIND_OPERATORS = '(?:=|<>|<=|>=|<|>|\bLIKE\b|\bSTARTING\s+WITH\b|\bCONTAINING\b)';

type
  TTypeKind = (tkOther, tkInt, tkFloat, tkString);

{ ---- the type text ---- }

{ The bare type name: no unit prefix, no generic arguments, lower case. }
function BareType(const pType: string): string;
begin
  Result:= pType.Trim;
  var LAngle: Integer:= Result.IndexOf('<');
  if LAngle >= 0 then Result:= Result.Substring(0, LAngle);
  var LDot: Integer:= Result.LastIndexOf('.');
  if LDot >= 0 then Result:= Result.Substring(LDot + 1);
  Result:= Result.ToLower;
end;

function KindOf(const pType: string): TTypeKind;
begin
  var LName: string:= BareType(pType);
  Result:= tkOther;
  for var LItem: string in INT_TYPES do
  begin
    if LName = LItem then Exit(tkInt);
  end;
  for var LItem: string in FLOAT_TYPES do
  begin
    if LName = LItem then Exit(tkFloat);
  end;
  for var LItem: string in STRING_TYPES do
  begin
    if LName = LItem then Exit(tkString);
  end;
end;

function BitsOf(const pType: string): Integer;
begin
  var LName: string:= BareType(pType);
  Result:= UNKNOWN_BITS;
  if (LName = 'byte') or (LName = 'shortint') then Result:= BITS_8
  else if (LName = 'smallint') or (LName = 'word') then Result:= BITS_16
  else if (LName = 'integer') or (LName = 'longint') or (LName = 'cardinal') or (LName = 'longword') then Result:= BITS_32
  else if (LName = 'int64') or (LName = 'uint64') or (LName = 'nativeint') or (LName = 'nativeuint') then Result:= BITS_64;
end;

function AccessorBits(const pAccessor: string): Integer;
begin
  var LName: string:= pAccessor.ToLower;
  Result:= UNKNOWN_BITS;
  if (LName = 'asbyte') or (LName = 'asshortint') then Result:= BITS_8
  else if (LName = 'assmallint') or (LName = 'asword') then Result:= BITS_16  // dl:ok repeated-string-literal@e327 -- REVIEWED 2026-12-21 LZ22-1: accessor-name token of the typed-rule lookup tables; each rule unit keeps its own table of the same Delphi API names, a shared constant would couple the units for no gain
  else if (LName = 'asinteger') or (LName = 'aslongword') then Result:= BITS_32  // dl:ok repeated-string-literal@dd98 -- REVIEWED 2026-12-21 LZ22-1: accessor-name token of the typed-rule lookup tables; each rule unit keeps its own table of the same Delphi API names, a shared constant would couple the units for no gain
  else if LName = 'aslargeint' then Result:= BITS_64;  // dl:ok repeated-string-literal@1fe1 -- REVIEWED 2026-12-21 LZ22-1: accessor-name token of the typed-rule lookup tables; each rule unit keeps its own table of the same Delphi API names, a shared constant would couple the units for no gain
end;

function FormatSpecRejects(const pType: string; pSpec: Char): Boolean;
begin
  var LKind: TTypeKind:= KindOf(pType);
  Result:= False;
  if LKind = tkOther then Exit;
  case LowerCase(pSpec)[1] of
    'd', 'u', 'x': Result:= LKind in [tkFloat, tkString];
    'f', 'g', 'e', 'n', 'm': Result:= LKind in [tkInt, tkString];
    's': Result:= LKind in [tkInt, tkFloat];
  else Result:= False;
  end;
end;

function ParamNarrowing(const pAccessor, pType: string): string;
begin
  Result:= '';
  var LBits: Integer:= AccessorBits(pAccessor);
  if LBits = UNKNOWN_BITS then Exit;
  var LKind: TTypeKind:= KindOf(pType);
  if LKind = tkFloat then Result:= Format('%s truncates a %s value', [pAccessor, pType.Trim])
  else if (LKind = tkInt) and (BitsOf(pType) > LBits) then Result:= Format('%s cannot hold every value of %s', [pAccessor, pType.Trim]);
end;

{ ---- the fact behind a node ---- }

function FactsOfStore(const pStore: ISymbolStore): TTypedFacts;
begin
  Result:= nil;
  if (Assigned(pStore)) and (pStore is TSQLiteSymbolStore) then Result:= TypedFactsFor((pStore as TSQLiteSymbolStore).DbPath);
end;

{ The identifier an expression ends in: the last name of a dotted path, the callee of a call. }
function AnchorOfExpr(const pNode: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if pNode.IsNull then Exit;
  if pNode.NodeType = N_IDENT then Exit(pNode);
  if pNode.NodeType = N_DOT then Exit(AnchorOfExpr(pNode.ChildByField(F_RHS)));
  if pNode.NodeType = N_CALL then Exit(AnchorOfExpr(pNode.ChildByField(F_ENTITY)));
end;

function FactOfFile(const pFacts: TTypedFacts; const pFile: string; const pExpr: TTSNode; out pFact: TTypeFact): Boolean;
begin
  Result:= False;
  pFact:= Default(TTypeFact);
  var LAnchor: TTSNode:= AnchorOfExpr(pExpr);
  if LAnchor.IsNull then Exit;
  NoteTypedRulesRan;
  var LLook: TTypedLookup:= pFacts.Lookup(pFile, Integer(LAnchor.StartPoint.row) + 1, TAstParseCache.CharCol(pFile, LAnchor.StartPoint), pFact);
  CountTyped(LLook);
  Result:= (LLook = tlFound) and (pFact.Outcome = tfoAnswered) and (pFact.LspTypeText <> '') and not MatchText(pFact.DeclKind, NOT_A_VALUE);
end;

function TypedTypeOfExpr(const pStore: ISymbolStore; const pFile: string; const pExpr: TTSNode; out pType: string): Boolean;
var
  LFacts: TTypedFacts;
  LFact : TTypeFact;
begin
  pType:= '';
  LFacts:= FactsOfStore(pStore);
  Result:= (Assigned(LFacts)) and FactOfFile(LFacts, pFile, pExpr, LFact);  // dl:ok side-effect-in-short-circuit@be5b -- REVIEWED 2026-12-21 LZ22-1: FactOfFile writes only its out parameter pFact, which is read after the test only on the path where the call ran; skipping it on a failed left operand is the intended guard
  if Result then pType:= LFact.LspTypeText.Trim;
end;

{ ---- the site collector ---- }

function IsLiteral(const pNode: TTSNode): Boolean;
begin
  Result:= pNode.IsNull or (pNode.NodeType = N_LIT_STRING) or (pNode.NodeType = N_LIT_NUMBER);
end;

type
  TCollector2 = class
  strict private
    FFile : string;
    FSrc  : TBytes;
    FSites: TList<TTypedSite2>;
    FFreesByHand: Boolean;
    function Txt(const pNode: TTSNode): string;
    procedure Add(pKind: TTypedSite2Kind; const pExpr: TTSNode; const pAccessor: string);
    function CalleeName(const pCall: TTSNode): string;
    function ParamAccessor(const pAssign: TTSNode; out pValue: TTSNode; out pAccessor: string): Boolean;
    procedure OnBinary(const pNode: TTSNode);
    procedure OnCall(const pNode: TTSNode);
    procedure OnAssign(const pNode: TTSNode);
    procedure Visit(const pNode: TTSNode);
  public
    constructor Create(const pFile: string);
    destructor Destroy; override;
    function Run: TArray<TTypedSite2>;
  end;

constructor TCollector2.Create(const pFile: string);
begin
  inherited Create;
  FFile:= pFile;
  FSites:= TList<TTypedSite2>.Create;
end;

destructor TCollector2.Destroy;
begin
  FSites.Free;
  inherited;
end;

function TCollector2.Txt(const pNode: TTSNode): string;
begin
  Result:= '';
  if (not pNode.IsNull) and (Integer(pNode.EndByte) <= Length(FSrc)) then
    Result:= TEncoding.UTF8.GetString(FSrc, Integer(pNode.StartByte), Integer(pNode.EndByte - pNode.StartByte));
end;

procedure TCollector2.Add(pKind: TTypedSite2Kind; const pExpr: TTSNode; const pAccessor: string);
var
  LAnchor: TTSNode;
  LSite  : TTypedSite2;
begin
  LAnchor:= AnchorOfExpr(pExpr);
  if LAnchor.IsNull then Exit;
  LSite:= Default(TTypedSite2);
  LSite.Kind:= pKind;
  LSite.Line:= Integer(LAnchor.StartPoint.row) + 1;
  LSite.Col:= TAstParseCache.CharCol(FFile, LAnchor.StartPoint);
  LSite.EndCol:= TAstParseCache.CharCol(FFile, LAnchor.EndPoint);
  LSite.Name:= Txt(LAnchor);
  LSite.Accessor:= pAccessor;
  LSite.Expr:= pExpr;
  FSites.Add(LSite);
end;

{ The callee's last name: Format, Q.ParamByName -> ParamByName. }
function TCollector2.CalleeName(const pCall: TTSNode): string;
begin
  var LEntity: TTSNode:= pCall.ChildByField(F_ENTITY);
  if (not LEntity.IsNull) and (LEntity.NodeType = N_DOT) then LEntity:= LEntity.ChildByField(F_RHS);
  Result:= if (not LEntity.IsNull) and (LEntity.NodeType = N_IDENT) then Txt(LEntity) else '';
end;

procedure TCollector2.OnBinary(const pNode: TTSNode);
begin
  var LOp: TTSNode:= pNode.ChildByField(F_OPERATOR);
  if LOp.IsNull or ((LOp.NodeType <> OP_EQ) and (LOp.NodeType <> OP_NEQ)) then Exit;
  for var LSide: TTSNode in [pNode.ChildByField(F_LHS), pNode.ChildByField(F_RHS)] do
  begin
    if (not LSide.IsNull) and ((LSide.NodeType = N_DOT) or (LSide.NodeType = N_CALL)) then Add(ts2Operand, LSide, '');
  end;
end;

procedure TCollector2.OnCall(const pNode: TTSNode);
var
  LArgs: TTSNode;
  LName: string;
begin
  var LEntity: TTSNode:= pNode.ChildByField(F_ENTITY);
  if LEntity.IsNull or (LEntity.NodeType <> N_IDENT) then Exit;
  LName:= Txt(LEntity);
  LArgs:= pNode.ChildByField(F_ARGS);
  if LArgs.IsNull or (LArgs.NamedChildCount = 0) then Exit;
  if SameText(LName, 'Format') and (LArgs.NamedChildCount >= 2) and (LArgs.NamedChild(1).NodeType = N_BRACKETS) then  // dl:ok side-effect-in-short-circuit@d2a5 -- REVIEWED 2026-12-21 LZ22-1: the right operand is a tree-sitter navigation getter (ts_node_parent / ts_node_named_child) with no state change; the rule reads an unresolved external callee as an effect (FP, see FP-1.md), and the short-circuit guard is intentional
  begin
    var LList: TTSNode:= LArgs.NamedChild(1);
    for var I: Integer:= 0 to LList.NamedChildCount - 1 do
    begin
      if (LList.NamedChild(I).NodeType <> N_COMMENT) and not IsLiteral(LList.NamedChild(I)) then Add(ts2FormatArg, LList.NamedChild(I), '');
    end;
  end
  else if SameText(LName, 'Ord') and (LArgs.NamedChildCount = 1) then Add(ts2OrdArg, LArgs.NamedChild(0), '')
  else if FFreesByHand and SameText(LName, 'Supports') and (LArgs.NamedChildCount = SUPPORTS_OUT_ARGS) and (LArgs.NamedChild(0).NodeType = N_IDENT) then  // dl:ok side-effect-in-short-circuit@631f -- REVIEWED 2026-12-21 LZ22-1: the right operand is a tree-sitter navigation getter (ts_node_parent / ts_node_named_child) with no state change; the rule reads an unresolved external callee as an effect (FP, see FP-1.md), and the short-circuit guard is intentional
  begin
    Add(ts2AliasSource, LArgs.NamedChild(0), '');
  end;
end;

{ X.ParamByName('P').AsInteger := Value: the accessor and the value. }
function TCollector2.ParamAccessor(const pAssign: TTSNode; out pValue: TTSNode; out pAccessor: string): Boolean;
begin
  Result:= False;
  pAccessor:= '';
  var LLhs: TTSNode:= pAssign.ChildByField(F_LHS);
  pValue:= pAssign.ChildByField(F_RHS);
  if LLhs.IsNull or pValue.IsNull or (LLhs.NodeType <> N_DOT) then Exit;
  var LAccess: TTSNode:= LLhs.ChildByField(F_RHS);
  var LCall: TTSNode:= LLhs.ChildByField(F_LHS);
  if LAccess.IsNull or LCall.IsNull or (LAccess.NodeType <> N_IDENT) or (LCall.NodeType <> N_CALL) then Exit;
  pAccessor:= Txt(LAccess);
  Result:= pAccessor.StartsWith('As', True) and SameText(CalleeName(LCall), 'ParamByName');
end;

procedure TCollector2.OnAssign(const pNode: TTSNode);
var
  LValue   : TTSNode;
  LAccessor: string;
begin
  if ParamAccessor(pNode, LValue, LAccessor) and not IsLiteral(LValue) then Add(ts2ParamValue, LValue, LAccessor);
  if FFreesByHand and (not pNode.ChildByField(F_LHS).IsNull) and (pNode.ChildByField(F_LHS).NodeType = N_IDENT) and not pNode.ChildByField(F_RHS).IsNull then
  begin
    var LRhs: TTSNode:= pNode.ChildByField(F_RHS);
    if LRhs.NodeType = N_IDENT then Add(ts2AliasSource, LRhs, '')
    else if (LRhs.NodeType = N_BINARY) and (not LRhs.ChildByField(F_LHS).IsNull) and (LRhs.ChildByField(F_LHS).NodeType = N_IDENT) and SameText(Txt(LRhs.ChildByField(F_OPERATOR)).Trim, 'as') then
    begin
      Add(ts2AliasSource, LRhs.ChildByField(F_LHS), '');
    end;
  end;
end;

procedure TCollector2.Visit(const pNode: TTSNode);
begin
  if pNode.IsNull then Exit;
  var LType: string:= pNode.NodeType;
  var LOuter: Boolean:= FFreesByHand;
  if LType = N_DEFPROC then
  begin
    var LBody: string:= Txt(pNode);
    FFreesByHand:= LBody.Contains('.Free') or LBody.Contains('FreeAndNil') or LBody.Contains('.Destroy');
  end;
  if LType = N_BINARY then OnBinary(pNode)
  else if LType = N_CALL then OnCall(pNode)
  else if LType = N_ASSIGN then OnAssign(pNode);
  for var I: Integer:= 0 to pNode.NamedChildCount - 1 do Visit(pNode.NamedChild(I));
  FFreesByHand:= LOuter;
end;

function TCollector2.Run: TArray<TTypedSite2>;  // dl:ok separate-query-from-modifier@a8da -- REVIEWED 2026-12-21 LZ22-1: Run fills the collector sinks only through Visit and returns the de-duplicated sites; the field writes are the visitor scratch state of a one-shot collector object, so there is no separate query to split out
var
  LParsed: TParsedFile;
  LSeen  : TDictionary<Int64, Boolean>;
  LOut   : TList<TTypedSite2>;
begin
  Result:= nil;
  LParsed:= TAstParseCache.Get(FFile);
  if not Assigned(LParsed.Tree) then Exit;
  FSrc:= LParsed.Src;
  Visit(LParsed.Tree.RootNode);
  LSeen:= TDictionary<Int64, Boolean>.Create;
  LOut:= TList<TTypedSite2>.Create;
  try
    for var LSite: TTypedSite2 in FSites do
    begin
      if LSeen.TryAdd(Int64(LSite.Line) * High(Integer) + LSite.Col, True) then LOut.Add(LSite);
    end;
    LOut.Sort(TComparer<TTypedSite2>.Construct(
      function (const A, B: TTypedSite2): Integer
      begin
        Result:= if A.Line <> B.Line then A.Line - B.Line else A.Col - B.Col;
      end));
    Result:= LOut.ToArray;
  finally
    LOut.Free;
    LSeen.Free;
  end;
end;

function CollectTypedSites2(const pFile: string): TArray<TTypedSite2>;
var
  LCollector: TCollector2;
begin
  LCollector:= TCollector2.Create(pFile);
  try
    Result:= LCollector.Run;
  finally
    LCollector.Free;
  end;
end;

{ ---- findings ---- }

function Finding(const pRule, pMessage, pPath: string; pLine, pCol, pEndCol: Integer): TLintFinding;  // dl:ok primitive-obsession@857e -- REVIEWED 2026-12-21 LZ22-1: Finding mirrors the TLintFinding positional constructor used by every rule unit; a record for six arguments would only be unpacked again at the one call into TLintFinding
begin
  Result:= Default(TLintFinding);
  Result.RuleId   := pRule;
  Result.Severity := SEVERITY_WARN;
  Result.Message  := pMessage;
  Result.FilePath := pPath;
  Result.StartLine:= pLine;
  Result.StartCol := pCol;
  Result.EndLine  := pLine;
  Result.EndCol   := pEndCol;
end;

{ ---- R5 and R6 on the datasets of one unit ---- }

{ The source text of a node. }
function TextOf(const pSrc: TBytes; const pNode: TTSNode): string;
begin
  Result:= '';
  if (not pNode.IsNull) and (Integer(pNode.EndByte) <= Length(pSrc)) then
    Result:= TEncoding.UTF8.GetString(pSrc, Integer(pNode.StartByte), Integer(pNode.EndByte - pNode.StartByte));
end;

{ The accessor of a FieldByName / ParamByName member node: Q.FieldByName('X').AsInteger -> AsInteger. }
function AccessorOfMember(const pMember: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LCall: TTSNode:= pMember.Parent;
  if (not LCall.IsNull) and (LCall.NodeType = N_DOT) then LCall:= LCall.Parent;
  if LCall.IsNull or (LCall.NodeType <> N_CALL) or LCall.Parent.IsNull or (LCall.Parent.NodeType <> N_DOT) or  // dl:ok side-effect-in-short-circuit@e834 -- REVIEWED 2026-12-21 LZ22-1: the right operand is a tree-sitter navigation getter (ts_node_parent / ts_node_named_child) with no state change; the rule reads an unresolved external callee as an effect (FP, see FP-1.md), and the short-circuit guard is intentional
     (LCall.Parent.ChildByField(F_LHS).EndByte <> LCall.EndByte) then Exit;  // dl:ok side-effect-in-short-circuit@f9a8 -- REVIEWED 2026-12-21 LZ22-1: the right operand is a tree-sitter navigation getter (ts_node_parent / ts_node_named_child) with no state change; the rule reads an unresolved external callee as an effect (FP, see FP-1.md), and the short-circuit guard is intentional
  Result:= LCall.Parent.ChildByField(F_RHS);
end;

{ The value assigned to the accessor: the right side of `Path := Value` where Path ends in the accessor. }
function AssignedValue(const pAccessor: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if pAccessor.IsNull then Exit;
  var LPath: TTSNode:= pAccessor.Parent;
  if LPath.IsNull or LPath.Parent.IsNull or (LPath.Parent.NodeType <> N_ASSIGN) then Exit;  // dl:ok side-effect-in-short-circuit@ab50 -- REVIEWED 2026-12-21 LZ22-1: the right operand is a tree-sitter navigation getter (ts_node_parent / ts_node_named_child) with no state change; the rule reads an unresolved external callee as an effect (FP, see FP-1.md), and the short-circuit guard is intentional
  if LPath.Parent.ChildByField(F_LHS) = LPath then Result:= LPath.Parent.ChildByField(F_RHS);
end;

function IsIntegerAccessor(const pAccessor: string): Boolean;
begin
  Result:= MatchText(pAccessor, INTEGER_ACCESSORS);
end;

function EnumIn(const pStore: ISymbolStore; const pType: string): Boolean;
begin
  var LFound: Integer:= 0;
  for var LSym: TSymbol in pStore.FindSymbolsByExactName(BareType(pType)) do
  begin
    if (LSym.Kind = skEnum) and SameText(LSym.Name, BareType(pType)) then Inc(LFound);
  end;
  Result:= LFound = 1;
end;

function ValueList(const pValues: TArray<TRepoEnumValue>): string;
begin
  var LParts: TArray<string>:= nil;
  for var LValue: TRepoEnumValue in pValues do LParts:= LParts + [LValue.Value.ToString];
  Result:= string.Join(', ', LParts);
end;

function InDomain(const pValues: TArray<TRepoEnumValue>; pNumber: Integer): Boolean;
begin
  Result:= False;
  for var LValue: TRepoEnumValue in pValues do
  begin
    if LValue.Value = pNumber then Exit(True);
  end;
end;

type
  TUnitRun = record
    Ctx   : TV151FileCtx;
    Scan  : TSqlTextScan;
    Typed : TTypedFacts;
    Repo  : ILintRepoFacts;
    Facts : ISchemaFacts;
    Src   : TBytes;
  end;

{ R5 at one FieldByName site that stands in an enumeration column. }
function CheckEnumSite(const pRun: TUnitRun; const pSite: TSqlSite; const pTable, pColumn: string): TArray<TLintFinding>;
var
  LField : TRepoFieldFact;
  LFact  : TTypeFact;
  LValues: TArray<TRepoEnumValue>;
  LValue : TTSNode;
  LText  : string;
  LNumber: Integer;
begin
  Result:= nil;
  if (not Assigned(pRun.Repo)) or not pRun.Repo.FindField(pTable, pColumn, LField) or (not LField.IsEnum) or (LField.EnumType = '') then Exit;
  var LAccessor: TTSNode:= AccessorOfMember(pSite.Node);
  if LAccessor.IsNull or not IsIntegerAccessor(TextOf(pRun.Src, LAccessor)) then Exit;
  LValue:= AssignedValue(LAccessor);
  if LValue.IsNull then Exit;
  LValues:= pRun.Repo.EnumValuesOf(LField.EnumType);
  if Length(LValues) = 0 then Exit;
  LText:= TextOf(pRun.Src, LValue).Trim;
  if (LValue.NodeType = N_LIT_NUMBER) and TryStrToInt(LText, LNumber) then
  begin
    if not InDomain(LValues, LNumber) then
      Result:= [Finding(RULE_ENUM_ORD, Format('%s.%s holds %s (values %s): %s is none of them (field repository)', [pTable, pColumn, LField.EnumType,
        ValueList(LValues), LText]), pRun.Ctx.Path, pSite.Line, pSite.Col, pSite.EndCol)];
  end
  else if (LValue.NodeType = N_CALL) and LText.StartsWith(ORD_CALL, True) and (Assigned(pRun.Typed)) then
  begin
    var LArg: TTSNode:= LValue.ChildByField(F_ARGS);
    if LArg.IsNull or (LArg.NamedChildCount <> 1) or not FactOfFile(pRun.Typed, pRun.Ctx.Path, LArg.NamedChild(0), LFact) then Exit;  // dl:ok side-effect-in-short-circuit@18e7 -- REVIEWED 2026-12-21 LZ22-1: FactOfFile writes only its out parameter pFact, which is read after the test only on the path where the call ran; skipping it on a failed left operand is the intended guard
    var LOther: string:= BareType(LFact.LspTypeText);
    if (LOther <> '') and (LOther <> BareType(LField.EnumType)) and EnumIn(pRun.Ctx.Store, LOther) then
      Result:= [Finding(RULE_ENUM_ORD, Format('%s.%s holds %s, but Ord() of a %s is written to it (field repository, type from DelphiLSP)',
        [pTable, pColumn, LField.EnumType, LFact.LspTypeText.Trim]), pRun.Ctx.Path, pSite.Line, pSite.Col, pSite.EndCol)];
  end;
end;

{ The column a parameter is compared with or set from: `COL = :P`, `COL LIKE :P`, `SET COL = :P`. '' when none or two. }
function BoundColumn(const pSql, pParam: string): string;
begin
  Result:= '';
  var LPattern: string:= '(?i)\b([A-Z_][A-Z0-9_$]*)\s*' + BIND_OPERATORS + '\s*:' + TRegEx.Escape(pParam) + '\b';
  for var LMatch: TMatch in TRegEx.Matches(pSql, LPattern) do
  begin
    var LName: string:= LMatch.Groups[1].Value.ToUpper;
    if (Result <> '') and (Result <> LName) then Exit('');
    Result:= LName;
  end;
end;

{ Of the four kinds of value the accessor family carries, the one this accessor reads and writes. }
function AccessorGroup(const pAccessor: string): TSchemaGroup;
begin
  var LName: string:= pAccessor.ToLower;
  Result:= scgUnknown;
  if MatchText(LName, TEXT_ACCESSORS) then Result:= scgText
  else if IsIntegerAccessor(LName) or MatchText(LName, FLOAT_ACCESSORS) then Result:= scgNumber
  else if MatchText(LName, DATE_ACCESSORS) then Result:= scgDateTime
  else if LName = 'asboolean' then Result:= scgBoolean;
end;

function GroupName(pGroup: TSchemaGroup): string;
begin
  case pGroup of
    scgText, scgMemo: Result:= 'text';
    scgNumber: Result:= 'number';
    scgDateTime: Result:= 'date / time';
    scgBoolean: Result:= 'boolean';
  else
    Result:= 'binary';
  end;
end;

{ The pairs that raise or convert by locale: a number to a date, a date to a number or text, text to a date, a boolean to text or a date.
  A number into a text column and text into a number column convert by value and stay silent. }
function KindsClash(pAccessor, pColumn: TSchemaGroup): Boolean;
begin
  var LColumn: TSchemaGroup:= pColumn;
  if LColumn = scgMemo then LColumn:= scgText;
  Result:= False;
  if (pAccessor = scgUnknown) or (LColumn in [scgUnknown, scgBinary]) or (pAccessor = LColumn) then Exit;
  case pAccessor of
    scgNumber, scgText: Result:= LColumn = scgDateTime;
    scgDateTime: Result:= LColumn in [scgNumber, scgText, scgBoolean];
    scgBoolean: Result:= LColumn in [scgText, scgDateTime];
  else Result:= False;
  end;
end;

{ R6, the SQL half: a ParamByName site whose parameter the SQL binds to a column of another kind. }
function CheckParamKind(const pRun: TUnitRun; const pData: TSqlDataset; const pSite: TSqlSite; const pAccessor: string): TArray<TLintFinding>;
var
  LTable, LColumn, LReason: string;
  LCol: TSchemaColumn;
begin
  Result:= nil;
  if (not Assigned(pRun.Facts)) or (pData.Facts.Sql = '') or (pData.Facts.ParamReason <> '') or (pRun.Scan.OutsideReason(pData, True) <> '') then Exit;  // dl:ok side-effect-in-short-circuit@69a3 -- REVIEWED 2026-12-21 LZ22-1: OutsideReason only formats a reason string; the short-circuit skip is the intended order of the guards
  var LName: string:= BoundColumn(pData.Facts.Sql, pSite.Text);
  if LName = '' then Exit;
  if not TSqlTextScan.ColumnOf(pData, LName, LTable, LColumn, LReason) or not pRun.Facts.FindColumn(LTable, LColumn, LCol) then Exit;
  if LCol.Calculated or not KindsClash(AccessorGroup(pAccessor), LCol.Group) then Exit;
  Result:= [Finding(RULE_PARAM_TYPE, Format(':%s is bound to %s.%s (%s, %s), but %s writes a %s value (field repository)', [pSite.Text, LTable, LColumn,
    LCol.TypeText, GroupName(LCol.Group), pAccessor, GroupName(AccessorGroup(pAccessor))]), pRun.Ctx.Path, pSite.Line, pSite.Col, pSite.EndCol)];
end;

function MayHold(const pSource: TBytes): Boolean;
begin
  var LText: string:= TEncoding.UTF8.GetString(pSource);
  Result:= LText.Contains('FieldByName') or LText.Contains('ParamByName') or LText.Contains('FindField');
end;

{ R6, the typed half: the value written to a ParamByName accessor is wider than the accessor. }
function CheckParamValues(const pRun: TUnitRun): TArray<TLintFinding>;
var
  LFact: TTypeFact;
begin
  Result:= nil;
  if not Assigned(pRun.Typed) then Exit;
  for var LSite: TTypedSite2 in CollectTypedSites2(pRun.Ctx.Path) do
  begin
    if (LSite.Kind <> ts2ParamValue) or not FactOfFile(pRun.Typed, pRun.Ctx.Path, LSite.Expr, LFact) then Continue;  // dl:ok side-effect-in-short-circuit@2e39 -- REVIEWED 2026-12-21 LZ22-1: FactOfFile writes only its out parameter pFact, which is read after the test only on the path where the call ran; skipping it on a failed left operand is the intended guard
    var LWhy: string:= ParamNarrowing(LSite.Accessor, LFact.LspTypeText);
    if LWhy <> '' then
      Result:= Result + [Finding(RULE_PARAM_TYPE, Format('%s (value type from DelphiLSP)', [LWhy]), pRun.Ctx.Path, LSite.Line, LSite.Col, LSite.EndCol)];
  end;
end;

{ ---- the lane ---- }

class procedure TV220TypedRules2.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_ENUM_ORD, CATEGORY, SEVERITY_WARN, 'A FieldByName of an enumeration column (field repository ENUMTYPE) assigned a number that is no value of the enumeration, or Ord() of another enumeration', False));  // dl:ok hardcoded-string@4065 -- REVIEWED 2026-12-21 LZ22-1: rule catalog description for the lint rule list, English by design like every V151Rule description in this repo; not UI text
  ADecls.Add(V151Rule(RULE_PARAM_TYPE, CATEGORY, SEVERITY_WARN, 'A ParamByName accessor of another kind than the column the SQL binds the parameter to, or one that truncates the value it is given', False));  // dl:ok hardcoded-string@3304 -- REVIEWED 2026-12-21 LZ22-1: rule catalog description for the lint rule list, English by design like every V151Rule description in this repo; not UI text
end;

class function TV220TypedRules2.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  LRun     : TUnitRun;
  LAccessor: TTSNode;
  LParsed  : TParsedFile;
  LDbClass : TRegEx;
begin
  Result:= nil;
  var LEnums: Boolean:= ACtx.Wants(RULE_ENUM_ORD);
  var LParams: Boolean:= ACtx.Wants(RULE_PARAM_TYPE);
  if (not Assigned(ACtx.Store)) or not (LEnums or LParams) then Exit;
  LParsed:= TAstParseCache.Get(ACtx.Path);
  if (not Assigned(LParsed.Tree)) or not MayHold(LParsed.Src) then Exit;
  LRun:= Default(TUnitRun);
  LRun.Ctx:= ACtx;
  LRun.Src:= LParsed.Src;
  LRun.Typed:= FactsOfStore(ACtx.Store);
  LRun.Repo:= if LEnums then LintRepoFactsOf(ACtx.Store) else nil;
  LRun.Facts:= if LParams then FactsOf(ACtx) else nil;
  LRun.Scan:= TSqlTextScan.Create(ACtx.Path, ACtx.Store, ACtx.FileId);
  LDbClass:= TRegEx.Create(DATABASE_CLASSES, [roIgnoreCase]);
  try
    for var LData: TSqlDataset in LRun.Scan.Datasets do
    begin
      if not LDbClass.IsMatch(LData.DataClass) then Continue;
      for var LSite: TSqlSite in LData.Sites do  // dl:ok multiple-loop-jumps@f4a9 -- REVIEWED 2026-12-21 LZ22-1: both Continue statements are leading guards (unknown site, no accessor) of a flat site loop; merging them would nest the body one level deeper for no gain
      begin
        if (not LSite.Known) or LSite.Node.IsNull then Continue;
        if LEnums and (LSite.Kind = sskField) then
        begin
          var LTable, LColumn, LReason: string;
          if TSqlTextScan.ColumnOf(LData, LSite.Text, LTable, LColumn, LReason) then Result:= Result + CheckEnumSite(LRun, LSite, LTable, LColumn);
        end
        else if LParams and (LSite.Kind = sskParam) then
        begin
          LAccessor:= AccessorOfMember(LSite.Node);
          if LAccessor.IsNull then Continue;
          Result:= Result + CheckParamKind(LRun, LData, LSite, TextOf(LParsed.Src, LAccessor));
        end;
      end;
    end;
    if LParams then Result:= Result + CheckParamValues(LRun);
  finally
    LRun.Scan.Free;
  end;
end;

class function TV220TypedRules2.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@0fef -- REVIEWED 2026-12-21 LSPS5: fixed TV151 lane hook signature; this lane has no form / raw-byte / project check
begin
  Result:= nil;
end;

class function TV220TypedRules2.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@92a0 -- REVIEWED 2026-12-21 LSPS5: fixed TV151 lane hook signature; this lane has no form / raw-byte / project check
begin
  Result:= nil;
end;

class function TV220TypedRules2.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@6b57 -- REVIEWED 2026-12-21 LSPS5: fixed TV151 lane hook signature; this lane has no form / raw-byte / project check
begin
  Result:= nil;
end;

end.
