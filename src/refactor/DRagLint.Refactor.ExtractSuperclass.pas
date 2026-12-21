unit DRagLint.Refactor.ExtractSuperclass;

// ---------------------------------------------------------------------------
// extract-superclass, first slice (2.1 wave, refactoring track): the PLAN only. Nothing here writes a file; the verb,
// the compile gate and --apply come in the next slice (F18), a base class in another unit in 2.2.
//
// A new class TBase is inserted between TFoo and TFoo's ancestor, in TFoo's own unit and type block, right in front
// of TFoo. The chosen members (fields, methods, properties) move up with their visibility; a method's implementation
// stays where it is and only its class qualifier changes (TFoo.Bar -> TBase.Bar). TFoo's heritage names TBase.
// Anything the index cannot prove is REFUSED with a named reason (TExtractSuperclassRefusal); the planner never
// guesses.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Refactor.TextEdit;

type
  /// <summary>Why a plan was refused; xsrNone = planned.</summary>
  /// <remarks>
  /// Each value has a stable code (ExtractSuperclassRefusalCode) that a verb prints and a test asserts.
  /// xsrBadRequest: the request is invalid (no member, a member the class does not declare, a base name that is not
  /// an identifier). xsrNoTarget / xsrAmbiguousTarget: no class, or several of that name. xsrStaleFile: the class's
  /// file changed since it was indexed. xsrNameTaken: the base name already names a symbol of the index.
  /// xsrGenericClass: the class has type parameters. xsrNestedClass: the class is declared inside another type.
  /// xsrFormStreaming: a pulled member is published (explicitly, or by default visibility) in a unit with a .dfm:
  /// the form reader binds it by name. xsrReadsStayingMember: a pulled member reads, writes or calls a member that
  /// stays (it would not compile in TBase); the reason names both. xsrPrivateUsedByStaying: a pulled private or strict
  /// private member is used by a member that stays (needs a visibility change). xsrInterfaceSplit: the methods that
  /// implement one interface of the class would split between TBase and TFoo, or an interface of the class is not in
  /// the index. xsrNamesOwnScope: a pulled declaration names the class itself or a type or constant declared inside
  /// it (not yet declared in front of the class). xsrUnparsedShape: a source shape the planner cannot rewrite with
  /// certainty (a directive inside the class, a member sharing a line with one that stays, an attribute line, a var
  /// block member, an implementation in another file, a class helper, an ancestor that may be an interface).
  /// </remarks>
  TExtractSuperclassRefusal = (xsrNone, xsrBadRequest, xsrNoTarget, xsrAmbiguousTarget, xsrStaleFile, xsrNameTaken,
    xsrGenericClass, xsrNestedClass, xsrFormStreaming, xsrReadsStayingMember, xsrPrivateUsedByStaying,
    xsrInterfaceSplit, xsrNamesOwnScope, xsrUnparsedShape);

  /// <summary>One extract-superclass request.</summary>
  /// <remarks>Default(TExtractSuperclassRequest) plus the three fields is a complete request.</remarks>
  TExtractSuperclassRequest = record
    /// <summary>The class: its qualified name (unit.TFoo) or its bare name when that is unique in the index.</summary>
    ClassName: string;
    /// <summary>The new base class's name, e.g. 'TFooBase'.</summary>
    BaseName: string;
    /// <summary>The members to pull up, by name (case-insensitive); a name pulls every overload.</summary>
    Members: TArray<string>;
  end;

  /// <summary>The result of PlanExtractSuperclass: the edits, or the refusal.</summary>
  /// <remarks>When Refusal is not xsrNone, Edits is empty and Reason names the blocker. All edits lie in the class's
  /// file, carry a guard (ExpectText or ExpectLine) and share one AtomGroup, so an applier writes all of them or
  /// none.</remarks>
  TExtractSuperclassPlan = record
    /// <summary>The class's qualified name once found; the request's ClassName before that.</summary>
    Target: string;
    /// <summary>The request's BaseName.</summary>
    BaseName: string;
    /// <summary>TBase's ancestor as written in the plan ('' = TBase = class).</summary>
    Ancestor: string;
    /// <summary>xsrNone = planned.</summary>
    Refusal: TExtractSuperclassRefusal;
    /// <summary>Why it was refused; '' when planned.</summary>
    Reason: string;
    /// <summary>The pulled members' names in declaration order (an overload set once).</summary>
    Pulled: TArray<string>;
    /// <summary>The edits, sorted by line and column.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>True when the plan was refused.</summary>
    /// <returns>Refusal &lt;&gt; xsrNone.</returns>
    function Refused: Boolean;
  end;

/// <summary>Plans one extract-superclass: reads the index and the class's source file, writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with xsrNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan, or a refusal with its reason.</returns>
/// <remarks>The plan is: insert TBase (header, the pulled declaration lines grouped by visibility, end) on the lines
/// in front of the class; delete the pulled declaration lines from the class; rename the class qualifier of every
/// pulled method's implementation header; make the class's heritage name TBase (TBase inherits the class's former
/// ancestor). Directives (virtual, override, ...) move with the declaration text unchanged. Default-visibility
/// members go first in TBase, with no visibility keyword, so they keep the visibility the ancestor's $M state gives
/// them. Comments in front of a pulled member stay behind. Not thread-safe per store connection.</remarks>
function PlanExtractSuperclass(const pStore: ISymbolStore; const pRequest: TExtractSuperclassRequest): TExtractSuperclassPlan;

