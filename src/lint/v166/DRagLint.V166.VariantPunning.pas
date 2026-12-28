unit DRagLint.V166.VariantPunning;

{ Wave v166 (1.66.0-alpha) lane R5 -- rule C14 variant-record-punning (PLAN-RULES-165 row C14,
  COMPETITOR-GAPS G-39, PAL WARN14 "two names for one memory block"). Called only by
  DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the HelpText and registry rows -- see
  the lane report).

  variant-record-punning: a field of a variant part is READ through a receiver after a WRITE through
  the same receiver put another branch of that variant part in place, on at least one path of the
  routine's control-flow graph. The read reinterprets the bytes the write left (type punning): an
  Integer read over a Single, a Pointer read over an Integer (whose upper half is stale on Win64).

  Facts it stands on (no extraction): symbol_extras.variant_path of a record field (1.56 EXT-A1,
  1.63 FOLD-VREC): two fields of one record sit in overlapping branches iff their paths first
  differ at two NUMBER steps; refs of kind member-access with receiver_text and access_mode, the
  write-through ref of a partial write (`V.Pt.X := ..`), and the implicit-Self refs of a record
  method. The order of the accesses comes from the CFG of the routine (DRagLint.Analysis.Cfg),
  built with the index's noreturn oracle so code after a call that never returns is not reached.

  Proof only, silent otherwise:
  * the receiver is a plain name or dotted chain (`N`, `FRec`, `Self.FRec`, `Result`) or the
    implicit Self of a method of the record; a subscript, a call or a cast (`Arr[I]`, `P^`,
    `PRec(@X)`) is never followed;
  * a path stops at any other write through the receiver (any branch), at a whole use of a name of
    the chain (`N := M`, `FillChar(N, ..)`, `N.Clear`, `@N`), at an item inside a `with`, and --
    when the chain does not start at a local, a parameter or Result -- at any call, which may write
    the field through Self or a global;
  * an element access `V.B[I]` (access mode '?') is a write of its branch on the left side of an
    assignment and a read anywhere else;
  * fields of records declared outside the project (TMessage, LARGE_INTEGER, Int64Rec) are not
    known to the project index and are not reported. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id of C14: a variant-part field read through the receiver that last wrote
  /// another branch of the same variant part.</summary>
  RULE_VARIANT_RECORD_PUNNING = 'variant-record-punning';

type
  /// <summary>Checker entry points of v166 lane R5 (variant-record-punning); every method is called
  /// by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas), DRagLint.V166.VariantPunning.GroupHasOverlap (DRagLint.V166.VariantPunning.pas), DRagLint.V166.VariantPunning.TVrpWalk.Scan (DRagLint.V166.VariantPunning.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch, DRagLint.V166.VariantPunning</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV166VariantPunningRules = class
  public
    /// <summary>True when two fields with these storage paths sit in overlapping branches of one
    /// variant part: the paths first differ at a step that is a branch number on both sides.</summary>
    /// <param name="APathA">symbol_extras.variant_path of one field ('/'-joined, outermost first).</param>
    /// <param name="APathB">The same for the other field of the same record.</param>
    /// <returns>False for equal paths (one branch), a prefix (containment) and a first difference at
    /// a name step (disjoint anonymous records); False when either path is empty.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V166.VariantPunning.GroupHasOverlap (DRagLint.V166.VariantPunning.pas), DRagLint.V166.VariantPunning.TVrpWalk.Scan (DRagLint.V166.VariantPunning.pas)</para>
    /// <para>Calls: DRagLint.V166.VariantPunning.IsBranchStep, System.Math.Min/2, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Returns: False</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.VariantPunning.IsBranchStep"/>
    /// <seealso cref="System.Math.Min"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BranchesOverlap(const APathA, APathB: string): Boolean; static;
    /// <summary>Declares variant-record-punning (bug-patterns, warning, OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.BranchesOverlap"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas from the index and its parse tree.</summary>
    /// <param name="ACtx">The file being linted; needs a SQLite project store and the file's id.</param>
    /// <returns>One finding per punning read; nil when none, when the rule is not enabled, without a
    /// project index, or when the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.Config.TLintConfig.IsEnabled, DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V166.VariantPunning.TVrpRun.Check, DRagLint.V166.VariantPunning.TVrpRun.Create, DRagLint.V166.VariantPunning.TVrpRun.Findings, System.SysUtils.SameText/2, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; Run.Findings</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.IsEnabled"/>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TVrpRun.Check"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TVrpRun.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.BranchesOverlap"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.Catalog"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckProject"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.BranchesOverlap"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.Catalog"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.BranchesOverlap"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.Catalog"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckFile"/>
    /// <seealso cref="DRagLint.V166.VariantPunning.TV166VariantPunningRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils
  , System.Math
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Defaults
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , TreeSitter
  , DRagLint.Analysis.Cfg
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Storage.SQLite
  , DRagLint.V156.FACTA.Support
  ;

