unit DRagLint.V220.TypeOnlyFacts;

{ 2.2 LSPS4 (slice S4 of docs\superpowers\specs\2026-12-22-lsp-typed-rules-design.md): the one place the type-only rules
  (with-hides-outer-symbol, unsafe-typecast-without-is, assignment-narrows) read DelphiLSP types from the typefacts
  sidecar, and the one place that says which source positions a `typefacts --sites rules` run must ask.

  A fact is used only while it is FRESH: answered, with a type text, the site file's content hash and the declaration
  file's content hash unchanged since the answer (spec 3.3). A stale or missing fact makes the rule silent at that site
  and is counted (TypedFactCounts); the rule never guesses. No sidecar = no facts = every rule behaves exactly as
  before (the typed path is opt-in by running `typefacts`, owner question Q6).

  The sidecar is opened read-only for one file's rows at a time and closed again; nothing here holds the file. }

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

  /// <summary>Counts of the lookups of this process, for the coverage line of a typed run.</summary>
  TTypedFactCounts = record
    /// <summary>Fresh facts handed to a rule.</summary>
    Used : Integer;
    /// <summary>Rows found but not usable (files changed, null / error answer, no type).</summary>
    Stale: Integer;
    /// <summary>Sites with no row (or no sidecar at all).</summary>
    None : Integer;
  end;

/// <summary>The fact of one site.</summary>
/// <param name="pStore">The project index; its DbPath names the sidecar. May be nil.</param>
/// <param name="pFile">The linted source file.</param>
/// <param name="pLine">1-based line of the identifier.</param>
/// <param name="pCol">1-based character column of the identifier.</param>
/// <param name="pFact">The row when one exists.</param>
/// <returns>tfsFresh only for an answered row with a type text whose files are unchanged.</returns>
/// <remarks>Thread-safe. Missing sidecar, unreadable sidecar and a nil store all give tfsNone; so does every lookup while
/// the run's --dl-only is on (DlOnlyActive), and such a lookup is not counted.</remarks>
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

/// <summary>The counters since the last reset.</summary>
/// <returns>Used / stale / none.</returns>
function TypedFactCounts: TTypedFactCounts;  // dl:ok unused-public-symbol@d37b -- 2.2 LSPS4: read by the typed-rules coverage line of the facts-reader slice (LSPS3); no caller is merged yet

/// <summary>Zeroes the counters and forgets the loaded rows (a new run, or a test that rewrites the sidecar).</summary>
procedure TypedFactsReset;  // dl:ok unused-public-symbol@93e5 -- 2.2 LSPS4: called by the DLTester area v220lsps4 (tests are not in the project index) to forget loaded rows between runs

implementation

uses
    System.Classes
  , System.DateUtils
  , System.IOUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  , System.SyncObjs
  , DRagLint.LSP.TypeFactsStore
  , DRagLint.Storage.FileMembership { DlOnlyActive: --dl-only hides the sidecar }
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

type
  { One file's rows by position, with the freshness verdict the file hashes gave at load time. }
  TFileFacts = class
  public
    Rows : TDictionary<Int64, TTypeFact>;
    Fresh: TDictionary<Int64, Boolean>;
    constructor Create;
    destructor Destroy; override;
  end;

var
  GLock    : TCriticalSection;
  GFiles   : TObjectDictionary<string, TFileFacts>;  { key: sidecar stamp | file stamp | lower-case path }
  GHashes  : TDictionary<string, string>;            { key: stamp | lower-case path }
  GCounts  : TTypedFactCounts;

constructor TFileFacts.Create;
begin
  inherited Create;
  Rows:= TDictionary<Int64, TTypeFact>.Create;
  Fresh:= TDictionary<Int64, Boolean>.Create;
end;

destructor TFileFacts.Destroy;
begin
  Fresh.Free;
  Rows.Free;
  inherited Destroy;
end;

function PosKey(pLine, pCol: Integer): Int64;
begin
  Result:= Int64(pLine) * POS_STRIDE + pCol;
end;

{ Last write time and size: the cheap stamp of "this file has not changed". }
function StampOf(const pPath: string): string;
begin
  Result:= '';
  if (pPath = '') or not TFile.Exists(pPath) then Exit;
  Result:= IntToStr(TFile.GetSize(pPath)) + '@' + IntToStr(MillisecondsBetween(0, TFile.GetLastWriteTimeUtc(pPath)));
end;

{ The content hash of a file, remembered while its stamp is the same. Caller holds GLock. }
function HashOfFile(const pPath: string): string;
begin
  if pPath = '' then Exit('');
  var Key: string:= StampOf(pPath) + '|' + pPath.ToLower;
  if GHashes.TryGetValue(Key, Result) then Exit;
  Result:= FileContentHash(pPath);
  GHashes.Add(Key, Result);
end;

function IsFresh(const pFact: TTypeFact; const pFile: string): Boolean;
begin
  Result:= (pFact.Outcome = tfoAnswered) and (pFact.LspTypeText <> '')
    and (pFact.FileHash = HashOfFile(pFile))
    and ((pFact.DeclPath = '') or (pFact.DeclHash = HashOfFile(pFact.DeclPath)));
end;

{ The rows of one file; caller holds GLock. Nil when there is no sidecar or it cannot be read. }
function LoadFile(const pSidecar, pFile: string): TFileFacts;
begin
  Result:= nil;
  var SideStamp: string:= StampOf(pSidecar);
  if SideStamp = '' then Exit;
  var Key: string:= SideStamp + '|' + StampOf(pFile) + '|' + pFile.ToLower;
  if GFiles.TryGetValue(Key, Result) then Exit;
  Result:= TFileFacts.Create;
  try
    var Store: TTypeFactsStore:= TTypeFactsStore.Create(pSidecar);
    try
      for var F: TTypeFact in Store.FactsOfFile(pFile) do
      begin
        Result.Rows.AddOrSetValue(PosKey(F.Line, F.Col), F);
        Result.Fresh.AddOrSetValue(PosKey(F.Line, F.Col), IsFresh(F, pFile));
      end;
    finally
      Store.Free;
    end;
  except  // dl:ok try-except-swallowed@f185 -- 2.2 LSPS4: an unreadable or foreign-schema sidecar means no facts for this file; a lint run must never fail on it, and the rows stay empty so every lookup counts as none
    on Exception do  { an unreadable sidecar is "no facts", never a lint failure: the lookups below count as none }
    begin
      Result.Rows.Clear;
      Result.Fresh.Clear;
    end;
  end;
  GFiles.Add(Key, Result);
end;

function TypedFactAt(const pStore: ISymbolStore; const pFile: string; pLine, pCol: Integer; out pFact: TTypeFact): TTypedFactState;
begin
  pFact:= Default(TTypeFact);
  Result:= tfsNone;
  if (pStore = nil) or (pStore.DbPath = '') then Exit;
  if DlOnlyActive then Exit; { 2.4 DLONLY24: --dl-only reads no DelphiLSP data -- the lookup is "none", uncounted }
  GLock.Enter;
  try
    var Facts: TFileFacts:= LoadFile(TypeFactsPathFor(pStore.DbPath), pFile);
    var Key: Int64:= PosKey(pLine, pCol);
    if (Facts <> nil) and Facts.Rows.TryGetValue(Key, pFact) then
      Result:= if Facts.Fresh[Key] then tfsFresh else tfsStale;
    case Result of
      tfsFresh: Inc(GCounts.Used);
      tfsStale: Inc(GCounts.Stale);
    else
      Inc(GCounts.None);
    end;
  finally
    GLock.Leave;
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

function TypedFactCounts: TTypedFactCounts;
begin
  GLock.Enter;
  try
    Result:= GCounts;
  finally
    GLock.Leave;
  end;
end;

procedure TypedFactsReset;
begin
  GLock.Enter;
  try
    GCounts:= Default(TTypedFactCounts);
    GFiles.Clear;
    GHashes.Clear;
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock:= TCriticalSection.Create;
  GFiles:= TObjectDictionary<string, TFileFacts>.Create([doOwnsValues]);
  GHashes:= TDictionary<string, string>.Create;

finalization
  GHashes.Free;
  GFiles.Free;
  GLock.Free;

end.