/// <summary>The stable code of a refusal, e.g. 'reads-staying-member'.</summary>
/// <param name="pRefusal">The refusal.</param>
/// <returns>The code; 'none' for xsrNone.</returns>
function ExtractSuperclassRefusalCode(pRefusal: TExtractSuperclassRefusal): string;

/// <summary>A deterministic text form of a plan, for golden tests and the plan print.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>CRLF-separated lines; the file is named without its folder, so two runs on two copies compare
/// byte-equal.</returns>
function RenderExtractSuperclassPlan(const pPlan: TExtractSuperclassPlan): string;

implementation

uses
  System.SysUtils, System.Classes, System.StrUtils, System.Math, System.IOUtils, System.RegularExpressions, System.Variants,
  System.Generics.Collections, System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Refactor.RedundantCast, DRagLint.Storage.SQLite;

const
  CCrLf            = #13#10;
  CHeaderScanChars = 4000;   // how far past its first line an implementation header's qualified name may lie
  CGroupPrefix     = 'extract-superclass:';
  CRoutineKinds: array[0..4] of string = ('method', 'function', 'procedure', 'constructor', 'destructor');
  CFormExts: array[0..1] of string = ('.dfm', '.fmx');

type
  /// <summary>One member of the class, as the index has it.</summary>
  TXsMember = record
    Id: Int64;
    Kind: string;
    Name: string;
    Visibility: string;     // the modifiers column: private, strict private, protected, public, published
    VisExplicit: Boolean;   // False = declared before any visibility keyword (default visibility)
    Directives: string;
    StartLine, StartCol, EndLine, EndCol: Integer;
    ImplLine, ImplEnd: Integer;
    ImplFileId: Int64;
    Pulled: Boolean;
    function IsRoutine: Boolean;
    function IsMovable: Boolean;
    function IsPrivate: Boolean;
  end;

  /// <summary>One entry of the class's heritage list.</summary>
  TXsAncestor = record
    Ordinal: Integer;
    Name: string;
    Kind: string;           // class, interface, or '?' when not in the index
    SymbolId: Int64;        // 0 = not in the index
  end;

  /// <summary>Raised inside the planner to stop with a refusal; never leaves PlanExtractSuperclass.</summary>
  EXsRefused = class(Exception)
  public
    Why: TExtractSuperclassRefusal;
    constructor Create(pWhy: TExtractSuperclassRefusal; const pReason: string);
  end;

  /// <summary>One planning run: reads the index through one connection and the class's file once.</summary>
  TXsPlanner = class  // dl:ok god-class@7d99, high-response@7d99 -- REVIEWED 2026-12-20 F17: one planning run (index reads, shape checks, edit building) sharing one source view and one refusal path; the same shape as TSigPlanner / TIfacePlanner -- splitting it spreads one proof over several classes
  strict private
    FStore: ISymbolStore;
    FConn: TFDConnection;
    FReq: TExtractSuperclassRequest;
    FClassId: Int64;
    FFileId: Int64;
    FName: string;
    FQName: string;
    FGenerics: string;
    FIsHelper: Boolean;
    FParentKind: string;
    FPath: string;
    FStartLine: Integer;
    FStartCol: Integer;
    FEndLine: Integer;
    FMembers: TArray<TXsMember>;
    FAncestors: TArray<TXsAncestor>;
    FSrc: TMaskedSource;
    FEdits: TList<TTextEdit>;
    function Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
    function LineText(pLine: Integer; pMasked: Boolean): string;
    function Place(pLine: Integer): string;
    function MemberIndex(pId: Int64): Integer;
    procedure CheckRequest;
    procedure FindClass;
    procedure CheckClass;
    procedure LoadMembers;
    procedure LoadAncestors;
    procedure CheckMemberShape;
    procedure CheckFormStreaming;
    procedure CheckOwnScope;
    procedure CheckInterfaces;
    procedure CheckUses(pFromPulled: Boolean);
    function NewEdit(pKind: TTextEditKind; pLine: Integer): TTextEdit;
    procedure AddReplace(pLine, pCol, pEndCol: Integer; const pText: string);
    procedure PlanHeritage(var pPlan: TExtractSuperclassPlan);
    procedure PlanBase(const pAncestor: string);
    procedure PlanDeletes;
    procedure PlanImplHeaders;
  public
    constructor Create(const pStore: ISymbolStore; const pReq: TExtractSuperclassRequest);
    destructor Destroy; override;
    procedure Run(var pPlan: TExtractSuperclassPlan);
  end;

{ The last segment of a dotted name. }
function Leaf(const pName: string): string;
begin
  Result:= pName;
  while Result.Contains('.') do Result:= Copy(Result, Pos('.', Result) + 1, MaxInt);
