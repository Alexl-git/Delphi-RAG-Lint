unit DRagLint.V220.TypedFacts;

{ 2.2 LSPS3 (slice S3 of docs\superpowers\specs\2026-12-22-lsp-typed-rules-design.md): what the typed schema rules read from the
  typefacts sidecar, and where in a unit they ask for it.

  READER: a fact is used only while the site file's hash, the declaration file's hash, the settings hash and the DelphiLSP
  identity still match (spec 3.3); otherwise it is STALE, the rule stays silent at that site and the site is counted. A site
  with no row, or a row that failed, is counted as "without a fact". Nothing here starts DelphiLSP, opens the index for
  writing or changes what the resolve pass writes.

  SITES: the places the typed rules need a fact (spec 3.2 items 2 and 4): a bare FieldByName / FindField inside a `with` body,
  and the receiver of an As<Type> accessor that is a variable (declared or inline) assigned from a FieldByName / FindField. The
  typefacts verb (--sites rules) and the rules call the SAME collector, so a site is asked exactly where it is judged. }

interface

uses
    System.SysUtils
  , TreeSitter
  , DRagLint.LSP.TypeFacts
  ;

type
  /// <summary>How a site's fact stands.</summary>
  /// <remarks>tlFound = a valid answered or null fact; tlStale = a row exists but a hash, the settings or DelphiLSP changed;
  /// tlNone = no row, or the question failed (never cached as valid).</remarks>
  TTypedLookup = (tlFound, tlStale, tlNone);

  /// <summary>The two site classes of the typed schema rules.</summary>
  /// <remarks>tskWithCall: FieldByName / FindField without a receiver inside a `with` body (fact asked at the member name).
  /// tskVarRead: `F.AsXxx` where F is a plain name (fact asked at F).</remarks>
  TTypedSiteKind = (tskWithCall, tskVarRead);

  /// <summary>One place a typed rule needs a fact.</summary>
  /// <remarks>Node values stay valid while the file is held by TAstParseCache.</remarks>
  TTypedSite = record
    /// <summary>The site class.</summary>
    Kind       : TTypedSiteKind;
    /// <summary>1-based line of the identifier the fact is asked at.</summary>
    Line       : Integer;
    /// <summary>1-based column of that identifier.</summary>
    Col        : Integer;
    /// <summary>1-based end column of that identifier.</summary>
    EndCol     : Integer;
    /// <summary>The identifier's text.</summary>
    Name       : string;
    /// <summary>The identifier node the fact is asked at.</summary>
    Node       : TTSNode;
    /// <summary>The accessor read or written (AsInteger); '' when the call is not followed by an accessor.</summary>
    Accessor   : string;
    /// <summary>True when the accessor is assigned to.</summary>
    Written    : Boolean;
    /// <summary>The literal field name of the FieldByName call (tskWithCall) or of the assignment behind the variable (tskVarRead).</summary>
    FieldName  : string;
    /// <summary>The FieldByName / FindField member node of the call that gives the field (for tskVarRead: the one assigned to the variable).</summary>
    Origin     : TTSNode;
    /// <summary>tskWithCall: the open `with` targets as written, outermost first ('?' for a target that is not a plain name).</summary>
    WithTargets: TArray<string>;
    /// <summary>The enclosing routine's node (null outside a routine).</summary>
    Routine    : TTSNode;
  end;

  /// <summary>Facts consulted in this process, for the coverage line.</summary>
  TTypedCounts = record
    /// <summary>Valid facts a rule used.</summary>
    Used   : Integer;
    /// <summary>Stale facts met at a site.</summary>
    Stale  : Integer;
    /// <summary>Sites with no usable fact.</summary>
    Missing: Integer;
  end;

  /// <summary>The valid / stale lookup over one typefacts sidecar.</summary>
  /// <remarks>Thread-safe (one lock). Opens the sidecar read-mostly; creates nothing.</remarks>
  TTypedFacts = class
  strict private
    FStore    : TObject;
    FLock     : TObject;
    FHashes   : TObject;
    FSettHash : string;
    FLspIdent : string;
    FRows     : Integer;
    function HashOf(const pPath: string): string;
  public
    /// <summary>Opens the sidecar and reads what settings and DelphiLSP it was written under.</summary>
    /// <param name="pSidecar">The .typefacts.sqlite file; must exist.</param>
    constructor Create(const pSidecar: string);
    /// <summary>Closes the sidecar.</summary>
    destructor Destroy; override;
    /// <summary>The fact of one site.</summary>
    /// <param name="pPath">Site file.</param>
    /// <param name="pLine">1-based line.</param>
    /// <param name="pCol">1-based column.</param>
    /// <param name="pFact">The valid fact when tlFound.</param>
    /// <returns>tlFound, tlStale or tlNone.</returns>
    function Lookup(const pPath: string; pLine, pCol: Integer; out pFact: TTypeFact): TTypedLookup;
    /// <summary>Rows in the sidecar when it was opened.</summary>
    property Rows: Integer read FRows;
  end;