const
  SEV_WARNING = 'warning';
  CATEGORY = 'bug-patterns';
  KIND_MEMBER = 'member-access';
  KIND_WRITE_THROUGH = 'write-through';
  KIND_WRITE = 'write';
  KIND_CALL = 'call';
  MODE_WRITE = 'write';
  MODE_READ = 'read';
  MODE_READWRITE = 'readwrite';
  MODE_ELEMENT = '?';
  SYMBOL_FIELD = 'field';
  LOCAL_KINDS: array[0..1] of string = ('local_var', 'param');
  RESULT_NAME = 'result';
  SELF_NAME = 'self';
  SELF_DISPLAY = 'Self';
  PATH_SEP = '/';
  CHAIN_SEP = '.';
  ITEM_SHIFT = 32;
  NODE_STATEMENT = 'statement';
  NODE_ASSIGNMENT = 'assignment';
  FIELD_LHS = 'lhs';
  { a receiver the rule follows: a name or a dotted chain of names }
  { An array[1..2] of Byte (a byte-order overlay view of a scalar) }
  BYTE_ARRAY = '^array\s*\[\s*(\d+)\s*\.\.\s*(\d+)\s*\]\s*of\s+(Byte|AnsiChar|ShortInt)$';
  SIZE_2 = 2;
  SIZE_4 = 4;
  SIZE_8 = 8;
  SCALAR2: array[0..3] of string = ('Word', 'SmallInt', 'UInt16', 'Int16');
  SCALAR4: array[0..8] of string = ('Integer', 'Cardinal', 'LongInt', 'LongWord', 'Single', 'DWORD', 'UInt32', 'Int32', 'Float32');
  SCALAR8: array[0..6] of string = ('Int64', 'UInt64', 'Double', 'Currency', 'Comp', 'TDateTime', 'Float64');
  PLAIN_CHAIN = '^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*)*$';
  CANDIDATE_SQL = 'SELECT r.kind, r.start_line, r.start_col, r.receiver_text, r.access_mode, r.enclosing_symbol_id, ' +
    's.parent_id, x.variant_path, r.name_text, s.signature FROM refs r JOIN symbol_extras x ON x.symbol_id = r.symbol_id ' +
    'AND x.variant_path IS NOT NULL AND x.variant_path <> '''' JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.file_id = :f AND r.enclosing_symbol_id IS NOT NULL';
  ROUTINE_SQL = 'SELECT r.kind, r.start_line, r.start_col, r.name_text, r.receiver_text, s.kind, s.parent_id ' +
    'FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.file_id = :f AND r.enclosing_symbol_id = :e';
  MSG_PUN = 'Field "%s" of variant record "%s" is read through "%s" after "%s" (line %d) wrote another branch of ' +
    'the same variant part: the branches share storage, so this read reinterprets the bytes written (type punning)';

type
  TVrpKind = (vkRead, vkWrite, vkReadWrite, vkKill);

  { One access the analysis orders: a variant-field read or write through the receiver, or a kill. }
  TVrpEvent = record
    Line, Col: Integer;
    Kind     : TVrpKind;
    Path     : string;
    Field    : string;
    { access mode '?': an element access V.B[I] -- a write on the left of an assignment, else a read }
    Element  : Boolean;
    { declared type text of the field: the byte-order overlay test reads it }
    Sig      : string;
  end;

  { One row of CANDIDATE_SQL. }
  TVrpRow = record
    Kind, Receiver, Mode, Path, Field, Sig: string;
    Line, Col: Integer;
    Enclosing, Parent: Int64;
  end;

  { A ref of the routine as ROUTINE_SQL returns it (names and receiver in lower case). }
  TVrpRef = record
    Kind, Name, Receiver, SymbolKind: string;
    Line, Col: Integer;
    ParentId : Int64;
  end;

  { Where a write sits on the CFG: one copy of its item. }
  TVrpStart = record
    Write, Block, Item: Integer;
  end;

  { One candidate: the accesses of one routine through one receiver to one record's variant part.
    Events is owned by the run that made the group (TVrpRun.Destroy frees it). }
  TVrpGroup = record
    Enclosing: Int64;
    Receiver : string;
    Display  : string;
    RecordId : Int64;
    Events   : TList<TVrpEvent>;
  end;

  { One run over one file. }
  TVrpRun = class
  strict private
    FCtx     : TV151FileCtx;
    FStore   : TSQLiteSymbolStore;
    FSrc     : TBytes;
    FRoot    : TTSNode;
    FProcs   : TArray<TTSNode>;
    FFacts   : TNoReturnFacts;
    FGroups  : TDictionary<string, TVrpGroup>;
    FFindings: TList<TLintFinding>;
    FChain   : TRegEx;
    procedure ReadCandidates;
    class procedure AddKills(const AGroup: TVrpGroup; const ARefs: TArray<TVrpRef>); static;
    procedure Analyse(const AGroup: TVrpGroup);
    procedure Emit(const AGroup: TVrpGroup; const ARead, AWrite: TVrpEvent);
  public
    constructor Create(const ACtx: TV151FileCtx; AStore: TSQLiteSymbolStore; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    procedure Check;
    function Findings: TArray<TLintFinding>;
  end;

  { The events of one group placed on the CFG: a statement emitted more than once (a finally body
    per way out of its try) holds its events at every copy. }
  TVrpWalk = class
  strict private
    FCfg   : TCfg;
    FEvents: TArray<TVrpEvent>;
    FAt    : TObjectDictionary<Int64, TList<Integer>>;
    FWrites: TList<TVrpStart>;
    FHit   : TDictionary<Integer, Integer>;
    function Scan(ABlock, AFrom, AWrite: Integer): Boolean;
  public
    constructor Create(ACfg: TCfg; const AEvents: TArray<TVrpEvent>);
    destructor Destroy; override;
    procedure Place(const APath: string);
    procedure Run;
    property Hit: TDictionary<Integer, Integer> read FHit;
  end;

function IsBranchStep(const AStep: string): Boolean;
var
  Value: Integer;
begin
  Result:= TryStrToInt(AStep, Value);
end;

{ Byte count of an `array[a..b] of Byte` type text, 0 when AText is not one. }
function ByteArrayLength(const AText: string): Int64;
var
  M: TMatch;
begin
  M:= TRegEx.Match(AText, BYTE_ARRAY, [roIgnoreCase]);
  Result:= if M.Success then Int64(StrToIntDef(M.Groups[2].Value, 0)) - StrToIntDef(M.Groups[1].Value, 0) + 1 else 0;
end;

{ Storage size of a scalar type text, 0 when it is not a known scalar. }
function ScalarSize(const AText: string): Integer;
begin
  Result:= 0;
  if MatchText(AText, SCALAR2) then Result:= SIZE_2
  else if MatchText(AText, SCALAR4) then Result:= SIZE_4
  else if MatchText(AText, SCALAR8) then Result:= SIZE_8;
end;

{ The deliberate byte-order idiom: one field is a byte array, the other a scalar of exactly that many bytes
  (TWordBytes / TDoubleBytes). Reading the scalar after the bytes were written is the point of the overlay. }
function IsByteOverlay(const A, B: TVrpEvent): Boolean;
begin
  Result:= ((ByteArrayLength(A.Sig) > 0) and (ByteArrayLength(A.Sig) = ScalarSize(B.Sig))) or
    ((ByteArrayLength(B.Sig) > 0) and (ByteArrayLength(B.Sig) = ScalarSize(A.Sig)));
end;

{ Two events touch overlapping branches and the overlap is not the byte-order idiom. }
function Overlays(const A, B: TVrpEvent): Boolean;
begin
  Result:= TV166VariantPunningRules.BranchesOverlap(A.Path, B.Path) and not IsByteOverlay(A, B);
end;
function SpotKey(ABlock, AItem: Integer): Int64;
begin
  Result:= (Int64(ABlock) shl ITEM_SHIFT) or AItem;
end;

{ The receiver occupies the columns before the member on the same line: `N.S` at col C has N at C-2. }
function InSpan(const ARef: TVrpRef; ALine, AMemberCol, AReceiverLen: Integer): Boolean;
begin
  Result:= (ARef.Line = ALine) and (ARef.Col >= AMemberCol - AReceiverLen - 1) and (ARef.Col < AMemberCol);
end;

{ Line/column ALine:ACol lies in [ASL:ASC, AEL:AEC) -- 1-based lines, character columns. }
function SpanHolds(ALine, ACol, ASL, ASC, AEL, AEC: Integer): Boolean;
var
  AtOrAfterStart, BeforeEnd: Boolean;
begin
  AtOrAfterStart:= (ALine > ASL) or ((ALine = ASL) and (ACol >= ASC));
  BeforeEnd     := (ALine < AEL) or ((ALine = AEL) and (ACol < AEC));
  Result:= AtOrAfterStart and BeforeEnd;
end;

{ The event sits in the left side of the assignment ANode (a CFG item, maybe a statement wrapper). }
function OnLeftSide(const ANode: TTSNode; const AEvent: TVrpEvent; const APath: string): Boolean;
var
  Node, Lhs: TTSNode;
begin
  Node:= ANode;
  if (Node.NodeType = NODE_STATEMENT) and (Node.NamedChildCount > 0) then Node:= Node.NamedChild(0);
  if Node.NodeType <> NODE_ASSIGNMENT then Exit(False);
  Lhs:= Node.ChildByField(FIELD_LHS);
  if Lhs.IsNull then Exit(False);
  Result:= SpanHolds(AEvent.Line, AEvent.Col, Integer(Lhs.StartPoint.Row) + 1, TAstParseCache.CharCol(APath, Lhs.StartPoint),
    Integer(Lhs.EndPoint.Row) + 1, TAstParseCache.CharCol(APath, Lhs.EndPoint));
end;

function KillAt(ALine, ACol: Integer): TVrpEvent;
begin
  Result:= Default(TVrpEvent);
  Result.Line:= ALine;
  Result.Col := ACol;
  Result.Kind:= vkKill;
end;

{ Every variant-field access of the file (CANDIDATE_SQL). }
function ReadCandidateRows(AStore: TSQLiteSymbolStore; AFileId: Int64): TArray<TVrpRow>;
var
  Query: TFDQuery;
  List : TList<TVrpRow>;
  Row  : TVrpRow;
begin
  List := TList<TVrpRow>.Create;
  Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= AStore.GetConnection;
    Query.SQL.Text  := CANDIDATE_SQL;
    Query.ParamByName('f').AsLargeInt:= AFileId;
    Query.Open;
    while not Query.Eof do
    begin
      Row:= Default(TVrpRow);
      Row.Kind     := Query.Fields[0].AsString;
      Row.Line     := Query.Fields[1].AsInteger;
      Row.Col      := Query.Fields[2].AsInteger;
      Row.Receiver := Query.Fields[3].AsString;
      Row.Mode     := Query.Fields[4].AsString;
      Row.Enclosing:= Query.Fields[5].AsLargeInt;
      Row.Parent   := Query.Fields[6].AsLargeInt;
      Row.Path     := Query.Fields[7].AsString;
      Row.Field    := Query.Fields[8].AsString;
      Row.Sig      := Query.Fields[9].AsString;
      List.Add(Row);
      Query.Next;
    end;
    Result:= List.ToArray;
  finally
    Query.Free;
    List.Free;
  end;
end;

{ Every ref of one routine of the file (ROUTINE_SQL), names and receivers in lower case. }
function ReadRoutineRefs(AStore: TSQLiteSymbolStore; AFileId, AEnclosing: Int64): TArray<TVrpRef>;
var
  Query: TFDQuery;
  List : TList<TVrpRef>;
  Ref  : TVrpRef;
begin
  List := TList<TVrpRef>.Create;
  Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= AStore.GetConnection;
    Query.SQL.Text  := ROUTINE_SQL;
    Query.ParamByName('f').AsLargeInt:= AFileId;
    Query.ParamByName('e').AsLargeInt:= AEnclosing;
    Query.Open;
    while not Query.Eof do
    begin
      Ref:= Default(TVrpRef);
      Ref.Kind      := Query.Fields[0].AsString;
      Ref.Line      := Query.Fields[1].AsInteger;
      Ref.Col       := Query.Fields[2].AsInteger;
      Ref.Name      := LowerCase(Query.Fields[3].AsString);
      Ref.Receiver  := LowerCase(Query.Fields[4].AsString);
      Ref.SymbolKind:= Query.Fields[5].AsString;
      Ref.ParentId  := Query.Fields[6].AsLargeInt;
      List.Add(Ref);
      Query.Next;
    end;
    Result:= List.ToArray;
  finally
    Query.Free;
    List.Free;
  end;
end;

{ The group holds a write and a read of overlapping branches (in any order). }
function GroupHasOverlap(const AGroup: TVrpGroup): Boolean;
var
  W, R: TVrpEvent;
begin
  Result:= False;
  for W in AGroup.Events do
    if W.Kind in [vkWrite, vkReadWrite] then
      for R in AGroup.Events do
        if (R.Kind in [vkRead, vkReadWrite]) and Overlays(W, R) then Exit(True);
end;

{ The innermost routine body of AProcs that holds ALine. }
function InnermostProc(const AProcs: TArray<TTSNode>; ALine: Integer; out AProc: TTSNode): Boolean;
var
  Proc: TTSNode;
  Size: Cardinal;
begin
  Result:= False;
  AProc := Default(TTSNode);
  Size  := High(Cardinal);
  for Proc in AProcs do
    if (Integer(Proc.StartPoint.Row) + 1 <= ALine) and (Integer(Proc.EndPoint.Row) + 1 >= ALine) and
       (Proc.EndByte - Proc.StartByte < Size) then
    begin
      AProc := Proc;
      Size  := Proc.EndByte - Proc.StartByte;
      Result:= True;
    end;
end;

{ TVrpWalk }

constructor TVrpWalk.Create(ACfg: TCfg; const AEvents: TArray<TVrpEvent>);
begin
  inherited Create;
  FCfg   := ACfg;
  FEvents:= AEvents;
  FAt    := TObjectDictionary<Int64, TList<Integer>>.Create([doOwnsValues]);
  FWrites:= TList<TVrpStart>.Create;
  FHit   := TDictionary<Integer, Integer>.Create;
end;

destructor TVrpWalk.Destroy;
begin
  FHit.Free;
  FWrites.Free;
  FAt.Free;
  inherited;
end;

{ Puts every event on each CFG item whose source range holds it; an event inside a `with` item
  becomes a kill (a with aliases the fields). Writes remember where they are, once per copy. }
procedure TVrpWalk.Place(const APath: string);
var
  B, I, E, SL, SC, EL, EC: Integer;
  Item : TCfgItem;
  Spot : TList<Integer>;
  Start: TVrpStart;
begin
  for B:= 0 to FCfg.Blocks.Count - 1 do
    for I:= 0 to FCfg.Blocks[B].Items.Count - 1 do
    begin
      Item:= FCfg.Blocks[B].Items[I];
      SL:= Integer(Item.Node.StartPoint.Row) + 1;
      SC:= TAstParseCache.CharCol(APath, Item.Node.StartPoint);
      EL:= Integer(Item.Node.EndPoint.Row) + 1;
      EC:= TAstParseCache.CharCol(APath, Item.Node.EndPoint);
      Spot:= nil;
      for E:= 0 to High(FEvents) do
        if SpanHolds(FEvents[E].Line, FEvents[E].Col, SL, SC, EL, EC) then
        begin
          if FEvents[E].Element then
          begin
            FEvents[E].Kind   := if OnLeftSide(Item.Node, FEvents[E], APath) then vkWrite else vkRead;
            FEvents[E].Element:= False;
          end;
          if Item.Opaque then FEvents[E].Kind:= vkKill;
          if Spot = nil then
          begin
            Spot:= TList<Integer>.Create;
            FAt.Add(SpotKey(B, I), Spot);
          end;
          Spot.Add(E);
          if FEvents[E].Kind in [vkWrite, vkReadWrite] then
          begin
            Start.Write:= E;
            Start.Block:= B;
            Start.Item := I;
            FWrites.Add(Start);
          end;
        end;
    end;
end;

{ Items AFrom..end of block ABlock for the write AWrite: records each overlapping read reached;
  True when a kill or a write ends the path. Within one item the reads and kills come in source
  order and the item's own write last (the right side of an assignment is read first). }
function TVrpWalk.Scan(ABlock, AFrom, AWrite: Integer): Boolean;
var
  It, E: Integer;
  Spot: TList<Integer>;
  Writes: Boolean;
begin
  if (AWrite < 0) or (AWrite > High(FEvents)) then Exit(True);
  Result:= False;
  for It:= AFrom to FCfg.Blocks[ABlock].Items.Count - 1 do
  begin
    if not FAt.TryGetValue(SpotKey(ABlock, It), Spot) then Continue;
    Writes:= False;
    for E in Spot do
    begin
      if (E < 0) or (E > High(FEvents)) then Continue;
      case FEvents[E].Kind of
        vkKill: Exit(True);
        vkWrite: Writes:= True;
      else
        begin
          if Overlays(FEvents[AWrite], FEvents[E]) and not FHit.ContainsKey(E) then
            FHit.Add(E, AWrite);
          Writes:= Writes or (FEvents[E].Kind = vkReadWrite);
        end;
      end;
    end;
    if Writes then Exit(True);
  end;
end;

{ From every copy of every write: forward over the CFG until a kill or a write ends the path. }
procedure TVrpWalk.Run;
var
  Start: TVrpStart;
  Next, Head: Integer;
  Queue: TList<Integer>;
  Seen : TDictionary<Integer, Boolean>;
begin
  Queue:= TList<Integer>.Create;
  Seen := TDictionary<Integer, Boolean>.Create;
  try
    for Start in FWrites do
    begin
      if Scan(Start.Block, Start.Item + 1, Start.Write) then Continue;
      Queue.Clear;
      Seen.Clear;
      Queue.AddRange(FCfg.Blocks[Start.Block].Succ);
      Head:= 0;
      while Head < Queue.Count do
      begin
        Next:= Queue[Head];
        Inc(Head);
        if (Next = FCfg.ExitIdx) or Seen.ContainsKey(Next) then Continue;
        Seen.Add(Next, True);
        if not Scan(Next, 0, Start.Write) then Queue.AddRange(FCfg.Blocks[Next].Succ);
      end;
    end;
  finally
    Seen.Free;
    Queue.Free;
  end;
end;

{ TVrpRun }

constructor TVrpRun.Create(const ACtx: TV151FileCtx; AStore: TSQLiteSymbolStore; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FCtx     := ACtx;
  FStore   := AStore;
  FSrc     := ASrc;
  FRoot    := ARoot;
  FGroups  := TDictionary<string, TVrpGroup>.Create;
  FFindings:= TList<TLintFinding>.Create;
  FChain   := TRegEx.Create(PLAIN_CHAIN);
end;

destructor TVrpRun.Destroy;
var
  Group: TVrpGroup;
begin
  FFacts.Free;
  FFindings.Free;
  for Group in FGroups.Values do
    Group.Events.Free;
  FGroups.Free;
  inherited;
end;

function TVrpRun.Findings: TArray<TLintFinding>;
begin
  Result:= FFindings.ToArray;
end;

{ Every variant-field access of the file, grouped by routine, receiver and record. A member access
  with a write-through ref at the same place is a partial write (`V.Pt.X := ..`). }
procedure TVrpRun.ReadCandidates;
var
  Rows    : TArray<TVrpRow>;
  Row     : TVrpRow;
  Partial : TDictionary<string, Boolean>;
  Event   : TVrpEvent;
  Group   : TVrpGroup;
  Key     : string;
  Method  : TSymbol;
begin
  Rows   := ReadCandidateRows(FStore, FCtx.FileId);
  Partial:= TDictionary<string, Boolean>.Create;
  try
    for Row in Rows do
      if Row.Kind = KIND_WRITE_THROUGH then
        Partial.AddOrSetValue(Format('%d:%d:%s', [Row.Line, Row.Col, LowerCase(Row.Receiver)]), True);
    for Row in Rows do
    begin
      Event      := Default(TVrpEvent);
      Event.Line := Row.Line;
      Event.Col  := Row.Col;
      Event.Path := Row.Path;
      Event.Field:= Row.Field;
      Event.Sig  := Row.Sig;
      if Row.Kind = KIND_MEMBER then
      begin
        if not FChain.IsMatch(Row.Receiver) then Continue;
        if Partial.ContainsKey(Format('%d:%d:%s', [Row.Line, Row.Col, LowerCase(Row.Receiver)])) then Event.Kind:= vkWrite
        else if Row.Mode = MODE_WRITE then Event.Kind:= vkWrite
        else if Row.Mode = MODE_ELEMENT then
        begin
          Event.Kind   := vkReadWrite;
          Event.Element:= True;
        end
        else if Row.Mode = MODE_READWRITE then Event.Kind:= vkReadWrite
        else if Row.Mode = MODE_READ then Event.Kind:= vkRead
        else Event.Kind:= vkKill;
      end
      else if (Row.Kind <> KIND_WRITE_THROUGH) and (Row.Receiver = '') then
      begin
        { the implicit Self of a method of the record itself }
        Method:= FCtx.Store.GetSymbolById(Row.Enclosing);
        if (Method.Id <= 0) or (Method.ParentId <> Row.Parent) then Continue;
        Event.Kind:= if (Row.Kind = KIND_WRITE) or (Row.Mode = MODE_WRITE) then vkWrite else vkRead;
      end
      else Continue;
      Key:= Format('%d|%s|%d', [Row.Enclosing, LowerCase(Row.Receiver), Row.Parent]);
      if not FGroups.TryGetValue(Key, Group) then
      begin
        Group          := Default(TVrpGroup);
        Group.Enclosing:= Row.Enclosing;
        Group.Receiver := LowerCase(Row.Receiver);
        Group.Display  := if Row.Receiver = '' then SELF_DISPLAY else Row.Receiver;
        Group.RecordId := Row.Parent;
        Group.Events   := TList<TVrpEvent>.Create;
        FGroups.Add(Key, Group);
      end;
      Group.Events.Add(Event);
    end;
  finally
    Partial.Free;
  end;
end;

{ Kills: a whole use of a name of the chain outside every field access through the receiver, and --
  for a chain that does not start at a local, a parameter or Result -- every call of the routine. }
class procedure TVrpRun.AddKills(const AGroup: TVrpGroup; const ARefs: TArray<TVrpRef>);
var
  Names: TArray<string>;
  Ref, Member: TVrpRef;
  Local, Covered: Boolean;
begin
  Names:= AGroup.Receiver.Split([CHAIN_SEP]);
  if AGroup.Receiver = '' then Names:= [SELF_NAME];
  Local:= Names[0] = RESULT_NAME;
  if (not Local) and (AGroup.Receiver <> '') then
    for Ref in ARefs do
      if (Ref.Name = Names[0]) and (Ref.Receiver = '') and MatchStr(Ref.SymbolKind, LOCAL_KINDS) and
         (Ref.ParentId = AGroup.Enclosing) then
      begin
        Local:= True;
        Break;
      end;
  for Ref in ARefs do
  begin
    if (not Local) and (Ref.Kind = KIND_CALL) then
    begin
      AGroup.Events.Add(KillAt(Ref.Line, Ref.Col));
      Continue;
    end;
    if (Ref.Kind = KIND_MEMBER) or not MatchStr(Ref.Name, Names) then Continue;
    Covered:= False;
    for Member in ARefs do
      if (Member.Kind = KIND_MEMBER) and (Member.Receiver = AGroup.Receiver) and (Member.SymbolKind = SYMBOL_FIELD) and
         InSpan(Ref, Member.Line, Member.Col, Length(AGroup.Receiver)) then
      begin
        Covered:= True;
        Break;
      end;
    if not Covered then AGroup.Events.Add(KillAt(Ref.Line, Ref.Col));
  end;
end;

procedure TVrpRun.Analyse(const AGroup: TVrpGroup);
var
  Proc  : TTSNode;
  Cfg   : TCfg;
  Walk  : TVrpWalk;
  Events: TArray<TVrpEvent>;
  E, W  : Integer;
begin
  AGroup.Events.Sort(TComparer<TVrpEvent>.Construct(
    function(const A, B: TVrpEvent): Integer
    begin
      Result:= if A.Line <> B.Line then A.Line - B.Line else A.Col - B.Col;
    end));
  Events:= AGroup.Events.ToArray;
  if not InnermostProc(FProcs, Events[0].Line, Proc) then Exit;
  if FFacts = nil then FFacts:= TNoReturnFacts.Create(FCtx.Store, FCtx.LibStore, FCtx.FileId, FCtx.Path, FSrc);
  Cfg:= TCfgBuilder.Build(Proc, FSrc, True, FFacts.Oracle());
  try
    if Cfg.Skipped then Exit;
    Walk:= TVrpWalk.Create(Cfg, Events);
    try
      Walk.Place(FCtx.Path);
      Walk.Run;
      for E:= 0 to High(Events) do
        if Walk.Hit.TryGetValue(E, W) then Emit(AGroup, Events[E], Events[W]);
    finally
      Walk.Free;
    end;
  finally
    Cfg.Free;
  end;
end;

procedure TVrpRun.Emit(const AGroup: TVrpGroup; const ARead, AWrite: TVrpEvent);
var
  Finding: TLintFinding;
begin
  Finding:= Default(TLintFinding);
  Finding.RuleId    := RULE_VARIANT_RECORD_PUNNING;
  Finding.Severity  := SEV_WARNING;
  Finding.Message   := Format(MSG_PUN, [ARead.Field, FCtx.Store.GetSymbolById(AGroup.RecordId).Name, AGroup.Display,
    AWrite.Field, AWrite.Line]);
  Finding.FilePath  := FCtx.Path;
  Finding.StartLine := ARead.Line;
  Finding.StartCol  := ARead.Col;
  Finding.EndLine   := ARead.Line;
  Finding.EndCol    := ARead.Col + Length(ARead.Field);
  Finding.SymbolName:= ARead.Field;
  FFindings.Add(Finding);
end;

procedure TVrpRun.Check;
var
  Group: TVrpGroup;
  Cache: TDictionary<Int64, TArray<TVrpRef>>;
  Refs : TArray<TVrpRef>;
begin
  ReadCandidates;
  if FGroups.Count = 0 then Exit;
  FProcs:= CfgFindProcs(FRoot);
  Cache := TDictionary<Int64, TArray<TVrpRef>>.Create;
  try
    for Group in FGroups.Values do
    begin
      if not GroupHasOverlap(Group) then Continue;
      if not Cache.TryGetValue(Group.Enclosing, Refs) then
      begin
        Refs:= ReadRoutineRefs(FStore, FCtx.FileId, Group.Enclosing);
        Cache.Add(Group.Enclosing, Refs);
      end;
      AddKills(Group, Refs);
      Analyse(Group);
    end;
  finally
    Cache.Free;
  end;
end;

{ TV166VariantPunningRules }

class function TV166VariantPunningRules.BranchesOverlap(const APathA, APathB: string): Boolean;
var
  A, B: TArray<string>;
  I: Integer;
begin
  Result:= False;
  if (APathA = '') or (APathB = '') then Exit;
  A:= APathA.Split([PATH_SEP]);
  B:= APathB.Split([PATH_SEP]);
  for I:= 0 to Min(High(A), High(B)) do
    if not SameText(A[I], B[I]) then Exit(IsBranchStep(A[I]) and IsBranchStep(B[I]));
end;

class procedure TV166VariantPunningRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_VARIANT_RECORD_PUNNING, CATEGORY, SEV_WARNING, 'A field of a variant record read through ' +
    'the variable, field or Self that last wrote ANOTHER branch of the same variant part (on some path of the ' +
    'routine): the branches share storage, so the read reinterprets the bytes written -- type punning; needs the ' +
    'index (variant_path, 1.63)', False));
end;

class function TV166VariantPunningRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  Parsed: TParsedFile;
  Run   : TVrpRun;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, RULE_VARIANT_RECORD_PUNNING) or ACtx.Cfg.IsEnabled(RULE_VARIANT_RECORD_PUNNING))
     and ACtx.Wants(RULE_VARIANT_RECORD_PUNNING)) then Exit;
  if (ACtx.Store is not TSQLiteSymbolStore) or (ACtx.FileId <= 0) then Exit;
  Parsed:= TAstParseCache.Get(ACtx.Path);
  if (Parsed.Tree = nil) or (Parsed.Src = nil) then Exit;
  Run:= TVrpRun.Create(ACtx, ACtx.Store as TSQLiteSymbolStore, Parsed.Src, Parsed.Tree.RootNode);
  try
    Run.Check;
    Result:= Run.Findings;
  finally
    Run.Free;
  end;
end;

class function TV166VariantPunningRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@63dd -- REVIEWED 2026-12-04 v166 R5: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV166VariantPunningRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@97bb -- REVIEWED 2026-12-04 v166 R5: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV166VariantPunningRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@3579 -- REVIEWED 2026-12-04 v166 R5: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