end;

function TExtractSuperclassPlan.Refused: Boolean;
begin
  Result:= Refusal <> xsrNone;
end;

function ExtractSuperclassRefusalCode(pRefusal: TExtractSuperclassRefusal): string;
const
  CCodes: array[TExtractSuperclassRefusal] of string = ('none', 'bad-request', 'no-target', 'ambiguous-target',
    'stale-file', 'name-taken', 'generic-class', 'nested-class', 'form-streaming', 'reads-staying-member',
    'private-used-by-staying', 'interface-split', 'names-own-scope', 'unparsed-shape');
begin
  Result:= CCodes[pRefusal];
end;

{ Stops the plan with a refusal. }
procedure Refuse(pWhy: TExtractSuperclassRefusal; const pFmt: string; const pArgs: array of const); noreturn;
begin
  raise EXsRefused.Create(pWhy, Format(pFmt, pArgs));
end;

constructor EXsRefused.Create(pWhy: TExtractSuperclassRefusal; const pReason: string);
begin
  inherited Create(pReason);
  Why:= pWhy;
end;

function TXsMember.IsRoutine: Boolean;
begin
  Result:= MatchText(Kind, CRoutineKinds);
end;

function TXsMember.IsMovable: Boolean;
begin
  Result:= IsRoutine or MatchText(Kind, ['field', 'property']);
end;

function TXsMember.IsPrivate: Boolean;
begin
  Result:= ContainsText(Visibility, 'private');
end;

{ ---- the planner -------------------------------------------------------------------------------------------------- }

constructor TXsPlanner.Create(const pStore: ISymbolStore; const pReq: TExtractSuperclassRequest);
begin
  inherited Create;
  FStore:= pStore;
  FReq:= pReq;
  FEdits:= TList<TTextEdit>.Create;
end;

destructor TXsPlanner.Destroy;
begin
  FEdits.Free;
  FSrc.Free;
  inherited Destroy;
end;

function TXsPlanner.Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= FConn;
    Result.SQL.Text:= pSql;
    for var I:= 0 to High(pArgs) do Result.Params[I].Value:= pArgs[I];
    Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-20 F17: returns the open query to the caller, which frees it in its own finally (Free closes); the except branch frees it here
  except
    Result.Free;
    raise;
  end;
end;

function TXsPlanner.LineText(pLine: Integer; pMasked: Boolean): string;
begin
  var A:= FSrc.OffsetOf(pLine, 1);
  var B:= FSrc.LineEnd(pLine);
  Result:= Copy(if pMasked then FSrc.Masked else FSrc.Text, A, B - A);
end;

function TXsPlanner.Place(pLine: Integer): string;
begin
  Result:= Format('%s:%d', [ExtractFileName(FPath), pLine]);
end;

procedure TXsPlanner.CheckRequest;
begin
  if Length(FReq.Members) = 0 then Refuse(xsrBadRequest, 'no member to pull up', []);
  if not TRegEx.IsMatch(FReq.BaseName, '^[A-Za-z_][A-Za-z0-9_]*$') then
    Refuse(xsrBadRequest, 'the base name "%s" is not an identifier', [FReq.BaseName]);
end;

