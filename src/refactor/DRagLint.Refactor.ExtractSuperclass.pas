unit DRagLint.Refactor.ExtractSuperclass;

// ---------------------------------------------------------------------------
// extract-superclass (2.1 wave, refactoring track; 2.2 REFLIM limits): the PLAN only. Nothing here writes a file; the
// verb (DRagLint.CLI.ExtractSuperclass) writes it, through the compile gate.
//
// A new class TBase is inserted between TFoo and TFoo's ancestor, in TFoo's own unit and type block, right in front
// of TFoo. The chosen members (fields, methods, properties) move up with their visibility; a method's implementation
// stays where it is and only its class qualifier changes (TFoo.Bar -> TBase.Bar). TFoo's heritage names TBase.
// 2.2: a generic TFoo<T> gets TBase<T> (constraints repeated), a nested class gets a nested TBase in the same type
// block, a class helper gets a helper TBase for the same type; with a base unit, TBase and the pulled implementations
// go into a NEW unit that TFoo's unit then uses.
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
  /// block member, an implementation in another file, a header it cannot read, an ancestor that may be an interface).
  /// 2.2, base unit only: xsrNamesSourceUnit: a pulled declaration or body names something declared in the class's
  /// unit (the new unit cannot use it back), or TBase's ancestor is declared there. xsrVisibilityNarrows: a pulled
  /// private or protected member is used in the class's unit outside the class (another unit's TBase hides it).
  /// xsrBaseUnitExists: the new unit's file or a unit of that name exists. xsrGenericClass / xsrNestedClass: with a
  /// base unit only (2.2 plans both in the class's own unit). xsrBaseUnitExists: a file of the new unit's name exists but
  /// the index does not know it (its uses cannot be checked). xsrBaseUnitCycle: --base-unit names an EXISTING unit of the
  /// index and the plan would close a uses cycle (the unit already uses the class's unit through interface uses, or a
  /// uses entry it would gain uses it).
  /// </remarks>
  TExtractSuperclassRefusal = (xsrNone, xsrBadRequest, xsrNoTarget, xsrAmbiguousTarget, xsrStaleFile, xsrNameTaken,
    xsrGenericClass, xsrNestedClass, xsrFormStreaming, xsrReadsStayingMember, xsrPrivateUsedByStaying,
    xsrInterfaceSplit, xsrNamesOwnScope, xsrUnparsedShape, xsrNamesSourceUnit, xsrVisibilityNarrows, xsrBaseUnitExists, xsrBaseUnitCycle);

  /// <summary>One extract-superclass request.</summary>
  /// <remarks>Default(TExtractSuperclassRequest) plus the three fields is a complete request.</remarks>
  TExtractSuperclassRequest = record
    /// <summary>The class: its qualified name (unit.TFoo) or its bare name when that is unique in the index.</summary>
    ClassName: string;
    /// <summary>The new base class's name, e.g. 'TFooBase'.</summary>
    BaseName: string;
    /// <summary>The members to pull up, by name (case-insensitive); a name pulls every overload.</summary>
    Members: TArray<string>;
    /// <summary>2.2: the unit TBase goes into; '' = the class's own unit. A name the index does not know is a NEW unit
    /// next to the class's unit; a unit of the index is an EXISTING one that gets TBase in its interface.</summary>
    BaseUnit: string;
    /// <summary>2.2: with BaseUnit, the .dproj (or .dpr) whose main source and .dproj register the new unit;
    /// '' = no registration is planned.</summary>
    Project: string;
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
    /// <summary>The edits, sorted by file, line and column.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>2.2: the request's BaseUnit ('' = TBase stays in the class's unit).</summary>
    BaseUnit: string;
    /// <summary>2.2: the base unit's file (absolute), new or existing; '' without BaseUnit.</summary>
    BaseUnitPath: string;
    /// <summary>2.2: a NEW base unit's whole text (CRLF); '' without BaseUnit and for an existing unit (its changes are
    /// Edits).</summary>
    BaseUnitText: string;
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
/// them. Comments in front of a pulled member stay behind. Not thread-safe per store connection.
/// 2.2 BaseUnit: TBase is the interface of a new unit next to the class's (its interface uses = the class's unit's
/// interface uses, its implementation uses = the rest) and the pulled implementations move there; the class's unit
/// gains the new unit in the uses of the class's section; with Project, the .dpr and .dproj register it. Refused for
/// a generic, nested or helper class, a class in the implementation section or a program, a pulled member that names
/// anything of the class's unit (names-source-unit), a pulled non-public member used in the class's unit outside the
/// class (visibility-narrows) and a file of that name the index does not know (base-unit-exists).
/// An EXISTING unit of the index named by BaseUnit takes TBase in its interface (a `type` block in front of
/// `implementation`) and the pulled implementations in front of its `initialization` or `end.`; every uses entry of the
/// class's unit that it lacks is added (the interface ones to its interface uses, the rest to its implementation uses);
/// nothing is created. Refused with base-unit-cycle when that unit already uses the class's unit through interface
/// uses, or when an entry it would gain uses it through interface uses. Project registration is not planned for it.</remarks>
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
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils, System.Classes, System.StrUtils, System.Math, System.IOUtils, System.RegularExpressions, DRagLint.Core.DelphiName, 
  System.Generics.Collections, System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Sql.WideBind,
  DRagLint.Refactor.ChangeSignature.Family, DRagLint.Refactor.RedundantCast, DRagLint.Refactor.ExtractInterface.Units, DRagLint.Storage.SQLite, DRagLint.Core.Model;