/// <summary>The sidecar of an index, opened once per process and file state.</summary>
/// <param name="pIndexDb">The index DB path.</param>
/// <returns>nil when the sidecar file is absent or holds no rows (DelphiLSP not run), or while the run's --dl-only is on
/// (DlOnlyActive, read at every call). The process owns the object.</returns>
function TypedFactsFor(const pIndexDb: string): TTypedFacts;

/// <summary>The "settings" object of a .delphilsp.json as text.</summary>
/// <param name="pConfig">The file.</param>
/// <returns>The object's JSON; '' when the file has none.</returns>
function SettingsJsonOf(const pConfig: string): string;

/// <summary>The identity of a DelphiLSP executable as the sidecar stores it.</summary>
/// <param name="pExe">The executable.</param>
/// <returns>name@size@yyyymmddhhnnss of the last write (UTC).</returns>
function LspIdentityOf(const pExe: string): string;

/// <summary>The sites of one unit that need a type fact.</summary>
/// <param name="pFile">The .pas file.</param>
/// <returns>The sites in source order; empty for an unreadable file.</returns>
/// <remarks>Only the shape is judged here: a `with` body call, or a variable assigned from FieldByName / FindField. Whether a
/// dataset or a table stands behind it is the rule's business.</remarks>
function CollectTypedSites(const pFile: string): TArray<TTypedSite>;

/// <summary>Starts a new count (lint-all calls it once).</summary>
procedure ResetTypedCounts;

/// <summary>Counts one lookup result.</summary>
/// <param name="pLook">What Lookup answered.</param>
procedure CountTyped(pLook: TTypedLookup);

/// <summary>Notes that a typed rule judged at least one unit in this run.</summary>
procedure NoteTypedRulesRan;

/// <summary>True when NoteTypedRulesRan was called since ResetTypedCounts.</summary>
/// <returns>Whether the coverage line applies to this run.</returns>
function TypedRulesRan: Boolean;

/// <summary>The counts since ResetTypedCounts.</summary>
/// <returns>Used, stale and missing facts.</returns>
function TypedCounts: TTypedCounts;

/// <summary>Adds the counts of a scan process of lint-all --jobs.</summary>
/// <param name="pCounts">What its TypedCounts answered.</param>
procedure AddTypedCounts(const pCounts: TTypedCounts);

/// <summary>The lint-all coverage line of the typed rules.</summary>
/// <param name="pIndexDb">The index DB of the run.</param>
/// <returns>`typed rules: N facts, S stale, M sites without a fact`, or `typed rules: no facts (DelphiLSP not run)` when the
/// sidecar is absent or empty.</returns>
function TypedCoverageLine(const pIndexDb: string): string;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
    System.Classes
  , System.Generics.Collections
  , System.Generics.Defaults
  , System.IOUtils
  , System.JSON
  , System.StrUtils
  , System.SyncObjs
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.LSP.TypeFactsStore
  , DRagLint.Storage.FileMembership { DlOnlyActive: --dl-only hides the sidecar }
  ;