procedure TXsPlanner.FindClass;
begin
  var Q:= Query('SELECT s.id, s.file_id, s.name, s.qualified_name, COALESCE(s.generic_params, '''') AS g, ' +
    'COALESCE(s.is_helper, 0) AS hp, COALESCE(p.kind, '''') AS pk, f.path, s.start_line, s.start_col, s.end_line, ' +
    's.end_col, COALESCE(s.heritage, '''') AS h, (SELECT COUNT(*) FROM symbols c WHERE c.parent_id = s.id) AS kids ' +
    'FROM symbols s JOIN files f ON f.id = s.file_id LEFT JOIN symbols p ON p.id = s.parent_id ' +
    'WHERE s.kind = ''class'' AND (s.qualified_name = :a COLLATE NOCASE OR s.name = :b COLLATE NOCASE) ' +
    'ORDER BY s.qualified_name', [FReq.ClassName, FReq.ClassName]);
  try
    var Found:= TStringList.Create;
    try
      var Bare:= not FReq.ClassName.Contains('.');
      while not Q.Eof do
      begin
        { a forward `TFoo = class;` is one line, no heritage, no members; a bare-name hit counts only for a bare request }
        var Forward_:= (Q.Fields[8].AsInteger = Q.Fields[10].AsInteger) and
          (Q.Fields[12].AsString = '') and (Q.Fields[13].AsInteger = 0);
        var Hit:= SameText(Q.Fields[3].AsString, FReq.ClassName) or Bare;
        if Hit and not Forward_ then
        begin
          Found.Add(Q.Fields[3].AsString);
          if Found.Count = 1 then
          begin
            FClassId:= Q.Fields[0].AsLargeInt;
            FFileId:= Q.Fields[1].AsLargeInt;
            FName:= Q.Fields[2].AsString;
            FQName:= Q.Fields[3].AsString;
            FGenerics:= Q.Fields[4].AsString;
            FIsHelper:= Q.Fields[5].AsInteger <> 0;
            FParentKind:= Q.Fields[6].AsString;
            FPath:= Q.Fields[7].AsString;
            FStartLine:= Q.Fields[8].AsInteger;
            FStartCol:= Q.Fields[9].AsInteger;
            FEndLine:= Q.Fields[10].AsInteger;
          end;
        end;
        Q.Next;
      end;
      if Found.Count = 0 then Refuse(xsrNoTarget, 'no class %s in the index', [FReq.ClassName]);
      if Found.Count > 1 then
        Refuse(xsrAmbiguousTarget, '%s names %d classes: %s; give the qualified name',
          [FReq.ClassName, Found.Count, string.Join(', ', Found.ToStringArray)]);
    finally
      Found.Free;
    end;
  finally
    Q.Free;
  end;
end;

procedure TXsPlanner.CheckClass;
begin
  if FGenerics <> '' then Refuse(xsrGenericClass, '%s has type parameters <%s>; slice 1 extracts from plain classes only', [FQName, FGenerics]);
  if MatchText(FParentKind, ['class', 'record', 'object']) then
    Refuse(xsrNestedClass, '%s is declared inside another type; slice 1 extracts from unit-level classes only', [FQName]);
  if FIsHelper then Refuse(xsrUnparsedShape, '%s is a class helper', [FQName]);
  if not MatchText(ExtractFileExt(FPath), ['.pas', '.dpr', '.dpk']) then
    Refuse(xsrUnparsedShape, '%s is declared in an include file', [FQName]);
  if not TFile.Exists(FPath) or not IsFileCurrent(FStore, FPath) then
    Refuse(xsrStaleFile, '%s changed since it was indexed; re-index', [ExtractFileName(FPath)]);
  var Q:= Query('SELECT qualified_name FROM symbols WHERE name = :a COLLATE NOCASE AND kind NOT IN (''param'', ''local_var'') ' +
    'ORDER BY qualified_name LIMIT 1', [FReq.BaseName]);
  try
    if not Q.Eof then Refuse(xsrNameTaken, '%s already names %s', [FReq.BaseName, Q.Fields[0].AsString]);
  finally
    Q.Free;
  end;
  FSrc:= TMaskedSource.Create(FPath);
  for var L:= FStartLine to FEndLine do
    if FSrc.CondAt[L] or FSrc.DirAt[L] then
      Refuse(xsrUnparsedShape, '%s holds a compiler directive inside the class: the plan would see one branch', [Place(L)]);
  if Trim(Copy(LineText(FStartLine, True), 1, FStartCol - 1)) <> '' then
    Refuse(xsrUnparsedShape, '%s does not start its own line (%s)', [FName, Place(FStartLine)]);
end;

procedure TXsPlanner.LoadMembers;
begin
  var Q:= Query('SELECT id, kind, name, COALESCE(modifiers, '''') AS m, COALESCE(vis_explicit, 0) AS ve, ' +
    'COALESCE(directives, '''') AS d, start_line, start_col, end_line, end_col, COALESCE(impl_start_line, 0) AS il, ' +
    'COALESCE(impl_end_line, 0) AS ie, COALESCE(impl_file_id, 0) AS ifid FROM symbols WHERE parent_id = :a ' +
    'ORDER BY start_line, start_col', [FClassId]);
  try
    while not Q.Eof do
    begin
      var M:= Default(TXsMember);
      M.Id:= Q.Fields[0].AsLargeInt;
      M.Kind:= Q.Fields[1].AsString;
      M.Name:= Q.Fields[2].AsString;
      M.Visibility:= Q.Fields[3].AsString;
      M.VisExplicit:= Q.Fields[4].AsInteger <> 0;
      M.Directives:= Q.Fields[5].AsString;
      M.StartLine:= Q.Fields[6].AsInteger;
      M.StartCol:= Q.Fields[7].AsInteger;
      M.EndLine:= Q.Fields[8].AsInteger;
      M.EndCol:= Q.Fields[9].AsInteger;
      M.ImplLine:= Q.Fields[10].AsInteger;
      M.ImplEnd:= Q.Fields[11].AsInteger;
      M.ImplFileId:= Q.Fields[12].AsLargeInt;
      FMembers:= FMembers + [M];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for var N in FReq.Members do
  begin
    var Any:= False;
    for var I:= 0 to High(FMembers) do
      if FMembers[I].IsMovable and SameText(FMembers[I].Name, Trim(N)) then
      begin
        FMembers[I].Pulled:= True;
        Any:= True;
      end;
    if not Any then Refuse(xsrBadRequest, '%s declares no field, method or property named %s', [FName, Trim(N)]);
  end;
end;

{ The last visibility or block keyword in a gap between two members; '' when there is none. }
function GapKeyword(const pGap: string): string;
begin
  Result:= '';
  for var M in TRegEx.Matches(pGap, '\b(private|protected|public|published|automated|var|const|type|threadvar|resourcestring)\b',
    [roIgnoreCase]) do
    Result:= LowerCase(M.Value);
end;

procedure TXsPlanner.CheckMemberShape;
begin
  var ClassAt:= FSrc.OffsetOf(FStartLine, FStartCol);
  for var I:= 0 to High(FMembers) do
  begin
    var M:= FMembers[I];
    if not M.Pulled then Continue;
    if (M.StartLine <= FStartLine) or (M.EndLine >= FEndLine) then
      Refuse(xsrUnparsedShape, '%s shares a line with the class header or its end (%s)', [M.Name, Place(M.StartLine)]);
    for var S in FMembers do
      if not S.Pulled and (S.StartLine <= M.EndLine) and (S.EndLine >= M.StartLine) then
        Refuse(xsrUnparsedShape, '%s shares a line with %s, which stays (%s)', [M.Name, S.Name, Place(M.StartLine)]);
    { the lines must hold nothing but pulled members }
    for var L:= M.StartLine to M.EndLine do
    begin
      var Line:= LineText(L, True);
      for var P in FMembers do
        if P.Pulled and (P.StartLine <= L) and (P.EndLine >= L) then
        begin
          var A:= if P.StartLine = L then P.StartCol else 1;
          var B:= if P.EndLine = L then P.EndCol else Length(Line) + 1;
          for var C:= A to Min(B - 1, Length(Line)) do Line[C]:= ' ';
        end;
      if Trim(Line) <> '' then Refuse(xsrUnparsedShape, '%s holds more than the pulled members', [Place(L)]);
    end;
    { an attribute on the line above would stay behind on the next member }
    var Up:= M.StartLine - 1;
    while (Up > FStartLine) and (Trim(LineText(Up, True)) = '') do Dec(Up);
    if (Up > FStartLine) and Trim(LineText(Up, True)).EndsWith(']') then
      Refuse(xsrUnparsedShape, '%s carries an attribute line (%s)', [M.Name, Place(Up)]);
    { walk back through the gaps: the nearest keyword must be a visibility, not a var / const / type block }
    var J:= I;
    var Kw:= '';
    while (Kw = '') and (J >= 0) do
    begin
      var GapFrom:= if J = 0 then ClassAt else FSrc.OffsetOf(FMembers[J - 1].EndLine, FMembers[J - 1].EndCol);
      var GapTo:= FSrc.OffsetOf(FMembers[J].StartLine, FMembers[J].StartCol);
      Kw:= GapKeyword(Copy(FSrc.Masked, GapFrom, GapTo - GapFrom));
      Dec(J);
    end;
    if MatchText(Kw, ['var', 'const', 'type', 'threadvar', 'resourcestring']) then
      Refuse(xsrUnparsedShape, '%s is declared in a %s block of the class', [M.Name, Kw]);
    if M.IsRoutine and not ContainsText(M.Directives, 'abstract') and not ContainsText(M.Directives, 'external') then
    begin
      if M.ImplLine = 0 then Refuse(xsrUnparsedShape, '%s has no implementation in the index', [M.Name]);
      if (M.ImplFileId <> 0) and (M.ImplFileId <> FFileId) then
        Refuse(xsrUnparsedShape, '%s is implemented in another file', [M.Name]);
    end;
  end;
end;

procedure TXsPlanner.CheckFormStreaming;
begin
  var Form:= '';
  for var Ext in CFormExts do
    if TFile.Exists(ChangeFileExt(FPath, Ext)) then Form:= ExtractFileName(ChangeFileExt(FPath, Ext));
  if Form = '' then Exit;
  for var M in FMembers do
    if M.Pulled and (SameText(M.Visibility, 'published') or not M.VisExplicit) then
      Refuse(xsrFormStreaming, '%s is published in a form unit (%s): the form reader binds it by name in %s', [M.Name, Form, FName]);
end;

procedure TXsPlanner.CheckOwnScope;
begin
  var Names: TArray<string>:= [FName];
  for var S in FMembers do
    if not S.Pulled and not S.IsMovable then Names:= Names + [S.Name];
  for var M in FMembers do
    if M.Pulled then
    begin
      var A:= FSrc.OffsetOf(M.StartLine, M.StartCol);
      var B:= FSrc.OffsetOf(M.EndLine, M.EndCol);
      var Decl:= Copy(FSrc.Masked, A, B - A);
      for var N in Names do
        if TRegEx.IsMatch(Decl, '\b' + TRegEx.Escape(N) + '\b', [roIgnoreCase]) then
          Refuse(xsrNamesOwnScope, '%s names %s, which is not declared in front of %s', [M.Name, N, FReq.BaseName]);
    end;
end;

function TXsPlanner.MemberIndex(pId: Int64): Integer;
begin
  for var I:= 0 to High(FMembers) do
    if FMembers[I].Id = pId then Exit(I);
  Result:= -1;
end;

procedure TXsPlanner.LoadAncestors;
begin
  var Q:= Query('SELECT ordinal, ancestor_name, COALESCE(ancestor_kind, '''') AS k, COALESCE(ancestor_symbol_id, 0) AS sid ' +
    'FROM type_ancestors WHERE symbol_id = :a ORDER BY ordinal', [FClassId]);
  try
    while not Q.Eof do
    begin
      var A:= Default(TXsAncestor);
      A.Ordinal:= Q.Fields[0].AsInteger;
      A.Name:= Q.Fields[1].AsString;
      A.Kind:= Q.Fields[2].AsString;
      A.SymbolId:= Q.Fields[3].AsLargeInt;
      FAncestors:= FAncestors + [A];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TXsPlanner.CheckInterfaces;