const
  CCrLf            = #13#10;
  CHeaderScanChars = 4000;   // how far past its first line an implementation header's qualified name may lie
  CGroupPrefix     = 'extract-superclass:';
  CRoutineKinds: array[0..4] of string = ('method', 'function', 'procedure', 'constructor', 'destructor');
  CFormExts: array[0..1] of string = ('.dfm', '.fmx');
  CKwGroup         = 4;      // the header regex's group of abstract / sealed / helper
  CBuiltinTypes: array[0..21] of string = ('Integer', 'Cardinal', 'Int64', 'UInt64', 'Boolean', 'string', 'Byte', 'Word',
    'Double', 'Single', 'Extended', 'Char', 'AnsiString', 'Pointer', 'Real', 'Currency', 'SmallInt', 'ShortInt',
    'LongInt', 'LongWord', 'NativeInt', 'TObject');  // names the System unit always supplies: no uses entry is needed for them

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
    FBaseHeader: string;      // TBase's declaration line without indent, e.g. 'TBase<T> = class(TAnc)'
    FBareParams: string;      // a generic class's parameters without constraints, e.g. '<T>'; '' = not generic
    FEol: string;
    FTargetPath: string;      // an EXISTING base unit's file; '' = a new unit or none
    FTargetFileId: Int64;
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
    procedure CheckUnreadPrivates;
    procedure CheckFormStreaming;
    procedure CheckOwnScope;
    procedure CheckInterfaces;
    procedure CheckUses(pFromPulled: Boolean);
    function NewEdit(pKind: TTextEditKind; pLine: Integer): TTextEdit;
    procedure AddReplace(pLine, pCol, pEndCol: Integer; const pText: string);
    procedure CheckBaseUnit;
    function ReachesByInterface(pFrom, pTo: Int64): Boolean;
    function UnitFileId(const pUnit: string): Int64;
    procedure CheckTargetCycles(const pAdded: TArray<string>);
    procedure AddUnitsOfSymbol(pSet: TDictionary<string, Boolean>; pSymbol: Int64);
    procedure AddUnitsOfRange(pSet: TDictionary<string, Boolean>; pLo, pHi: Integer);
    procedure CollectPulledUnits(pDecl, pBody: TDictionary<string, Boolean>);
    function DeclNeedsUnknownUnit: Boolean;
    function PullImplementations: TArray<string>;
    procedure PlanExistingUnit(var pPlan: TExtractSuperclassPlan);
    procedure CheckSourceUnitNames;
    procedure CheckVisibility;
    function RoutineAt(pLine: Integer): string;
    procedure PlanHeritage(var pPlan: TExtractSuperclassPlan);
    procedure PlanHelperHeritage(pAfter: Integer; var pPlan: TExtractSuperclassPlan);
    function BaseLines: TArray<string>;
    procedure PlanBase;
    procedure PlanDeletes;
    function ImplQualifier(const pM: TXsMember; out pLine, pCol: Integer): Boolean;
    procedure PlanImplHeaders;
    procedure AddLineChange(const pPath, pBefore, pAfter: string);
    procedure PlanBaseUnit(var pPlan: TExtractSuperclassPlan);
    procedure PlanRegistration(const pUnitPath: string);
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
    'private-used-by-staying', 'interface-split', 'names-own-scope', 'unparsed-shape', 'names-source-unit',
    'visibility-narrows', 'base-unit-exists', 'base-unit-cycle');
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
    for var I:= 0 to High(pArgs) do BindParam(Result.Params[I], pArgs[I]);
    Result.Open;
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
  var Fault: string:= DelphiNameFault(FReq.BaseName);
  if Fault <> '' then Refuse(xsrBadRequest, 'the base name: %s', [Fault]);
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
  var Other:= FReq.BaseUnit <> '';
  if Other and (FGenerics <> '') then
    Refuse(xsrGenericClass, '%s has type parameters <%s>; --base-unit extracts from plain classes only', [FQName, FGenerics]);
  if Other and MatchText(FParentKind, ['class', 'record', 'object']) then
    Refuse(xsrNestedClass, '%s is declared inside another type; --base-unit extracts from unit-level classes only', [FQName]);
  if Other and FIsHelper then Refuse(xsrUnparsedShape, '%s is a class helper; --base-unit extracts from classes only', [FQName]);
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
  FEol:= if FSrc.Text.Contains(CCrLf) then CCrLf else #10;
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
      M.Visibility:= VisibilityOfModifiers(Q.Fields[3].AsString); { CLASSCONSTVIS25: a typed class const stores 'private typed' }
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
  for var M in TRegEx.Matches(pGap, NamePattern('\b(private|protected|public|published|automated|var|const|type|threadvar|resourcestring)\b'),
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
      { 2.13: what a moved body names is read from the references }
      var Unread: string:= UnreadPartOf(FStore, FFileId, M.ImplLine, M.ImplEnd);
      if Unread <> '' then
        Refuse(xsrUnparsedShape, '%s cannot move: %s, and the index does not know what it names', [M.Name, Unread]);
    end;
  end;
end;

{ 2.13: a private member that a staying one uses only in a branch or an include file left out of this build. }
procedure TXsPlanner.CheckUnreadPrivates;
begin
  for var M: TXsMember in FMembers do
    if M.Pulled and M.IsPrivate and ((FReq.BaseUnit <> '') or ContainsText(M.Visibility, 'strict')) then
      for var Place: TCsPlace in UnreadUses(FConn, M.Name) do
        if Place.FileId = FFileId then
          Refuse(xsrPrivateUsedByStaying, '%s: %s:%d %s', [M.Name, ExtractFileName(Place.Path), Place.Line, Place.Why]);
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
        if TRegEx.IsMatch(Decl, NamePattern('\b' + TRegEx.Escape(N) + '\b'), [roIgnoreCase]) then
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
            if not Names.TryGetValue(LowerCase(Q.Fields[0].AsString), Idx) then
              Idx:= -1;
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

{ The parameter names of a generic parameter list without its constraints: 'K, V: class; W' -> 'K, V, W'. }
function BareParams(const pInner: string): string;
begin
  var Names: TArray<string>:= nil;
  for var Group in pInner.Split([';']) do
  begin
    var Head:= Group;
    if Head.Contains(':') then Head:= Copy(Head, 1, Pos(':', Head) - 1);
    for var N in Head.Split([',']) do
      if Trim(N) <> '' then Names:= Names + [Trim(N)];
  end;
  Result:= string.Join(', ', Names);
end;

procedure TXsPlanner.PlanHeritage(var pPlan: TExtractSuperclassPlan);
begin
  var A:= FSrc.OffsetOf(FStartLine, FStartCol);
  var B:= FSrc.OffsetOf(FEndLine, 1) + 1;
  var Masked:= Copy(FSrc.Masked, A, B - A);
  var M:= TRegEx.Match(Masked, NamePattern('^\w+\s*(<[^<>]*>)?\s*=\s*(packed\s+)?class(\s+(abstract|sealed|helper))?'), [roIgnoreCase]);
  if not M.Success then Refuse(xsrUnparsedShape, 'the header of %s is not `%s = class...` (%s)', [FName, FName, Place(FStartLine)]);
  { a group that took no part in the match is not in Groups at all (its Count stops at the last one that did) }
  var HasGen:= (M.Groups.Count > 1) and (M.Groups[1].Length > 0);
  if HasGen <> (FGenerics <> '') then
    Refuse(xsrUnparsedShape, 'the type parameters of %s are not understood (%s)', [FName, Place(FStartLine)]);
  var GenText:= '';
  if HasGen then
  begin
    var Gen:= M.Groups[1];
    GenText:= Copy(FSrc.Text, A + Gen.Index - 1, Gen.Length);
    FBareParams:= '<' + BareParams(Copy(Gen.Value, 2, Gen.Length - 2)) + '>';
  end;
  var After:= A + M.Index - 1 + M.Length;
  var Kw:= if M.Groups.Count > CKwGroup then M.Groups[CKwGroup].Value else '';
  if SameText(Kw, 'helper') <> FIsHelper then
    Refuse(xsrUnparsedShape, 'the header of %s is not understood as a class%s (%s)', [FName, if FIsHelper then ' helper' else '',
      Place(FStartLine)]);
  if FIsHelper then
  begin
    PlanHelperHeritage(After, pPlan);
    Exit;
  end;
  var BaseRef:= FReq.BaseName + FBareParams;
  var P:= After;
  while (P <= Length(FSrc.Masked)) and CharInSet(FSrc.Masked[P], [' ', #9, #13, #10]) do Inc(P);
  if (P > Length(FSrc.Masked)) or (FSrc.Masked[P] <> '(') then
  begin
    { TFoo = class -> TFoo = class(TBase): rewrite the `class` keyword itself }
    var KwAt:= A + M.Index - 1 + M.Value.ToLower.IndexOf('class', M.Value.IndexOf('='));
    var L:= FSrc.LineOf(KwAt);
    var C:= KwAt - FSrc.OffsetOf(L, 1) + 1;
    AddReplace(L, C, C + Length('class'), Copy(FSrc.Text, KwAt, Length('class')) + '(' + BaseRef + ')');
    pPlan.Ancestor:= '';
    FBaseHeader:= FReq.BaseName + GenText + ' = class';
    Exit;
  end;
  var First:= Default(TXsAncestor);
  First.Ordinal:= -1;
  for var Anc in FAncestors do
    if Anc.Ordinal = 0 then First:= Anc;
  var S:= P + 1;
  while (S <= Length(FSrc.Masked)) and CharInSet(FSrc.Masked[S], [' ', #9, #13, #10]) do Inc(S);
  var E:= S;
  while (E <= Length(FSrc.Masked)) and (IsNameChar(FSrc.Masked[E]) or (FSrc.Masked[E] = '.')) do Inc(E);
  var Entry:= Copy(FSrc.Text, S, E - S);
  if (First.Ordinal <> 0) or (Entry = '') or ((E <= Length(FSrc.Masked)) and (FSrc.Masked[E] = '<')) then
    Refuse(xsrUnparsedShape, 'the heritage of %s is not understood (%s)', [FName, Place(FStartLine)]);
  var L:= FSrc.LineOf(S);
  var C:= S - FSrc.OffsetOf(L, 1) + 1;
  if SameText(First.Kind, 'interface') then
  begin
    { TFoo = class(IBar) -> TFoo = class(TBase, IBar) }
    AddReplace(L, C, C + Length(Entry), BaseRef + ', ' + Entry);
    pPlan.Ancestor:= '';
    FBaseHeader:= FReq.BaseName + GenText + ' = class';
    Exit;
  end;
  if (First.SymbolId = 0) and TNameRegEx.IsMatch(Leaf(Entry), '^I[A-Z]') then
    Refuse(xsrUnparsedShape, '%s''s first ancestor %s is not in the index and may be an interface', [FName, Entry]);
  AddReplace(L, C, C + Length(Entry), BaseRef);
  pPlan.Ancestor:= Entry;
  FBaseHeader:= FReq.BaseName + GenText + ' = class(' + Entry + ')';
end;

{ A class helper: `TH = class helper[(TOld)] for TX` -> `TBase = class helper[(TOld)] for TX` in front, and
  `TH = class helper(TBase) for TX`. pAfter is the offset just past the `helper` keyword. }
procedure TXsPlanner.PlanHelperHeritage(pAfter: Integer; var pPlan: TExtractSuperclassPlan);
begin
  var P:= pAfter;
  while (P <= Length(FSrc.Masked)) and CharInSet(FSrc.Masked[P], [' ', #9, #13, #10]) do Inc(P);
  var Old:= '';
  if (P <= Length(FSrc.Masked)) and (FSrc.Masked[P] = '(') then
  begin
    var S:= P + 1;
    while (S <= Length(FSrc.Masked)) and CharInSet(FSrc.Masked[S], [' ', #9]) do Inc(S);
    var E:= S;
    while (E <= Length(FSrc.Masked)) and (IsNameChar(FSrc.Masked[E]) or (FSrc.Masked[E] = '.')) do Inc(E);
    Old:= Copy(FSrc.Text, S, E - S);
    var Close:= E;
    while (Close <= Length(FSrc.Masked)) and CharInSet(FSrc.Masked[Close], [' ', #9]) do Inc(Close);
    if (Old = '') or (Close > Length(FSrc.Masked)) or (FSrc.Masked[Close] <> ')') then
      Refuse(xsrUnparsedShape, 'the helper ancestor of %s is not understood (%s)', [FName, Place(FStartLine)]);
    var L:= FSrc.LineOf(S);
    var C:= S - FSrc.OffsetOf(L, 1) + 1;
    AddReplace(L, C, C + Length(Old), FReq.BaseName);
    P:= Close + 1;
  end
  else
  begin
    var L:= FSrc.LineOf(pAfter - 1);
    var C:= pAfter - FSrc.OffsetOf(L, 1) + 1;
    var Ins:= NewEdit(tekInsertInLine, L);
    Ins.Col:= C;
    Ins.Text:= '(' + FReq.BaseName + ')';
    FEdits.Add(Ins);
  end;
  var F:= TRegEx.Match(Copy(FSrc.Masked, P, CHeaderScanChars), NamePattern('^\s*for\s+([A-Za-z_][\w.]*(<[^<>]*>)?)'), [roIgnoreCase]);
  if not F.Success then Refuse(xsrUnparsedShape, 'the helper %s names no `for` type (%s)', [FName, Place(FStartLine)]);
  var ForType:= Copy(FSrc.Text, P + F.Groups[1].Index - 1, F.Groups[1].Length);
  pPlan.Ancestor:= Old;
  FBaseHeader:= FReq.BaseName + ' = class helper' + (if Old <> '' then '(' + Old + ')' else '') + ' for ' + ForType;
end;

{ TBase's declaration lines: the header, the pulled declaration lines grouped by visibility, `end;` and a blank line. }
function TXsPlanner.BaseLines: TArray<string>;
begin
  var Indent:= StringOfChar(' ', FStartCol - 1);
  var Lines:= TStringList.Create;
  try
    Lines.Add(Indent + FBaseHeader);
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
    Result:= Lines.ToStringArray;
  finally
    Lines.Free;
  end;
end;

procedure TXsPlanner.PlanBase;
begin
  var E:= NewEdit(tekInsertLines, FStartLine - 1);
  E.Text:= string.Join(CCrLf, BaseLines);
  E.ExpectLine:= FStartLine;
  E.ExpectText:= Trim(LineText(FStartLine, False));
  FEdits.Add(E);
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

{ Where the class qualifier of a pulled method's implementation header stands: `TFoo.Bar`, `TFoo<T>.Bar`,
  `TOuter.TFoo.Bar`; False when the header does not read that way. }
function TXsPlanner.ImplQualifier(const pM: TXsMember; out pLine, pCol: Integer): Boolean;
begin
  pLine:= 0;
  pCol:= 0;
  var A:= FSrc.OffsetOf(pM.ImplLine, 1);
  var Hit:= TNameRegEx.Match(Copy(FSrc.Masked, A, CHeaderScanChars),
    NamePattern('\b' + TRegEx.Escape(FName) + '\s*(<[^<>]*>)?\s*\.\s*' + TRegEx.Escape(pM.Name) + '\b'), [roIgnoreCase]);
  Result:= Hit.Success;
  if not Result then Exit;
  var At:= A + Hit.Index - 1;
  pLine:= FSrc.LineOf(At);
  pCol:= At - FSrc.OffsetOf(pLine, 1) + 1;
end;

procedure TXsPlanner.PlanImplHeaders;
begin
  for var M in FMembers do
  begin
    if not M.Pulled or not M.IsRoutine or (M.ImplLine = 0) then Continue;
    var L, C: Integer;
    if not ImplQualifier(M, L, C) then
      Refuse(xsrUnparsedShape, 'the implementation header of %s is not `%s.%s` (%s)', [M.Name, FName, M.Name, Place(M.ImplLine)]);
    AddReplace(L, C, C + Length(FName), FReq.BaseName);
  end;
end;

{ ---- base unit (2.2) ---------------------------------------------------------------------------------------------- }

procedure TXsPlanner.CheckBaseUnit;
begin
  if not IsUnitName(FReq.BaseUnit) then
    Refuse(xsrBadRequest, 'the base unit "%s" is not a unit name', [FReq.BaseUnit]);
  if not SameText(ExtractFileExt(FPath), '.pas') then
    Refuse(xsrUnparsedShape, '%s is declared in a program, not a unit; --base-unit needs a unit', [FQName]);
  var Impl:= TRegEx.Match(FSrc.Masked, NamePattern('\bimplementation\b'), [roIgnoreCase]);
  if Impl.Success and (FSrc.OffsetOf(FStartLine, FStartCol) > Impl.Index) then
    Refuse(xsrUnparsedShape, '%s is declared in the implementation section; --base-unit needs an interface class', [FQName]);
  FTargetPath:= '';
  FTargetFileId:= UnitFileId(FReq.BaseUnit);
  if FTargetFileId = 0 then
  begin
    { a name the index does not know: a new unit, unless a file of that name is there (its uses cannot be checked) }
    var Path:= TPath.Combine(ExtractFilePath(FPath), FReq.BaseUnit + '.pas');
    if TFile.Exists(Path) then
      Refuse(xsrBaseUnitExists, 'the file %s exists but the index does not know the unit %s: index it, or pick another name',
        [ExtractFileName(Path), FReq.BaseUnit]);
    Exit;
  end;
  var Q:= Query('SELECT path FROM files WHERE id = :a', [FTargetFileId]);
  try
    FTargetPath:= if Q.Eof then '' else Q.Fields[0].AsString;
  finally
    Q.Free;
  end;
  if FTargetFileId = FFileId then
    Refuse(xsrBadRequest, '%s is the class''s own unit: leave --base-unit out to extract within it', [FReq.BaseUnit]);
  if not SameText(ExtractFileExt(FTargetPath), '.pas') or not TFile.Exists(FTargetPath) then
    Refuse(xsrUnparsedShape, 'the unit %s is not a .pas file on disk (%s)', [FReq.BaseUnit, FTargetPath]);
  if not IsFileCurrent(FStore, FTargetPath) then
    Refuse(xsrStaleFile, '%s changed since it was indexed; re-index', [ExtractFileName(FTargetPath)]);
  if ReachesByInterface(FTargetFileId, FFileId) then
    Refuse(xsrBaseUnitCycle, '%s uses %s through its interface uses: %s would then use %s back, a uses cycle',
      [FReq.BaseUnit, ExtractFileName(FPath), ExtractFileName(FPath), FReq.BaseUnit]);
end;

{ The file id of the unit of that name in the index, 0 = none. }
function TXsPlanner.UnitFileId(const pUnit: string): Int64;
begin
  Result:= 0;
  var Q:= Query('SELECT file_id FROM symbols WHERE kind = ''unit'' AND (name = :a COLLATE NOCASE OR ' +
    'qualified_name = :b COLLATE NOCASE) ORDER BY id LIMIT 1', [pUnit, pUnit]);
  try
    if not Q.Eof then Result:= Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
end;

{ True when file pFrom reaches file pTo through interface-section uses (the edges that can close a compile cycle). }
function TXsPlanner.ReachesByInterface(pFrom, pTo: Int64): Boolean;
begin
  Result:= False;
  var Seen:= TDictionary<Int64, Boolean>.Create;
  var Todo:= TQueue<Int64>.Create;
  try
    Seen.Add(pFrom, True);
    Todo.Enqueue(pFrom);
    while (Todo.Count > 0) and not Result do
    begin
      var Cur: Int64:= Todo.Dequeue;
      var Q:= Query('SELECT DISTINCT target_file_id FROM unit_uses WHERE file_id = :a AND section = ''interface'' AND ' +
        'target_file_id IS NOT NULL', [Cur]);
      try
        while not Q.Eof do
        begin
          var Next:= Q.Fields[0].AsLargeInt;
          if Next = pTo then Result:= True
          else if not Seen.ContainsKey(Next) then
          begin
            Seen.Add(Next, True);
            Todo.Enqueue(Next);
          end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
  finally
    Todo.Free;
    Seen.Free;
  end;
end;

{ Each unit the existing base unit would gain in its interface uses must not use the base unit back. }
procedure TXsPlanner.CheckTargetCycles(const pAdded: TArray<string>);
begin
  for var U in pAdded do
  begin
    var Id:= UnitFileId(U);
    if (Id <> 0) and ReachesByInterface(Id, FTargetFileId) then
      Refuse(xsrBaseUnitCycle, '%s would gain %s in its interface uses (%s uses it), and %s uses %s through its interface uses: a uses cycle',
        [FReq.BaseUnit, U, ExtractFileName(FPath), U, FReq.BaseUnit]);
  end;
end;

{ The new unit cannot use the class's unit back: nothing a pulled declaration or body names may be declared there
  (the pulled members themselves, their parameters and locals aside), nor TBase's ancestor. }
procedure TXsPlanner.CheckSourceUnitNames;
begin
  for var Anc in FAncestors do
    if (Anc.Ordinal = 0) and (Anc.SymbolId <> 0) and not FIsHelper then
    begin
      var Q:= Query('SELECT file_id FROM symbols WHERE id = :a', [Anc.SymbolId]);
      try
        if not Q.Eof and (Q.Fields[0].AsLargeInt = FFileId) then
          Refuse(xsrNamesSourceUnit, 'the ancestor %s is declared in %s: the new unit %s cannot use that unit back',
            [Anc.Name, ExtractFileName(FPath), FReq.BaseUnit]);
      finally
        Q.Free;
      end;
    end;
  var Pulled:= TDictionary<Int64, Boolean>.Create;
  try
    for var M in FMembers do
      if M.Pulled then Pulled.Add(M.Id, True);
    for var M in FMembers do
    begin
      if not M.Pulled then Continue;
      var Ranges: TArray<TArray<Integer>>:= [[M.StartLine, M.EndLine]];
      if M.IsRoutine and (M.ImplLine > 0) then Ranges:= Ranges + [[M.ImplLine, M.ImplEnd]];
      for var R in Ranges do
      begin
        var Q:= Query('SELECT r.name_text, COALESCE(NULLIF(c.target_symbol_id, 0), r.symbol_id, 0) AS t, ' +
          'COALESCE(r.receiver_text, '''') AS rcv, r.start_line, COALESCE(s.file_id, 0) AS fid, COALESCE(s.kind, '''') AS k, ' +
          'COALESCE(s.parent_id, 0) AS par FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id ' +
          'LEFT JOIN symbols s ON s.id = COALESCE(NULLIF(c.target_symbol_id, 0), r.symbol_id) ' +
          'WHERE r.file_id = :a AND r.start_line BETWEEN :b AND :c ORDER BY r.start_line, r.start_col', [FFileId, R[0], R[1]]);
        try
          while not Q.Eof do
          begin
            var T:= Q.Fields[1].AsLargeInt;
            var Line:= Q.Fields[3].AsInteger;
            var Named:= Q.Fields[0].AsString;
            if T <> 0 then
            begin
              var Own:= Pulled.ContainsKey(T) or Pulled.ContainsKey(Q.Fields[6].AsLargeInt) or
                MatchText(Q.Fields[5].AsString, ['param', 'local_var']) or ((T = FClassId) and (Line = M.ImplLine));
              if (Q.Fields[4].AsLargeInt = FFileId) and not Own then
                Refuse(xsrNamesSourceUnit, '%s names %s, declared in %s: the new unit %s cannot use that unit back (%s)',
                  [M.Name, Named, ExtractFileName(FPath), FReq.BaseUnit, Place(Line)]);
            end
            else if (Q.Fields[2].AsString = '') or SameText(Q.Fields[2].AsString, 'Self') then
            begin
              { unresolved: a name the class's unit declares (outside the class) may be what it means }
              var N:= Query('SELECT 1 FROM symbols WHERE file_id = :a AND name = :b COLLATE NOCASE AND ' +
                'kind NOT IN (''param'', ''local_var'') AND COALESCE(parent_id, 0) <> :c LIMIT 1', [FFileId, Named, FClassId]);
              try
                if not N.Eof then
                  Refuse(xsrNamesSourceUnit, '%s names %s, which the index does not resolve and %s declares: the new unit %s ' +
                    'cannot use that unit back (%s)', [M.Name, Named, ExtractFileName(FPath), FReq.BaseUnit, Place(Line)]);
              finally
                N.Free;
              end;
            end;
            Q.Next;
          end;
        finally
          Q.Free;
        end;
      end;
    end;
  finally
    Pulled.Free;
  end;
end;

{ The routine whose implementation holds pLine, '' when none does. }
function TXsPlanner.RoutineAt(pLine: Integer): string;
begin
  Result:= '';
  var Q:= Query('SELECT qualified_name FROM symbols WHERE COALESCE(impl_file_id, file_id) = :a AND impl_start_line <= :b ' +
    'AND impl_end_line >= :c ORDER BY impl_end_line - impl_start_line LIMIT 1', [FFileId, pLine, pLine]);
  try
    if not Q.Eof then Result:= Q.Fields[0].AsString;
  finally
    Q.Free;
  end;
end;

{ A pulled private or protected member used in the class's unit outside the class's own declaration and
  implementations: in the class's unit it was visible there, declared in another unit it is not. }
procedure TXsPlanner.CheckVisibility;
begin
  for var M in FMembers do
  begin
    if not M.Pulled or not (M.IsPrivate or ContainsText(M.Visibility, 'protected')) then Continue;
    var Q:= Query('SELECT r.start_line FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id WHERE r.file_id = :a AND ' +
      '(r.symbol_id = :b OR c.target_symbol_id = :c) ORDER BY r.start_line', [FFileId, M.Id, M.Id]);
    try
      while not Q.Eof do
      begin
        var Line:= Q.Fields[0].AsInteger;
        var Inside:= InRange(Line, FStartLine, FEndLine);
        for var S in FMembers do
          if (S.ImplLine > 0) and InRange(Line, S.ImplLine, S.ImplEnd) then Inside:= True;
        if not Inside then
        begin
          var Where:= RoutineAt(Line);
          Refuse(xsrVisibilityNarrows, '%s is %s and %s uses it outside %s (%s); declared in %s it would not be visible there',
            [M.Name, M.Visibility, if Where <> '' then Where else 'the unit', FName, Place(Line), FReq.BaseUnit]);
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
end;

{ One whole-line change of a file (ChangeOf's result) as a guarded edit of the plan. }
procedure TXsPlanner.AddLineChange(const pPath, pBefore, pAfter: string);
begin
  const Eol = #10; { counted over LF: a file may mix its line ends, and the writer keeps the end of each line }
  var Ch:= ChangeOf(pBefore.Replace(CCrLf, Eol), pAfter.Replace(CCrLf, Eol), Eol);
  if (Ch.Before = '') and (Ch.After = '') then Exit;
  var E:= Default(TTextEdit);
  E.FilePath:= pPath;
  E.AtomGroup:= CGroupPrefix + FQName;
  E.Text:= Ch.After.Replace(Eol, CCrLf);
  if Ch.Before = '' then
  begin
    E.Kind:= tekInsertLines;
    E.Line:= Ch.Line - 1;
  end
  else
  begin
    var Old:= Ch.Before.Split([Eol]);
    E.Kind:= tekReplaceLines;
    E.Line:= Ch.Line;
    E.EndLine:= Ch.Line + High(Old);
    E.ExpectText:= Old[0];
  end;
  FEdits.Add(E);
end;

{ The project's main source: a .dpr is itself, a .dproj names it in <MainSource>. }
function MainSourceOf(const pProject: string): string;
begin
  Result:= pProject;
  if not SameText(ExtractFileExt(pProject), '.dproj') then Exit;
  var M:= TNameRegEx.Match(TSourceFile.ReadAllText(pProject), '<MainSource>\s*([^<]+?)\s*</MainSource>', [roIgnoreCase]);
  Result:= if M.Success then TPath.Combine(ExtractFilePath(pProject), M.Groups[1].Value) else ChangeFileExt(pProject, '.dpr');
end;

procedure TXsPlanner.PlanRegistration(const pUnitPath: string);
begin
  var Proj:= ExpandFileName(FReq.Project);
  var Main:= MainSourceOf(Proj);
  if not TFile.Exists(Main) then Refuse(xsrUnparsedShape, 'the project''s main source %s is not on disk', [Main]);
  var Dpr:= TSourceFile.ReadAllText(Main);
  var DprEol:= if Dpr.Contains(CCrLf) then CCrLf else #10;
  var NewDpr: string;
  if not AddToDprUses(Dpr, FReq.BaseUnit, ExtractRelativePath(ExtractFilePath(Main), pUnitPath), DprEol, NewDpr) then
    Refuse(xsrUnparsedShape, '%s has no uses clause to register %s in', [ExtractFileName(Main), FReq.BaseUnit]);
  AddLineChange(Main, Dpr, NewDpr);
  if not SameText(ExtractFileExt(Proj), '.dproj') then Exit;
  var Dproj:= TSourceFile.ReadAllText(Proj);
  var NewDproj: string;
  if not AddDprojReference(Dproj, ExtractRelativePath(ExtractFilePath(Proj), pUnitPath), if Dproj.Contains(CCrLf) then CCrLf else #10,
    NewDproj) then
    Refuse(xsrUnparsedShape, '%s has neither a DCCReference nor </Project>', [ExtractFileName(Proj)]);
  AddLineChange(Proj, Dproj, NewDproj);
end;

{ The pulled routines' implementations as lines for another unit (the class qualifier renamed to TBase, a blank line
  after each), and the edits that delete them (and the blank line after each) from the class's unit. }
function TXsPlanner.PullImplementations: TArray<string>;
begin
  var Lines:= TList<string>.Create;
  var Gone:= TList<Integer>.Create;
  try
    var HeaderRx:= TRegEx.Create(NamePattern('^(class\s+)?(function|procedure|constructor|destructor)\b'), [roIgnoreCase]);
    for var M in FMembers do
    begin
      if not M.Pulled or not M.IsRoutine or (M.ImplLine = 0) then Continue;
      var QL, QC: Integer;
      if not ImplQualifier(M, QL, QC) then
        Refuse(xsrUnparsedShape, 'the implementation header of %s is not `%s.%s` (%s)', [M.Name, FName, M.Name, Place(M.ImplLine)]);
      if not HeaderRx.IsMatch(Trim(LineText(M.ImplLine, True))) or not SameText(Trim(LineText(M.ImplEnd, True)), 'end;') then
        Refuse(xsrUnparsedShape, 'the implementation of %s does not stand on its own lines (%s)', [M.Name, Place(M.ImplLine)]);
      for var L:= M.ImplLine to M.ImplEnd do
      begin
        if FSrc.CondAt[L] or FSrc.DirAt[L] then
          Refuse(xsrUnparsedShape, '%s holds a compiler directive inside %s', [Place(L), M.Name]);
        var Text:= TrimRight(LineText(L, False));
        if L = QL then Text:= Copy(Text, 1, QC - 1) + FReq.BaseName + Copy(Text, QC + Length(FName), MaxInt);
        Lines.Add(Text);
        Gone.Add(L);
      end;
      Lines.Add('');
      { the blank line after the implementation goes with it }
      if (M.ImplEnd < High(FSrc.Starts)) and (Trim(LineText(M.ImplEnd + 1, False)) = '') then Gone.Add(M.ImplEnd + 1);
    end;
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
    Result:= Lines.ToArray;
  finally
    Gone.Free;
    Lines.Free;
  end;
end;

{ The text with pNew inserted as lines in front of 0-based line pAt (a blank line first when the line before is not blank). }
function WithLines(const pText, pEol: string; pAt: Integer; const pNew: TArray<string>): string;
begin
  var L:= TStringList.Create;
  try
    L.LineBreak:= pEol;
    L.Text:= pText;
    L.TrailingLineBreak:= EndsStr(pEol, pText);
    var At:= pAt;
    if (At > 0) and (Trim(L[At - 1]) <> '') then
    begin
      L.Insert(At, '');
      Inc(At);
    end;
    for var I:= 0 to High(pNew) do L.Insert(At + I, pNew[I]);
    Result:= L.Text;
  finally
    L.Free;
  end;
end;

{ The 0-based line index of the pOffset-th character of pText. }
function LineIndexAt(const pText: string; pOffset: Integer): Integer;
begin
  Result:= 0;
  for var I:= 1 to pOffset do
    if pText[I] = #10 then Inc(Result);
end;

{ The new unit's text, the class's unit's edits (heritage, pulled declarations and implementations out, the uses
  entry) and, with a project, its registration. }
procedure TXsPlanner.PlanBaseUnit(var pPlan: TExtractSuperclassPlan);
begin
  var IfUses:= InterfaceUsesUnits(FSrc.Masked);
  var ImplUses: TArray<string>:= nil;
  for var U in AllUsesUnits(FSrc.Masked) do
    if not MatchText(U, IfUses) then ImplUses:= ImplUses + [U];
  var SB:= TStringBuilder.Create;
  try
    SB.Append('unit ').Append(FReq.BaseUnit).Append(';').Append(FEol).Append(FEol).Append('interface').Append(FEol).Append(FEol);
    if Length(IfUses) > 0 then
      SB.Append('uses').Append(FEol).Append('  ').Append(string.Join(', ', IfUses)).Append(';').Append(FEol).Append(FEol);
    SB.Append('type').Append(FEol).Append(string.Join(FEol, BaseLines)).Append(FEol);
    SB.Append('implementation').Append(FEol).Append(FEol);
    if Length(ImplUses) > 0 then
      SB.Append('uses').Append(FEol).Append('  ').Append(string.Join(', ', ImplUses)).Append(';').Append(FEol).Append(FEol);
    for var Line in PullImplementations do SB.Append(Line).Append(FEol);
    SB.Append('end.').Append(FEol);
    pPlan.BaseUnit:= FReq.BaseUnit;
    pPlan.BaseUnitPath:= TPath.Combine(ExtractFilePath(FPath), FReq.BaseUnit + '.pas');
    pPlan.BaseUnitText:= SB.ToString;
  finally
    SB.Free;
  end;
  var WithUses: string;
  if not AddToSectionUses(FSrc.Text, FEol, FStartLine, FReq.BaseUnit, WithUses) then
    Refuse(xsrUnparsedShape, '%s has no uses clause to take %s', [ExtractFileName(FPath), FReq.BaseUnit]);
  AddLineChange(FPath, FSrc.Text, WithUses);
  if FReq.Project <> '' then PlanRegistration(pPlan.BaseUnitPath);
end;

{ An EXISTING unit of the index takes TBase: a type block in front of its implementation, the pulled bodies in front of
  its initialization / finalization or end., the uses it lacks; the class's unit uses it. Every edit is computed against the
  file as it is, so the edits of one file never overlap. }
{ Adds the unit(s) (name and qualified name, lower case) that declare symbol pSymbol. }
procedure TXsPlanner.AddUnitsOfSymbol(pSet: TDictionary<string, Boolean>; pSymbol: Int64);
begin
  var Q:= Query('SELECT u.name, COALESCE(u.qualified_name, '''') FROM symbols s JOIN symbols u ON u.file_id = s.file_id ' +
    'AND u.kind = ''unit'' WHERE s.id = :a', [pSymbol]);
  try
    while not Q.Eof do
    begin
      pSet.AddOrSetValue(LowerCase(Q.Fields[0].AsString), True);
      if Q.Fields[1].AsString <> '' then pSet.AddOrSetValue(LowerCase(Q.Fields[1].AsString), True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The units the references on lines pLo..pHi of the class's unit are declared in. A reference the index could not bind
  (no target, no library name) counts every unit that declares a symbol of that name: the planner never drops a use it
  cannot rule out. }
procedure TXsPlanner.AddUnitsOfRange(pSet: TDictionary<string, Boolean>; pLo, pHi: Integer);
begin
  if pLo = 0 then Exit;
  var Q:= Query('SELECT r.name_text, COALESCE(NULLIF(c.target_symbol_id, 0), r.symbol_id, 0) AS t, ' +
    'COALESCE(r.external_target, '''') AS ext FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id ' +
    'WHERE r.file_id = :a AND r.start_line BETWEEN :b AND :c', [FFileId, pLo, pHi]);
  try
    while not Q.Eof do
    begin
      var T:= Q.Fields[1].AsLargeInt;
      if T <> 0 then AddUnitsOfSymbol(pSet, T)
      else if Q.Fields[2].AsString = '' then
      begin
        var N:= Query('SELECT DISTINCT u.name, COALESCE(u.qualified_name, '''') FROM symbols s JOIN symbols u ON u.file_id = s.file_id ' +
          'AND u.kind = ''unit'' WHERE s.name = :a COLLATE NOCASE', [Q.Fields[0].AsString]);
        try
          while not N.Eof do
          begin
            pSet.AddOrSetValue(LowerCase(N.Fields[0].AsString), True);
            if N.Fields[1].AsString <> '' then pSet.AddOrSetValue(LowerCase(N.Fields[1].AsString), True);
            N.Next;
          end;
        finally
          N.Free;
        end;
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ pDecl: the units the pulled declarations (and the new base's ancestors) need; pBody: the units only a pulled body needs. }
procedure TXsPlanner.CollectPulledUnits(pDecl, pBody: TDictionary<string, Boolean>);
begin
  for var A in FAncestors do
    if A.SymbolId <> 0 then AddUnitsOfSymbol(pDecl, A.SymbolId);
  for var M in FMembers do
    if M.Pulled then
    begin
      AddUnitsOfRange(pDecl, M.StartLine, M.EndLine);
      if M.IsRoutine then AddUnitsOfRange(pBody, M.ImplLine, M.ImplEnd);
    end;
end;

{ True when the pulled declarations may need a unit the index does not know (a library unit): an ancestor outside the
  index, or a reference on a pulled declaration line that binds to nothing and is not a built-in type name. A pulled
  declaration that names only built-ins and project symbols needs no library unit; a body may (that is the
  implementation uses). }
function TXsPlanner.DeclNeedsUnknownUnit: Boolean;
begin
  Result:= False;
  for var A in FAncestors do
    if A.SymbolId = 0 then Exit(True);
  for var M in FMembers do
  begin
    if not M.Pulled or (M.StartLine = 0) then Continue;
    var Q:= Query('SELECT r.name_text, COALESCE(NULLIF(c.target_symbol_id, 0), r.symbol_id, 0), COALESCE(r.external_target, '''') ' +
      'FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id WHERE r.file_id = :a AND r.start_line BETWEEN :b AND :c',
      [FFileId, M.StartLine, M.EndLine]);
    try
      while not Q.Eof do
      begin
        if (Q.Fields[1].AsLargeInt = 0) and not MatchText(Q.Fields[0].AsString, CBuiltinTypes)
          and not Q.Fields[2].AsString.StartsWith('System.@intrinsic', True) then Exit(True);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
end;

procedure TXsPlanner.PlanExistingUnit(var pPlan: TExtractSuperclassPlan);
begin
  var Tgt:= TMaskedSource.Create(FTargetPath);
  try
    var Eol:= if Tgt.Text.Contains(CCrLf) then CCrLf else #10;
    var T0:= Tgt.Text;
    var Impl:= TRegEx.Match(Tgt.Masked, NamePattern('^[ \t]*implementation\b'), [roIgnoreCase, roMultiLine]);
    if not Impl.Success then Refuse(xsrUnparsedShape, '%s has no implementation section', [ExtractFileName(FTargetPath)]);
    var ImplIdx:= LineIndexAt(Tgt.Masked, Impl.Index);
    var Stop:= TRegEx.Match(Tgt.Masked, NamePattern('^[ \t]*(initialization|finalization)\b'), [roIgnoreCase, roMultiLine]);
    if not Stop.Success or (Stop.Index < Impl.Index) then
    begin
      Stop:= TNameRegEx.Match('', 'x');
      var Last:= TNameRegEx.Matches(Tgt.Masked, '^[ \t]*end[ \t]*\.', [roIgnoreCase, roMultiLine]);
      if Last.Count > 0 then Stop:= Last[Last.Count - 1];
    end;
    if not Stop.Success then Refuse(xsrUnparsedShape, '%s has no `end.`', [ExtractFileName(FTargetPath)]);
    var StopIdx:= LineIndexAt(Tgt.Masked, Stop.Index);
    { the uses it lacks }
    var SrcIf:= InterfaceUsesUnits(FSrc.Masked);
    var TgtIf:= InterfaceUsesUnits(Tgt.Masked);
    var TgtAll:= AllUsesUnits(Tgt.Masked);
    var AddIf: TArray<string>:= nil;
    var AddImpl: TArray<string>:= nil;
    { only the project units the pulled code references (a library unit cannot be ruled out: it stays) }
    var NeedDecl:= TDictionary<string, Boolean>.Create;
    var NeedBody:= TDictionary<string, Boolean>.Create;
    try
      CollectPulledUnits(NeedDecl, NeedBody);
      var UnknownInDecl:= DeclNeedsUnknownUnit;
      for var U in SrcIf do
      begin
        var Known:= UnitFileId(U) <> 0;
        var InDecl:= if Known then NeedDecl.ContainsKey(LowerCase(U)) else UnknownInDecl;
        var InBody:= not Known or NeedBody.ContainsKey(LowerCase(U));  { a library unit a body may need cannot be ruled out }
        if SameText(U, FReq.BaseUnit) or MatchText(U, TgtIf) or not (InDecl or InBody) then Continue;
        if not InDecl then
        begin
          if not MatchText(U, TgtAll) then AddImpl:= AddImpl + [U];
        end
        else if MatchText(U, TgtAll) then
          Refuse(xsrUnparsedShape, '%s lists %s in its implementation uses and the pulled declarations need it in the interface: ' +
            'move it to the interface uses first', [ExtractFileName(FTargetPath), U])
        else AddIf:= AddIf + [U];
      end;
      for var U in AllUsesUnits(FSrc.Masked) do
      begin
        var Needed:= (UnitFileId(U) = 0) or NeedDecl.ContainsKey(LowerCase(U)) or NeedBody.ContainsKey(LowerCase(U));
        if Needed and not MatchText(U, SrcIf) and not SameText(U, FReq.BaseUnit) and not MatchText(U, TgtAll) then AddImpl:= AddImpl + [U];
      end;
    finally
      NeedBody.Free;
      NeedDecl.Free;
    end;
    CheckTargetCycles(AddIf);
    var Bodies:= PullImplementations;
    AddLineChange(FTargetPath, T0, WithLines(T0, Eol, ImplIdx, ['type'] + BaseLines));
    if Length(Bodies) > 0 then AddLineChange(FTargetPath, T0, WithLines(T0, Eol, StopIdx, Bodies));
    var NewText: string;
    var WithUses:= T0;
    for var U in AddImpl do
    begin
      if not AddToSectionUses(WithUses, Eol, ImplIdx + 2, U, NewText) then
        Refuse(xsrUnparsedShape, '%s has no place for %s in its implementation uses', [ExtractFileName(FTargetPath), U]);
      WithUses:= NewText;
    end;
    AddLineChange(FTargetPath, T0, WithUses);
    WithUses:= T0;
    for var U in AddIf do
    begin
      if not AddToSectionUses(WithUses, Eol, 1, U, NewText) then
        Refuse(xsrUnparsedShape, '%s has no place for %s in its interface uses', [ExtractFileName(FTargetPath), U]);
      WithUses:= NewText;
    end;
    AddLineChange(FTargetPath, T0, WithUses);
  finally
    Tgt.Free;
  end;
  pPlan.BaseUnit:= FReq.BaseUnit;
  pPlan.BaseUnitPath:= FTargetPath;
  if not MatchText(FReq.BaseUnit, InterfaceUsesUnits(FSrc.Masked)) then
  begin
    var Own: string;
    if not AddToSectionUses(FSrc.Text, FEol, FStartLine, FReq.BaseUnit, Own) then
      Refuse(xsrUnparsedShape, '%s has no uses clause to take %s', [ExtractFileName(FPath), FReq.BaseUnit]);
    AddLineChange(FPath, FSrc.Text, Own);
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
  var Other:= FReq.BaseUnit <> '';
  if Other then CheckBaseUnit;
  LoadMembers;
  LoadAncestors;
  CheckMemberShape;
  CheckFormStreaming;
  CheckOwnScope;
  CheckInterfaces;
  CheckUses(True);
  CheckUses(False);
  CheckUnreadPrivates;
  if Other then
  begin
    CheckSourceUnitNames;
    CheckVisibility;
  end;
  PlanHeritage(pPlan);
  PlanDeletes;
  if Other and (FTargetPath <> '') then PlanExistingUnit(pPlan)
  else if Other then PlanBaseUnit(pPlan)
  else
  begin
    PlanBase;
    PlanImplHeaders;
  end;
  for var M in FMembers do
    if M.Pulled and not MatchText(M.Name, pPlan.Pulled) then pPlan.Pulled:= pPlan.Pulled + [M.Name];
  var Own:= FPath;
  FEdits.Sort(TComparer<TTextEdit>.Construct(
    function(const pA, pB: TTextEdit): Integer
    begin
      { the class's file first, then the project files; in a file by line and column }
      Result:= CompareValue(Ord(not SameText(pA.FilePath, Own)), Ord(not SameText(pB.FilePath, Own)));
      if Result = 0 then Result:= CompareText(pA.FilePath, pB.FilePath);
      if Result = 0 then Result:= CompareValue(pA.Line, pB.Line);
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
        Result.BaseUnit:= '';
        Result.BaseUnitPath:= '';
        Result.BaseUnitText:= '';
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
      if pPlan.BaseUnitText <> '' then
        SB.Append(CCrLf).AppendFormat('create %s: unit %s (%d lines)', [ExtractFileName(pPlan.BaseUnitPath), pPlan.BaseUnit,
          Length(pPlan.BaseUnitText.Split([#10])) - 1])
      else if pPlan.BaseUnit <> '' then
        SB.Append(CCrLf).AppendFormat('into the existing unit %s (%s)', [pPlan.BaseUnit, ExtractFileName(pPlan.BaseUnitPath)]);
      for var E in pPlan.Edits do
      begin
        var F:= ExtractFileName(E.FilePath);
        SB.Append(CCrLf);
        case E.Kind of
          tekInsertLines:
            SB.AppendFormat('insert %s after %d: "%s"', [F, E.Line, E.Text.Replace(CCrLf, '\n')]);
          tekDeleteLines:
            SB.AppendFormat('delete %s %d-%d', [F, E.Line, E.EndLine]);
          tekReplaceLines:
            SB.AppendFormat('replace %s %d-%d: "%s"', [F, E.Line, E.EndLine, E.Text.Replace(CCrLf, '\n')]);
          tekInsertInLine:
            SB.AppendFormat('insert %s:%d:%d "%s"', [F, E.Line, E.Col, E.Text]);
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