const
  META_CONFIG = 'config_path';
  META_EXE = 'lsp_exe';
  FIELD_CALLS: array[0..1] of string = ('fieldbyname', 'findfield');
  ACCESSOR_PREFIX = 'as';
  MIN_ACCESSOR_LENGTH = 3;
  KIND_ROUTINE = 'defProc';
  KIND_WITH = 'with';
  KIND_DO = 'kDo';
  KIND_ASSIGN = 'assignment';
  KIND_CALL = 'exprCall';
  KIND_DOT = 'exprDot';
  KIND_IDENT = 'identifier';
  KIND_DEF = 'varAssignDef';
  KIND_ARGS = 'exprArgs';
  NO_TARGET = '?';
  QUOTE = '''';
  MIN_LITERAL = 3;
  SITE_FACTS_LOOKED = 'typed rules: %d facts, %d stale, %d sites without a fact';
  SITE_NO_FACTS = 'typed rules: no facts (DelphiLSP not run)';

var
  GLock  : TCriticalSection;
  GCache : TDictionary<string, TTypedFacts>;
  GStamps: TDictionary<string, string>;
  GCounts: TTypedCounts;
  GRan   : Boolean;

{ ---- settings and identity ------------------------------------------------------------------ }

function SettingsJsonOf(const pConfig: string): string;
var
  Json: TJSONValue;
  Sett: TJSONValue;
begin
  Result:= '';
  Json:= TJSONObject.ParseJSONValue(TSourceFile.ReadAllText(pConfig, TEncoding.UTF8));
  try
    if Json is not TJSONObject then Exit;
    Sett:= TJSONObject(Json).GetValue('settings');
    if Sett is TJSONObject then Result:= Sett.ToJSON;
  finally
    Json.Free;
  end;
end;

function LspIdentityOf(const pExe: string): string;
begin
  Result:= ExtractFileName(pExe) + '@' + IntToStr(TFile.GetSize(pExe)) + '@' +
    FormatDateTime('yyyymmddhhnnss', TFile.GetLastWriteTimeUtc(pExe));
end;

{ ---- reader --------------------------------------------------------------------------------- }

constructor TTypedFacts.Create(const pSidecar: string);
var
  Cfg: string;
  Exe: string;
begin
  inherited Create;
  FLock:= TObject.Create;
  FHashes:= TDictionary<string, string>.Create;
  FStore:= TTypeFactsStore.Create(pSidecar);
  FRows:= TTypeFactsStore(FStore).Count;
  { what the facts must still match; a file that is not here (a build server) cannot be compared and is not held against the facts }
  Cfg:= TTypeFactsStore(FStore).GetMeta(META_CONFIG);
  if (Cfg <> '') and TFile.Exists(Cfg) then FSettHash:= TextHash(SettingsJsonOf(Cfg));
  Exe:= TTypeFactsStore(FStore).GetMeta(META_EXE);
  if (Exe <> '') and TFile.Exists(Exe) then FLspIdent:= LspIdentityOf(Exe);
end;

destructor TTypedFacts.Destroy;
begin
  FStore.Free;
  TDictionary<string, string>(FHashes).Free;
  FLock.Free;
  inherited;
end;

{ Called under FLock. }
function TTypedFacts.HashOf(const pPath: string): string;
begin
  if pPath = '' then Exit('');
  if not TDictionary<string, string>(FHashes).TryGetValue(pPath.ToLower, Result) then
  begin
    Result:= FileContentHash(pPath);
    TDictionary<string, string>(FHashes).Add(pPath.ToLower, Result);
  end;
end;

function TTypedFacts.Lookup(const pPath: string; pLine, pCol: Integer; out pFact: TTypeFact): TTypedLookup;
var
  Same: Boolean;
begin
  TMonitor.Enter(FLock);
  try
    if not TTypeFactsStore(FStore).Find(pPath, pLine, pCol, pFact) then Exit(tlNone);
    if pFact.Outcome = tfoError then Exit(tlNone);
    Same:= (pFact.FileHash = HashOf(pPath)) and ((pFact.DeclPath = '') or (pFact.DeclHash = HashOf(pFact.DeclPath)));
    Same:= Same and ((FSettHash = '') or (pFact.SettingsHash = FSettHash)) and ((FLspIdent = '') or (pFact.LspVersion = FLspIdent));
    Result:= if Same then tlFound else tlStale;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function StampOf(const pFile: string): string;
begin
  Result:= if TFile.Exists(pFile) then Format('%d|%s', [TFile.GetSize(pFile), FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(pFile))]) else '-';
end;

function TypedFactsFor(const pIndexDb: string): TTypedFacts;
var
  Path : string;
  Stamp: string;
  Old  : string;
begin
  Result:= nil;
  if DlOnlyActive then Exit; { 2.4 DLONLY24: --dl-only reads no DelphiLSP data; checked above the cache, so it never sticks }
  Path:= TypeFactsPathFor(pIndexDb);
  if not TFile.Exists(Path) then Exit;
  Stamp:= StampOf(Path) + '|' + StampOf(Path + '-wal');
  GLock.Enter;
  try
    if GCache.TryGetValue(Path.ToLower, Result) and GStamps.TryGetValue(Path.ToLower, Old) and (Old = Stamp) then Exit;
    { a changed sidecar is read again; lint-all never runs beside a typefacts run }
    if GCache.TryGetValue(Path.ToLower, Result) then Result.Free;
    try
      Result:= TTypedFacts.Create(Path);
    except
      on ETypeFactsStore do Result:= nil;
    end;
    if (Result <> nil) and (Result.Rows = 0) then Result:= nil;
    GCache.AddOrSetValue(Path.ToLower, Result);
    GStamps.AddOrSetValue(Path.ToLower, Stamp);
  finally
    GLock.Leave;
  end;
end;

{ ---- counts --------------------------------------------------------------------------------- }

procedure ResetTypedCounts;
begin
  GLock.Enter;
  try
    GCounts:= Default(TTypedCounts);
    GRan:= False;
  finally
    GLock.Leave;
  end;
end;

procedure CountTyped(pLook: TTypedLookup);
begin
  GLock.Enter;
  try
    case pLook of
      tlFound: Inc(GCounts.Used);
      tlStale: Inc(GCounts.Stale);
    else
      Inc(GCounts.Missing);
    end;
  finally
    GLock.Leave;
  end;
end;

procedure NoteTypedRulesRan;
begin
  GLock.Enter;
  try
    GRan:= True;
  finally
    GLock.Leave;
  end;
end;

function TypedRulesRan: Boolean;
begin
  GLock.Enter;
  try
    Result:= GRan;
  finally
    GLock.Leave;
  end;
end;

function TypedCounts: TTypedCounts;
begin
  GLock.Enter;
  try
    Result:= GCounts;
  finally
    GLock.Leave;
  end;
end;

procedure AddTypedCounts(const pCounts: TTypedCounts);
begin
  GLock.Enter;
  try
    Inc(GCounts.Used, pCounts.Used);
    Inc(GCounts.Stale, pCounts.Stale);
    Inc(GCounts.Missing, pCounts.Missing);
  finally
    GLock.Leave;
  end;
end;

function TypedCoverageLine(const pIndexDb: string): string;
var
  C: TTypedCounts;
begin
  if TypedFactsFor(pIndexDb) = nil then Exit(SITE_NO_FACTS);
  C:= TypedCounts;
  Result:= Format(SITE_FACTS_LOOKED, [C.Used, C.Stale, C.Missing]);
end;

{ ---- sites ---------------------------------------------------------------------------------- }

{ Call.AsXxx: the accessor identifier when the call is the left side of a dot. }
function AccessorOf(const pCall: TTSNode; out pAccess: TTSNode): Boolean;
var
  Dot: TTSNode;
begin
  pAccess:= Default(TTSNode);
  Dot:= pCall.Parent;
  Result:= (not Dot.IsNull) and (Dot.NodeType = KIND_DOT) and (Dot.ChildByField('lhs').EndByte = pCall.EndByte) and
    (Dot.ChildByField('rhs').NodeType = KIND_IDENT);
  if Result then pAccess:= Dot.ChildByField('rhs');
end;

{ Two nodes are the same syntax node. }
function SameNode(const pLeft, pRight: TTSNode): Boolean;
begin
  Result:= pLeft = pRight;
end;

type
  TAssign = record
    Name   : string;
    Start  : Cardinal;
    Rhs    : TTSNode;
    Routine: Cardinal;
  end;

  TCollector = class
  strict private
    FFile   : string;
    FSrc    : TBytes;
    FSites  : TList<TTypedSite>;
    FAssigns: TList<TAssign>;
    function Txt(const pNode: TTSNode): string;
    function FieldCall(const pCall: TTSNode; out pMember: TTSNode; out pField: string): Boolean;
    procedure Site(pKind: TTypedSiteKind; const pNode: TTSNode; const pRoutine: TTSNode);
    procedure OnCall(const pNode: TTSNode; const pWith: TArray<string>; const pRoutine: TTSNode);
    procedure OnAssign(const pNode: TTSNode; const pRoutine: TTSNode);
    procedure OnDot(const pNode: TTSNode; const pRoutine: TTSNode);
    procedure OnWith(const pNode: TTSNode; const pWith: TArray<string>; const pRoutine: TTSNode);
    procedure Visit(const pNode: TTSNode; const pWith: TArray<string>; const pRoutine: TTSNode);
  public
    constructor Create(const pFile: string);
    destructor Destroy; override;
    function Run: TArray<TTypedSite>;
  end;

constructor TCollector.Create(const pFile: string);
begin
  inherited Create;
  FFile:= pFile;
  FSites:= TList<TTypedSite>.Create;
  FAssigns:= TList<TAssign>.Create;
end;

destructor TCollector.Destroy;
begin
  FAssigns.Free;
  FSites.Free;
  inherited;
end;

function TCollector.Txt(const pNode: TTSNode): string;
begin
  Result:= '';
  if (not pNode.IsNull) and (Integer(pNode.EndByte) <= Length(FSrc)) then
    Result:= TEncoding.UTF8.GetString(FSrc, Integer(pNode.StartByte), Integer(pNode.EndByte - pNode.StartByte));
end;

{ X.FieldByName('F') / FieldByName('F') / FindField('F'): the member name node and the literal. }
function TCollector.FieldCall(const pCall: TTSNode; out pMember: TTSNode; out pField: string): Boolean;
var
  Entity: TTSNode;
  Args  : TTSNode;
  First : TTSNode;
  Lit   : string;
begin
  Result:= False;
  pField:= '';
  pMember:= Default(TTSNode);
  if pCall.IsNull or (pCall.NodeType <> KIND_CALL) then Exit;
  Entity:= pCall.ChildByField('entity');
  if Entity.IsNull then Entity:= pCall.NamedChild(0);
  if (not Entity.IsNull) and (Entity.NodeType = KIND_DOT) then Entity:= Entity.ChildByField('rhs');
  if Entity.IsNull or (Entity.NodeType <> KIND_IDENT) or not MatchText(Txt(Entity), FIELD_CALLS) then Exit;
  Args:= pCall.ChildByField('args');
  if Args.IsNull and (pCall.NamedChildCount > 1) then Args:= pCall.NamedChild(1);
  if Args.IsNull or (Args.NamedChildCount = 0) then Exit;
  First:= Args.NamedChild(0);
  Lit:= Txt(First);
  { one literal only: 'ID' }
  if (Length(Lit) < MIN_LITERAL) or not Lit.StartsWith(QUOTE) or not Lit.EndsWith(QUOTE) or (Lit.IndexOf(QUOTE, 1) <> Length(Lit) - 1) then Exit;
  pMember:= Entity;
  pField:= Copy(Lit, 2, Length(Lit) - 2);
  Result:= True;
end;

procedure TCollector.Site(pKind: TTypedSiteKind; const pNode: TTSNode; const pRoutine: TTSNode);
var
  S: TTypedSite;
begin
  S:= Default(TTypedSite);
  S.Kind:= pKind;
  S.Node:= pNode;
  S.Name:= Txt(pNode);
  S.Line:= Integer(pNode.StartPoint.Row) + 1;
  S.Col:= TAstParseCache.CharCol(FFile, pNode.StartPoint);
  S.EndCol:= TAstParseCache.CharCol(FFile, pNode.EndPoint);
  S.Routine:= pRoutine;
  FSites.Add(S);
end;

procedure TCollector.OnCall(const pNode: TTSNode; const pWith: TArray<string>; const pRoutine: TTSNode);
var
  Member, Access: TTSNode;
  Field: string;
  S: TTypedSite;
begin
  { a bare call: the entity is the name itself, not Q.FieldByName }
  if (Length(pWith) = 0) or not FieldCall(pNode, Member, Field) or (not SameNode(Member.Parent, pNode)) then Exit;
  Site(tskWithCall, Member, pRoutine);
  S:= FSites.Last;
  S.FieldName:= Field;
  S.Origin:= Member;
  S.WithTargets:= pWith;
  if AccessorOf(pNode, Access) then
  begin
    S.Accessor:= Txt(Access);
    S.Written:= (Access.Parent.Parent.NodeType = KIND_ASSIGN) and (Access.Parent.Parent.ChildByField('lhs') = Access.Parent);
  end;
  FSites[FSites.Count - 1]:= S;
end;

{ F := ...FieldByName('X') and var F := ...FieldByName('X'), kept in source order for OnDot. }
procedure TCollector.OnAssign(const pNode: TTSNode; const pRoutine: TTSNode);
var
  Lhs: TTSNode;
  A  : TAssign;
begin
  Lhs:= pNode.ChildByField('lhs');
  if Lhs.IsNull then Exit;
  if Lhs.NodeType = KIND_DEF then Lhs:= Lhs.NamedChild(1);
  if Lhs.IsNull or (Lhs.NodeType <> KIND_IDENT) then Exit;
  A.Name:= LowerCase(Txt(Lhs));
  A.Start:= pNode.StartByte;
  A.Rhs:= pNode.ChildByField('rhs');
  A.Routine:= if pRoutine.IsNull then 0 else pRoutine.StartByte;
  FAssigns.Add(A);
end;

procedure TCollector.OnDot(const pNode: TTSNode; const pRoutine: TTSNode);
var
  Lhs, Rhs, Member: TTSNode;
  A, Last: TAssign;
  Found: Boolean;
  Field, Name: string;
  S: TTypedSite;
begin
  Lhs:= pNode.ChildByField('lhs');
  Rhs:= pNode.ChildByField('rhs');
  if Lhs.IsNull or Rhs.IsNull or (Lhs.NodeType <> KIND_IDENT) or (Rhs.NodeType <> KIND_IDENT) then Exit;
  Name:= Txt(Rhs);
  if (Length(Name) < MIN_ACCESSOR_LENGTH) or not Name.ToLower.StartsWith(ACCESSOR_PREFIX) or not CharInSet(Name[3], ['A'..'Z']) then Exit;
  { the last assignment to the variable in this routine before the use }
  Found:= False;
  Last:= Default(TAssign);
  for A in FAssigns do
    if (A.Name = LowerCase(Txt(Lhs))) and (A.Start < pNode.StartByte) and
       (A.Routine = (if pRoutine.IsNull then 0 else pRoutine.StartByte)) then
    begin
      Last:= A;
      Found:= True;
    end;
  if (not Found) or not FieldCall(Last.Rhs, Member, Field) then Exit;
  Site(tskVarRead, Lhs, pRoutine);
  S:= FSites.Last;
  S.Accessor:= Name;
  S.Written:= (pNode.Parent.NodeType = KIND_ASSIGN) and (pNode.Parent.ChildByField('lhs') = pNode);
  S.FieldName:= Field;
  S.Origin:= Member;
  FSites[FSites.Count - 1]:= S;
end;

procedure TCollector.OnWith(const pNode: TTSNode; const pWith: TArray<string>; const pRoutine: TTSNode);
var
  Targets: TArray<string>;
  Child  : TTSNode;
  I      : Integer;
  InBody : Boolean;
  Text   : string;
begin
  Targets:= Copy(pWith);
  InBody:= False;
  for I:= 0 to pNode.NamedChildCount - 1 do
  begin
    Child:= pNode.NamedChild(I);
    if Child.NodeType = KIND_DO then
    begin
      InBody:= True;
      Continue;
    end;
    if InBody then
      Visit(Child, Targets, pRoutine)
    else if Child.NodeType <> 'kWith' then
    begin
      Text:= Txt(Child);
      Targets:= Targets + [if Text.Replace('.', '').Replace('_', '').Trim.Length > 0 then Text else NO_TARGET];
      Visit(Child, pWith, pRoutine);
    end;
  end;
end;

procedure TCollector.Visit(const pNode: TTSNode; const pWith: TArray<string>; const pRoutine: TTSNode);
var
  Kind: string;
  I   : Integer;
begin
  Kind:= pNode.NodeType;
  if Kind = KIND_ROUTINE then
  begin
    { a nested routine does not take the with targets over; the walk below sees it as its own routine }
    for I:= 0 to pNode.NamedChildCount - 1 do Visit(pNode.NamedChild(I), nil, pNode);
    Exit;
  end;
  if Kind = KIND_WITH then
  begin
    OnWith(pNode, pWith, pRoutine);
    Exit;
  end;
  if Kind = KIND_ASSIGN then OnAssign(pNode, pRoutine);
  for I:= 0 to pNode.NamedChildCount - 1 do Visit(pNode.NamedChild(I), pWith, pRoutine);
  if Kind = KIND_CALL then OnCall(pNode, pWith, pRoutine)
  else if Kind = KIND_DOT then OnDot(pNode, pRoutine);
end;

function TCollector.Run: TArray<TTypedSite>;
var
  Parsed: TParsedFile;
begin
  Result:= nil;
  Parsed:= TAstParseCache.Get(FFile);
  if Parsed.Tree = nil then Exit;
  FSrc:= Parsed.Src;
  Visit(Parsed.Tree.RootNode, nil, Default(TTSNode));
  FSites.Sort(TComparer<TTypedSite>.Construct(
    function (const A, B: TTypedSite): Integer
    begin
      Result:= if A.Line <> B.Line then A.Line - B.Line else A.Col - B.Col;
    end));
  Result:= FSites.ToArray;
end;

function CollectTypedSites(const pFile: string): TArray<TTypedSite>;
var
  C: TCollector;
begin
  C:= TCollector.Create(pFile);
  try
    Result:= C.Run;
  finally
    C.Free;
  end;
end;

initialization
  GLock:= TCriticalSection.Create;
  GCache:= TDictionary<string, TTypedFacts>.Create;
  GStamps:= TDictionary<string, string>.Create;

finalization
  for var F in GCache.Values do F.Free;
  GStamps.Free;
  GCache.Free;
  GLock.Free;

end.