begin
  var AnyRoutine:= False;
  for var M in FMembers do
    if M.Pulled and M.IsRoutine then AnyRoutine:= True;
  if not AnyRoutine then Exit;
  for var A in FAncestors do
  begin
    var IsInterface:= SameText(A.Kind, 'interface');
    if (A.Ordinal = 0) and not IsInterface then Continue;
    if A.SymbolId = 0 then
      Refuse(xsrInterfaceSplit, '%s implements %s, which is not in the index: which methods implement it is unknown', [FName, A.Name]);
    if not IsInterface then Continue;
    { the class's implementers of this interface: certain implements edges, plus a same-name member as a fallback }
    var Moving:= '';
    var Staying:= '';
    var Q:= Query('SELECT b.name, COALESCE((SELECT d.impl_symbol_id FROM dispatch_edges d WHERE d.base_symbol_id = b.id ' +
      'AND d.kind = ''implements'' AND d.impl_symbol_id IN (SELECT id FROM symbols WHERE parent_id = :a) LIMIT 1), 0) AS impl ' +
      'FROM symbols b WHERE b.parent_id = :b ORDER BY b.start_line', [FClassId, A.SymbolId]);
    try
      while not Q.Eof do
      begin
        var Idx:= MemberIndex(Q.Fields[1].AsLargeInt);
        for var I:= 0 to High(FMembers) do
          if (I = Idx) or ((Idx < 0) and FMembers[I].IsRoutine and SameText(FMembers[I].Name, Q.Fields[0].AsString)) then
            if FMembers[I].Pulled then
            begin
              if Moving = '' then Moving:= FMembers[I].Name;
            end
            else if Staying = '' then
              Staying:= FMembers[I].Name;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    if (Moving <> '') and (Staying <> '') then
      Refuse(xsrInterfaceSplit, '%s: %s would move to %s while %s stays in %s', [A.Name, Moving, FReq.BaseName, Staying, FName]);
  end;
end;

procedure TXsPlanner.CheckUses(pFromPulled: Boolean);
begin
  var Names:= TDictionary<string, Integer>.Create;
  try
    for var I:= 0 to High(FMembers) do
      if FMembers[I].Pulled <> pFromPulled then Names.AddOrSetValue(LowerCase(FMembers[I].Name), I);
    for var M in FMembers do
    begin
      if M.Pulled <> pFromPulled then Continue;
      var Lo:= if M.IsRoutine then M.ImplLine else M.StartLine;
      var Hi:= if M.IsRoutine then M.ImplEnd else M.EndLine;
      if (Lo = 0) or SameText(M.Kind, 'field') then Continue;
      var Q:= Query('SELECT r.name_text, COALESCE(r.symbol_id, 0) AS sym, COALESCE(c.target_symbol_id, 0) AS tgt, ' +
        'COALESCE(r.receiver_text, '''') AS rcv, r.start_line FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id ' +
        'WHERE r.file_id = :a AND r.start_line BETWEEN :b AND :c ORDER BY r.start_line, r.start_col', [FFileId, Lo, Hi]);
      try
        while not Q.Eof do
        begin
          var T:= Q.Fields[2].AsLargeInt;
          if T = 0 then T:= Q.Fields[1].AsLargeInt;
          var Idx:= MemberIndex(T);
          var Rcv:= Q.Fields[3].AsString;
          { an unresolved bare name that a member on the other side carries counts as a use: the planner never guesses }
          if (T = 0) and ((Rcv = '') or SameText(Rcv, 'Self')) then
            Names.TryGetValue(LowerCase(Q.Fields[0].AsString), Idx);
          if (Idx >= 0) and (FMembers[Idx].Pulled <> pFromPulled) then
          begin
            var Other:= FMembers[Idx];
            var Line:= Q.Fields[4].AsInteger;
            if pFromPulled then
              Refuse(xsrReadsStayingMember, '%s uses %s, which stays in %s (%s)', [M.Name, Other.Name, FName, Place(Line)]);
            if Other.IsPrivate then
              Refuse(xsrPrivateUsedByStaying, '%s is %s and %s, which stays, uses it (%s)',
                [Other.Name, Other.Visibility, M.Name, Place(Line)]);
          end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
  finally
    Names.Free;
  end;
end;

function TXsPlanner.NewEdit(pKind: TTextEditKind; pLine: Integer): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= FPath;
  Result.Kind:= pKind;
  Result.Line:= pLine;
  Result.AtomGroup:= CGroupPrefix + FQName;
end;

procedure TXsPlanner.AddReplace(pLine, pCol, pEndCol: Integer; const pText: string);
begin
  var E:= NewEdit(tekReplaceInLine, pLine);
  E.Col:= pCol;
  E.EndCol:= pEndCol;
  E.Text:= pText;
  E.ExpectText:= Copy(LineText(pLine, False), pCol, pEndCol - pCol);
  FEdits.Add(E);
end;

procedure TXsPlanner.PlanHeritage(var pPlan: TExtractSuperclassPlan);
begin
  var A:= FSrc.OffsetOf(FStartLine, FStartCol);
  var B:= FSrc.OffsetOf(FEndLine, 1) + 1;
  var Masked:= Copy(FSrc.Masked, A, B - A);
  var M:= TRegEx.Match(Masked, '^\w+\s*=\s*(packed\s+)?class(\s+(abstract|sealed))?', [roIgnoreCase]);
  if not M.Success then Refuse(xsrUnparsedShape, 'the header of %s is not `%s = class...` (%s)', [FName, FName, Place(FStartLine)]);
  var After:= A + M.Index - 1 + M.Length;
  var P:= After;
  while (P <= Length(FSrc.Masked)) and CharInSet(FSrc.Masked[P], [' ', #9, #13, #10]) do Inc(P);
  if (P > Length(FSrc.Masked)) or (FSrc.Masked[P] <> '(') then
  begin
    { TFoo = class -> TFoo = class(TBase): rewrite the `class` keyword itself }
    var KwAt:= A + M.Index - 1 + TRegEx.Match(M.Value, 'class', [roIgnoreCase]).Index - 1;
    var L:= FSrc.LineOf(KwAt);
    var C:= KwAt - FSrc.OffsetOf(L, 1) + 1;
    AddReplace(L, C, C + Length('class'), Copy(FSrc.Text, KwAt, Length('class')) + '(' + FReq.BaseName + ')');
    pPlan.Ancestor:= '';
    Exit;
  end;
  var First:= Default(TXsAncestor);
  First.Ordinal:= -1;
  for var Anc in FAncestors do
    if Anc.Ordinal = 0 then First:= Anc;
  var S:= P + 1;
  while (S <= Length(FSrc.Masked)) and CharInSet(FSrc.Masked[S], [' ', #9, #13, #10]) do Inc(S);
  var E:= S;
  while (E <= Length(FSrc.Masked)) and CharInSet(FSrc.Masked[E], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do Inc(E);
  var Entry:= Copy(FSrc.Text, S, E - S);
  if (First.Ordinal <> 0) or (Entry = '') then
    Refuse(xsrUnparsedShape, 'the heritage of %s is not understood (%s)', [FName, Place(FStartLine)]);
  var L:= FSrc.LineOf(S);
  var C:= S - FSrc.OffsetOf(L, 1) + 1;
  if SameText(First.Kind, 'interface') then
  begin
    { TFoo = class(IBar) -> TFoo = class(TBase, IBar) }
    AddReplace(L, C, C + Length(Entry), FReq.BaseName + ', ' + Entry);
    pPlan.Ancestor:= '';
    Exit;
  end;
  if (First.SymbolId = 0) and TRegEx.IsMatch(Leaf(Entry), '^I[A-Z]') then
    Refuse(xsrUnparsedShape, '%s''s first ancestor %s is not in the index and may be an interface', [FName, Entry]);
  AddReplace(L, C, C + Length(Entry), FReq.BaseName);
  pPlan.Ancestor:= Entry;
end;

procedure TXsPlanner.PlanBase(const pAncestor: string);
begin
  var Indent:= StringOfChar(' ', FStartCol - 1);
  var Lines:= TStringList.Create;
  try
    Lines.Add(Indent + FReq.BaseName + ' = class' + (if pAncestor <> '' then '(' + pAncestor + ')' else ''));
    var Done:= TDictionary<Integer, Boolean>.Create;
    try
      { default-visibility members first, with no keyword; then each explicit visibility in declaration order }
      for var Pass:= 0 to 1 do
      begin
        var Current:= '';
        for var M in FMembers do
        begin
          if not M.Pulled or (M.VisExplicit <> (Pass = 1)) or Done.ContainsKey(M.StartLine) then Continue;
          if (Pass = 1) and not SameText(M.Visibility, Current) then
          begin
            Current:= M.Visibility;
            Lines.Add(Indent + LowerCase(Current));
          end;
          for var L:= M.StartLine to M.EndLine do
            if not Done.ContainsKey(L) then
            begin
              Lines.Add(TrimRight(LineText(L, False)));
              Done.Add(L, True);
            end;
        end;
      end;
    finally
      Done.Free;
    end;
    Lines.Add(Indent + 'end;');
    Lines.Add('');
    var E:= NewEdit(tekInsertLines, FStartLine - 1);
    E.Text:= string.Join(CCrLf, Lines.ToStringArray);
    E.ExpectLine:= FStartLine;
    E.ExpectText:= Trim(LineText(FStartLine, False));
    FEdits.Add(E);
  finally
    Lines.Free;
  end;
end;

procedure TXsPlanner.PlanDeletes;
begin
  var Gone:= TList<Integer>.Create;
  try
    for var M in FMembers do
      if M.Pulled then
        for var L:= M.StartLine to M.EndLine do
          if not Gone.Contains(L) then Gone.Add(L);
    Gone.Sort;
    var I:= 0;
    while I < Gone.Count do
    begin
      var J:= I;
      while (J + 1 < Gone.Count) and (Gone[J + 1] = Gone[J] + 1) do Inc(J);
      var E:= NewEdit(tekDeleteLines, Gone[I]);
      E.EndLine:= Gone[J];
      E.ExpectLine:= Gone[I];
      E.ExpectText:= Trim(LineText(Gone[I], False));
      FEdits.Add(E);
      I:= J + 1;
    end;
  finally
    Gone.Free;
  end;
end;

procedure TXsPlanner.PlanImplHeaders;
begin
  for var M in FMembers do
  begin
    if not M.Pulled or not M.IsRoutine or (M.ImplLine = 0) then Continue;
    var A:= FSrc.OffsetOf(M.ImplLine, 1);
    var Hit:= TRegEx.Match(Copy(FSrc.Masked, A, CHeaderScanChars),
      '\b' + TRegEx.Escape(FName) + '\s*\.\s*' + TRegEx.Escape(M.Name) + '\b', [roIgnoreCase]);
    if not Hit.Success then
      Refuse(xsrUnparsedShape, 'the implementation header of %s is not `%s.%s` (%s)', [M.Name, FName, M.Name, Place(M.ImplLine)]);
    var At:= A + Hit.Index - 1;
    var L:= FSrc.LineOf(At);
    var C:= At - FSrc.OffsetOf(L, 1) + 1;
    AddReplace(L, C, C + Length(FName), FReq.BaseName);
  end;
end;

procedure TXsPlanner.Run(var pPlan: TExtractSuperclassPlan);
begin
  if FStore is not TSQLiteSymbolStore then Refuse(xsrNoTarget, 'the index is not a SQLite store', []);
  FConn:= (FStore as TSQLiteSymbolStore).GetConnection;
  CheckRequest;
  FindClass;
  pPlan.Target:= FQName;
  CheckClass;
  LoadMembers;
  LoadAncestors;
  CheckMemberShape;
  CheckFormStreaming;
  CheckOwnScope;
  CheckInterfaces;
  CheckUses(True);
  CheckUses(False);
  PlanHeritage(pPlan);
  PlanBase(pPlan.Ancestor);
  PlanDeletes;
  PlanImplHeaders;
  for var M in FMembers do
    if M.Pulled and not MatchText(M.Name, pPlan.Pulled) then pPlan.Pulled:= pPlan.Pulled + [M.Name];
  FEdits.Sort(TComparer<TTextEdit>.Construct(
    function(const pA, pB: TTextEdit): Integer
    begin
      Result:= CompareValue(pA.Line, pB.Line);
      if Result = 0 then Result:= CompareValue(pA.Col, pB.Col);
    end));
  pPlan.Edits:= FEdits.ToArray;
end;

function PlanExtractSuperclass(const pStore: ISymbolStore; const pRequest: TExtractSuperclassRequest): TExtractSuperclassPlan;
begin
  Result:= Default(TExtractSuperclassPlan);
  Result.Target:= pRequest.ClassName;
  Result.BaseName:= pRequest.BaseName;
  var Planner:= TXsPlanner.Create(pStore, pRequest);
  try
    try
      Planner.Run(Result);
    except
      on E: EXsRefused do
      begin
        Result.Refusal:= E.Why;
        Result.Reason:= E.Message;
        Result.Ancestor:= '';
        Result.Pulled:= nil;
        Result.Edits:= nil;
      end;
    end;
  finally
    Planner.Free;
  end;
end;

function RenderExtractSuperclassPlan(const pPlan: TExtractSuperclassPlan): string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.Append('extract-superclass ').Append(pPlan.Target).Append(' -> ').Append(pPlan.BaseName);
    if pPlan.Refused then
      SB.Append(CCrLf).Append('refused ').Append(ExtractSuperclassRefusalCode(pPlan.Refusal)).Append(': ').Append(pPlan.Reason)
    else
    begin
      SB.Append(CCrLf).Append('ancestor: ').Append(if pPlan.Ancestor <> '' then pPlan.Ancestor else '(none)');
      SB.Append(CCrLf).Append('pulled: ').Append(string.Join(', ', pPlan.Pulled));
      for var E in pPlan.Edits do
      begin
        var F:= ExtractFileName(E.FilePath);
        SB.Append(CCrLf);
        case E.Kind of
          tekInsertLines:
            SB.AppendFormat('insert %s after %d: "%s"', [F, E.Line, E.Text.Replace(CCrLf, '\n')]);
          tekDeleteLines:
            SB.AppendFormat('delete %s %d-%d', [F, E.Line, E.EndLine]);
          else
            SB.AppendFormat('replace %s:%d:%d-%d "%s" -> "%s"', [F, E.Line, E.Col, E.EndCol, E.ExpectText, E.Text]);
        end;
      end;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

end.
