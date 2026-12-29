unit DRagLint.Refactor.CreateOverload;

// ---------------------------------------------------------------------------
// create-overload, engine slice (2.1 wave, refactoring track F14): the PLAN only. Nothing here writes a file; the
// verb, the compile gate and --apply come in F15.
//
// "Add an overload of routine R with parameter list S whose body calls R." Two shapes: (a) fewer parameters, the body
// passes the values the user gives for the rest; (b) other parameter types, the body converts with a call the user
// types (IntOf(S)), accepted only when the index proves the call returns the parameter's type. The plan adds
// `overload;` to R's declaring header when it lacks one, declares the new routine after R's declaration and
// implements it after R's implementation, as guarded TTextEdits of one atomic group. Anything the index cannot prove
// is REFUSED with a named reason (TCreateOverloadRefusal); the planner never guesses.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Refactor.TextEdit;

type
  /// <summary>Why a create-overload plan was refused; corNone = planned.</summary>
  /// <remarks>
  /// Each value has a stable code (CreateOverloadRefusalCode) that a verb prints and a test asserts.
  /// corBadRequest: the request is invalid (an unreadable parameter list, a wrong argument count, a var / out
  /// parameter given anything but a new var / out parameter of its type, a destructor, an empty argument with no new
  /// parameter of that name). corNoTarget / corAmbiguousTarget: no routine, or several (an overload set: add /N,
  /// N = the parameter count). corStaleFile: a file the plan edits or reads changed since it was indexed.
  /// corOverloadCollision: the new parameter list equals one of the overload set's (the routine itself, a sibling of
  /// that name in its class or unit, or a routine of that name in an ancestor class the index holds; 2.2: the walk
  /// goes on in the library index, when given, for an ancestor or interface the project index does not hold).
  /// corPublishedMethod: a published method, a method of an unlabelled section of a class with an ancestor (it may be
  /// published under $M+), or a method a .dfm binds as an event handler. corMessageMethod: a message method.
  /// corInterfaceMethod: declared in an interface, linked to one by dispatch edges, or named by an interface its class
  /// implements (or an implemented interface the index does not hold). corOverrideFamily: a virtual / override
  /// family of more than one member, or one the index cannot see whole. corExternal: an external routine.
  /// corAmbiguousCall: an existing call of the overload set the new routine would also accept with the same types
  /// (E2251), a call the plan cannot prove stays where it is, an unresolved reference of the name, the routine taken
  /// as a value, or a body call that could resolve to the new routine itself. corUnprovenConversion: a body argument
  /// the index cannot prove has the parameter's type. corUnparsedSite: a header or call the planner cannot read with
  /// certainty (generic, an implementation header without its parameter list, a one-line routine).
  /// corOutsideRoots: a header lies outside the request's Roots. corUnreadBranch: the name stands in a branch of a
  /// conditional that the index did not read, in a unit that can reach the routine.
  /// </remarks>
  TCreateOverloadRefusal = (corNone, corBadRequest, corNoTarget, corAmbiguousTarget, corStaleFile,
    corOverloadCollision, corPublishedMethod, corMessageMethod, corInterfaceMethod, corOverrideFamily, corExternal,
    corAmbiguousCall, corUnprovenConversion, corUnparsedSite, corOutsideRoots, corUnreadBranch);

  /// <summary>One create-overload request.</summary>
  /// <remarks>Default(TCreateOverloadRequest) plus Target, NewParams and Args is a complete request.</remarks>
  TCreateOverloadRequest = record
    /// <summary>The existing routine's qualified name (unit.class.method or unit.routine); a suffix /N picks the
    /// overload with N parameters, `(Integer, string)` the one with these types.</summary>
    Target: string;
    /// <summary>1-based line of the routine's heading or of its body, for an overload; 0 = not given.</summary>
    Line: Integer;
    /// <summary>The new routine's parameter list as declared, without parentheses, e.g. 'const S: string';
    /// '' = no parameters.</summary>
    NewParams: string;
    /// <summary>One entry per parameter of the existing routine, in order: the expression the new body passes for
    /// it. '' = the new parameter of the same name. A value (literal, constant, nil), a new parameter of exactly the
    /// same type, a typecast to the parameter's type, or a call of a function the index declares with exactly that
    /// result type.</summary>
    Args: TArray<string>;
    /// <summary>Folders the plan may edit; empty = no bound.</summary>
    Roots: TArray<string>;
    /// <summary>The platform library index; nil = only the project index proves conversion calls, and every
    /// unresolved reference of the routine's name refuses.</summary>
    LibraryStore: ISymbolStore;
    /// <summary>The folders of the project's search path, where a unit outside the index is looked for; empty = no project is known.</summary>
    SearchPath: TArray<string>;
  end;

  /// <summary>One existing call of the overload set the plan checked.</summary>
  TCreateOverloadSite = record
    /// <summary>The file.</summary>
    FilePath: string;
    /// <summary>1-based line of the routine's name.</summary>
    Line: Integer;
  end;

  /// <summary>The result of PlanCreateOverload: the edits, or the refusal.</summary>
  /// <remarks>When Refusal is not corNone, Edits and CallSites are empty and Reason names the blocker with a file
  /// name and line. Every edit carries ExpectText (the stale-position guard) and the same AtomGroup
  /// 'create-overload:&lt;Target&gt;', so an applier writes all of them or none.</remarks>
  TCreateOverloadPlan = record
    /// <summary>The request's Target, as given.</summary>
    Target: string;
    /// <summary>corNone = planned.</summary>
    Refusal: TCreateOverloadRefusal;
    /// <summary>Why it was refused; '' when planned.</summary>
    Reason: string;
    /// <summary>The existing routine's parameter list, rendered: '(N: Integer)' or '()'.</summary>
    Existing: string;
    /// <summary>The new routine's parameter list, rendered the same way.</summary>
    NewList: string;
    /// <summary>The call the new body makes, e.g. 'Put(IntOf(S))'.</summary>
    BodyCall: string;
    /// <summary>The existing calls of the overload set the plan proved unaffected.</summary>
    CallSites: TArray<TCreateOverloadSite>;
    /// <summary>The edits, sorted by file and line.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>One line for each used unit that was found nowhere, so that its calls are unknown.</summary>
    NotSeen: TArray<string>;
    /// <summary>True when the plan was refused.</summary>
    /// <returns>Refusal &lt;&gt; corNone.</returns>
    function Refused: Boolean;
  end;

/// <summary>Plans one create-overload: reads the index and the source files, writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with corNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan, or a refusal with its reason.</returns>
/// <remarks>Only CERTAIN call edges count as calls; an unresolved reference of the name refuses. An existing call is
/// proved to stay where it is when its argument count is outside the new routine's arity, or when at a position
/// whose types differ its argument is a variable or parameter the index types as the old parameter's type, or a
/// literal the new parameter's type cannot take. The new routine's own call is proved not to resolve to itself the
/// same way. Not thread-safe per store connection.</remarks>
function PlanCreateOverload(const pStore: ISymbolStore; const pRequest: TCreateOverloadRequest): TCreateOverloadPlan;

/// <summary>The stable code of a refusal, e.g. 'ambiguous-call'.</summary>
/// <param name="pRefusal">The refusal.</param>
/// <returns>The code; 'none' for corNone.</returns>
function CreateOverloadRefusalCode(pRefusal: TCreateOverloadRefusal): string;

/// <summary>A deterministic text form of a plan, for golden tests and the plan print.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>CRLF-separated lines; files are named without their folder, line breaks inside an edit as \n.</returns>
function RenderCreateOverloadPlan(const pPlan: TCreateOverloadPlan): string;

implementation

uses
  System.Character,
  DRagLint.Core.DelphiName, DRagLint.Core.Encoding,
  System.SysUtils, System.StrUtils, System.Math, System.IOUtils, System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Refactor.RedundantCast, DRagLint.Refactor.TextScan, DRagLint.Refactor.ChangeSignature.Family, DRagLint.Refactor.UnitGap, DRagLint.Storage.SQLite;

const
  CRoutineKinds = '''method'',''function'',''procedure'',''constructor'',''destructor''';
  CMaxHeritageDepth = 32;     // a heritage walk deeper than this is a cycle in the index, not a real hierarchy
  CHeaderScanChars  = 4000;   // how far past its first line a header's name, result type or directives may lie
  CArgSep           = ', ';
  NAME_STRING       = 'string';
  { two names of one type in every platform (E2004 when only they differ); TDateTime, Real, ByteBool and WideString are types of their own }
  SAME_TYPES: array[0..12, Boolean] of string = (('longint', 'integer'), ('int32', 'integer'), ('fixedint', 'integer'), ('longword', 'cardinal'),
    ('uint32', 'cardinal'), ('fixeduint', 'cardinal'), ('uint8', 'byte'), ('int8', 'shortint'), ('uint16', 'word'), ('int16', 'smallint'),
    ('unicodestring', NAME_STRING), ('pwidechar', 'pchar'), ('widechar', 'char'));
  CParamSep         = '; ';
  CCrLf             = #13#10;
  CBodyIndent       = '  ';
  CFamNum           = 'num';
  CFamStr           = 'str';
  CFamBool          = 'bool';
  { routine directives a declaring header may carry after its first ';' }
  CDirectives: array[0..25] of string = ('overload', 'virtual', 'dynamic', 'override', 'abstract', 'reintroduce',
    'static', 'inline', 'stdcall', 'cdecl', 'register', 'pascal', 'safecall', 'winapi', 'deprecated', 'platform',
    'library', 'experimental', 'final', 'message', 'dispid', 'assembler', 'varargs', 'external', 'forward', 'export');
  { RTL interfaces a project index without a library does not hold, and their members }
  CWellKnownInterfaces: array[0..2] of string = ('IInterface', 'IUnknown', 'IDispatch');
  CWellKnownMembers: array[0..6] of string = ('QueryInterface', '_AddRef', '_Release', 'GetTypeInfoCount',
    'GetTypeInfo', 'GetIDsOfNames', 'Invoke');

type
  /// <summary>One parameter as declared.</summary>
  TCoParam = record
    Modifier: string;     // '', const, var, out, constref
    Name: string;
    TypeText: string;     // '' = untyped (var X)
    DefaultText: string;  // '' = no default
    Group: Integer;       // items of one declaration group (A, B: Integer) share it
  end;
  TCoParams = TArray<TCoParam>;

  /// <summary>One argument of a call or one segment of a list: offsets of its first and last character.</summary>
  TCoSpan = TTextSpan;

  /// <summary>A routine header found in a source.</summary>
  TCoHeader = record
    Path: string;
    NameStart: Integer;   // 1-based offset of the name
    NameEnd: Integer;     // offset one past it
    Open: Integer;        // offset of '('; 0 = the header has no parameter list
    Close: Integer;       // offset of the matching ')'
    LastSemi: Integer;    // offset of the ';' that ends the header's last directive
    OverloadAt: Integer;  // offset of the ';' that `overload;` follows: the compiler takes it before `inline` and `static`, not after them
    ResultText: string;   // ': Integer', or '' for a procedure / constructor
    HasOverload: Boolean;
    IsStatic: Boolean;    // a class method of a record must be static, and so must its overload
    Items: TCoParams;
  end;

  /// <summary>A routine the new parameter list must differ from.</summary>
  TCoSetMember = record
    Id: Int64;
    QName: string;
    Path: string;
    Line: Integer;
    Items: TCoParams;
    InSet: Boolean;       // True: the routine or a sibling (its calls are checked); False: an ancestor's routine
  end;

  /// <summary>One certain call of a member of the overload set.</summary>
  TCoSite = record
    Path: string;
    FileId: Int64;
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
    Member: Integer;      // index into the set
  end;

  /// <summary>Raised inside the planner to stop with a refusal; never leaves PlanCreateOverload.</summary>
  ECoRefused = class(Exception)
  public
    Why: TCreateOverloadRefusal;
    constructor Create(pWhy: TCreateOverloadRefusal; const pReason: string);
  end;

  /// <summary>What a type name stands for: the compiler sees through `TStDate = Integer`, a list with the other name is the same list.</summary>
  /// <remarks>A name is looked up in the unit it stands in, then in the units that one uses, the last one first. `type Integer` is a type
  /// of its own. NativeInt is Integer or Int64 by platform and stays itself: the build of the plan decides.</remarks>
  TTypeNames = class
  strict private
    FConns: TArray<TFDConnection>;
    FUses: TDictionary<string, TArray<string>>;
    function UsesOf(const pPath: string): TArray<string>;
    function Rank(const pHome, pPath, pOwner: string): Integer;
    function Target(const pName: string; var pPath: string): string;
  public
    constructor Create(const pConns: TArray<TFDConnection>);
    destructor Destroy; override;
    /// <summary>The compared form of the type text pType of the file pPath, aliases followed to their end.</summary>
    function Key(const pType, pPath: string): string;
    /// <summary>True when both texts name one type.</summary>
    function Same(const pType, pPath, pOther, pOtherPath: string): Boolean;
    /// <summary>What Delphi compares to tell two overloads apart at one position: const / constref / none are one passing class,
    /// var / out another.</summary>
    function ParamKey(const pP: TCoParam; const pPath: string): string;
    /// <summary>ParamKey of every parameter, in order.</summary>
    function ListKey(const pItems: TCoParams; const pPath: string): string;
  end;

  /// <summary>One planning run. Owns the source cache; reads the index through one connection.</summary>
  TOverloadPlanner = class  // dl:ok god-class@93be, high-response@93be -- REVIEWED 2026-12-20 F14: one planning run (index reads, header/call parsing, proofs, edit building) sharing one source cache and one refusal path; the same shape as TSigPlanner / TNarrowPlanner
  strict private
    FStore: ISymbolStore;
    FConn: TFDConnection;
    FLibConn: TFDConnection;  // the library index's connection; nil without one (2.2 F14: the heritage walk goes on there)
    FReq: TCreateOverloadRequest;
    FSources: TObjectDictionary<string, TMaskedSource>;
    FReadFiles: TDictionary<string, string>;
    FEdits: TList<TTextEdit>;
    FClosure: TCsUnitClosure;
    FTypes: TTypeNames;
    FNotSeen: TArray<string>;  // dl:ok referenced-never-set@ed07 -- WhyBlocked fills it through its var parameter
    FWalked: TDictionary<string, Boolean>; { the types WalkHeritage has judged }
    FGroup: string;
    { the target }
    FId: Int64;
    FName: string;
    FKind: string;
    FGeneric: string;
    FTarget: TCsMember;
    FDecl: TCoHeader;
    FImpl: TCoHeader;
    FImplOnly: Boolean;
    { the overload set, then the ancestors' routines of that name }
    FSet: TArray<TCoSetMember>;
    { the new routine }
    FNew: TCoParams;
    FBodyArgs: TArray<string>;
    FSelfSafe: Boolean;
    function Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
    function Source(const pPath: string): TMaskedSource;
    function UnderRoots(const pPath: string): Boolean;
    function NewIndex(const pName: string): Integer;
    procedure FindTarget;
    procedure CheckTarget;
    procedure CheckPublished;
    procedure AddAncestorRoutines(pConn: TFDConnection; pClassId: Int64);
    procedure WalkHeritage(pConn: TFDConnection; const pHeritage: string; pDepth: Integer; pIsInterface: Boolean);
    function ReadHeader(const pPath: string; pLine: Integer): TCoHeader;
    procedure ReadHeaders;
    procedure ParseRequest;
    function ReturnTypes(const pFunc: string): TArray<string>;
    function BodyArg(pIndex: Integer; out pStrict: Boolean): string;
    procedure LoadSet;
    procedure CheckCollision;
    procedure CheckNamesakes(const pSites: TArray<TCoSite>);
    procedure CheckSelfCall;
    function CollectSites: TArray<TCoSite>;
    function SymbolTypeAt(pFileId: Int64; pLine, pCol: Integer): string;
    function ArgStays(pSrc: TMaskedSource; const pSite: TCoSite; const pArg: TCoSpan; const pOld, pNew: TCoParam): Boolean;
    procedure CheckSite(const pSite: TCoSite);
    procedure CheckUnresolved;
    procedure AddLineEdit(pSrc: TMaskedSource; const pPath: string; pLine: Integer; const pText: string);
    procedure PlanEdits(const pBodyCall: string);
    procedure CheckFresh;
  public
    constructor Create(const pStore: ISymbolStore; const pReq: TCreateOverloadRequest);
    destructor Destroy; override;
    procedure Run(var pPlan: TCreateOverloadPlan);
  end;

constructor ECoRefused.Create(pWhy: TCreateOverloadRefusal; const pReason: string);
begin
  inherited Create(pReason);
  Why:= pWhy;
end;

{ Stops the plan with a refusal. }
procedure Refuse(pWhy: TCreateOverloadRefusal; const pFmt: string; const pArgs: array of const); noreturn;
begin
  raise ECoRefused.Create(pWhy, Format(pFmt, pArgs));
end;

function TCreateOverloadPlan.Refused: Boolean;
begin
  Result:= Refusal <> corNone;
end;

function CreateOverloadRefusalCode(pRefusal: TCreateOverloadRefusal): string;
const
  CCodes: array[TCreateOverloadRefusal] of string = ('none', 'bad-request', 'no-target', 'ambiguous-target',
    'stale-file', 'overload-collision', 'published-method', 'message-method', 'interface-method', 'override-family',
    'external', 'ambiguous-call', 'unproven-conversion', 'unparsed-site', 'outside-roots', 'unread-branch');
begin
  Result:= CCodes[pRefusal];
end;

{ ---- text helpers ------------------------------------------------------------------------------------------------- }

{ One parameter group 'const A, B: Integer = 0' (a ';'-segment of a list) appended to pItems; False when a name is not
  an identifier. }
function ParseGroup(pSrc: TMaskedSource; const pSeg: TCoSpan; pGroup: Integer; var pItems: TCoParams): Boolean;
begin
  var Colon:= FindTop(pSrc, pSeg.First, pSeg.Last, ':');
  var TypeText:= '';
  var DefaultText:= '';
  if Colon > 0 then
  begin
    var Eq:= FindTop(pSrc, Colon + 1, pSeg.Last, '=');
    TypeText:= CleanSlice(pSrc, Colon + 1, if Eq > 0 then Eq - 1 else pSeg.Last);
    if Eq > 0 then DefaultText:= CleanSlice(pSrc, Eq + 1, pSeg.Last);
  end;
  var Names:= CleanSlice(pSrc, pSeg.First, if Colon > 0 then Colon - 1 else pSeg.Last);
  var Modifier:= '';
  var Space:= Pos(' ', Names);
  if (Space > 0) and MatchStr(LowerCase(Copy(Names, 1, Space - 1)), ['const', 'var', 'out', 'constref']) then
  begin
    Modifier:= LowerCase(Copy(Names, 1, Space - 1));
    Names:= Trim(Copy(Names, Space + 1, MaxInt));
  end;
  for var N in Names.Split([',']) do
  begin
    var Item: TCoParam;
    Item.Modifier:= Modifier;
    Item.Name:= Trim(N);
    Item.TypeText:= TypeText;
    Item.DefaultText:= DefaultText;
    Item.Group:= pGroup;
    if not IsDelphiName(Item.Name) then Exit(False);
    pItems:= pItems + [Item];
  end;
  Result:= True;
end;

{ The items of the parameter list between pOpen '(' and pClose ')'. False when a group cannot be read with certainty. }
function ParseParams(pSrc: TMaskedSource; pOpen, pClose: Integer; out pItems: TCoParams): Boolean;
begin
  pItems:= nil;
  var Group:= 0;
  for var Seg in SplitTop(pSrc, pOpen + 1, pClose - 1, ';') do
  begin
    if CleanSlice(pSrc, Seg.First, Seg.Last) = '' then Continue;
    if not ParseGroup(pSrc, Seg, Group, pItems) then Exit(False);
    Inc(Group);
  end;
  Result:= True;
end;

{ The parameter list of a text such as '(A, B: Integer): Integer'; empty when it has none. }
function ParamsOfText(const pText: string; out pItems: TCoParams): Boolean;
begin
  pItems:= nil;
  var Src:= TMaskedSource.CreateFromText(pText);
  try
    var Open:= Pos('(', Src.Masked);
    if Open = 0 then Exit(True);
    var Close:= MatchParen(Src, Open);
    Result:= (Close > 0) and ParseParams(Src, Open, Close, pItems);
  finally
    Src.Free;
  end;
end;

{ The result type of a routine signature text, '' when it has none. }
function ResultOfSignature(const pSignature: string): string;
begin
  Result:= '';
  var Src:= TMaskedSource.CreateFromText(pSignature);
  try
    var Len:= Length(Src.Masked);
    var From:= 1;
    var Open:= Pos('(', Src.Masked);
    if Open > 0 then
    begin
      From:= MatchParen(Src, Open) + 1;
      if From = 1 then Exit;
    end;
    var Colon:= FindTop(Src, From, Len, ':');
    if Colon = 0 then Exit;
    var Semi:= FindTop(Src, Colon + 1, Len, ';');
    Result:= CleanSlice(Src, Colon + 1, if Semi > 0 then Semi - 1 else Len);
  finally
    Src.Free;
  end;
end;

function RenderItems(const pItems: TCoParams): string;
begin
  Result:= '';
  var I:= 0;
  while I <= High(pItems) do
  begin
    var J:= I;
    while (J < High(pItems)) and (pItems[J + 1].Group = pItems[I].Group) do Inc(J);
    var Part:= if pItems[I].Modifier <> '' then pItems[I].Modifier + ' ' else '';
    for var K:= I to J do
      Part:= Part + (if K > I then CArgSep else '') + pItems[K].Name;
    if pItems[I].TypeText <> '' then Part:= Part + ': ' + pItems[I].TypeText;
    if pItems[J].DefaultText <> '' then Part:= Part + ' = ' + pItems[J].DefaultText;
    Result:= Result + (if I > 0 then CParamSep else '') + Part;
    I:= J + 1;
  end;
end;

function RenderList(const pItems: TCoParams): string;
begin
  Result:= '(' + RenderItems(pItems) + ')';
end;

{ A type text compared the way overload resolution sees it: case, blanks and a unit qualifier dropped. }
function NormType(const pType: string): string;
begin
  Result:= LowerCase(pType.Replace(' ', ''));
  if Result.Contains('<') then Exit;
  var Dot:= LastDelimiter('.', Result);
  if Dot > 0 then Result:= Copy(Result, Dot + 1, MaxInt);
end;

function IsDottedIdent(const pText: string): Boolean;
begin
  Result:= pText <> '';
  for var Part in pText.Split(['.']) do
    if not IsDelphiName(Part) then Exit(False);
end;

{ TTypeNames }

constructor TTypeNames.Create(const pConns: TArray<TFDConnection>);
begin
  inherited Create;
  FConns:= pConns;
  FUses:= TDictionary<string, TArray<string>>.Create;
end;

destructor TTypeNames.Destroy;
begin
  FUses.Free;
  inherited Destroy;
end;

function TTypeNames.UsesOf(const pPath: string): TArray<string>;
begin
  if FUses.TryGetValue(LowerCase(pPath), Result) then Exit;
  Result:= nil;
  for var Conn: TFDConnection in FConns do
  begin
    var Q:= OpenCsQuery(Conn, 'SELECT u.unit_name FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path = :a COLLATE NOCASE ' +
      'ORDER BY u.start_line, u.start_col', [pPath]);
    try
      while not Q.Eof do
      begin
        Result:= Result + [Q.Fields[0].AsString];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    if Result <> nil then Break;
  end;
  FUses.Add(LowerCase(pPath), Result);
end;

{ How near a declaration in pHome is to a name in pPath: the own unit, else the place in the uses clause; 0 = not to be seen there. }
function TTypeNames.Rank(const pHome, pPath, pOwner: string): Integer;
begin
  var HomeUnit:= ChangeFileExt(ExtractFileName(pHome), '');
  if (pOwner <> '') and not SameLibraryUnit(pOwner, HomeUnit) then Exit(0);
  if SameText(pHome, pPath) then Exit(MaxInt);
  var Used:= UsesOf(pPath);
  for var I:= High(Used) downto 0 do
    if SameLibraryUnit(Used[I], HomeUnit) then Exit(I + 1);
  Result:= 0;
end;

{ The type pName is an alias of, '' when it is none; pPath becomes the file that says so. }
function TTypeNames.Target(const pName: string; var pPath: string): string;
begin
  Result:= '';
  var Dot:= LastDelimiter('.', pName);
  var Best:= 0;
  var Home:= '';
  for var Conn: TFDConnection in FConns do
  begin
    var Q:= OpenCsQuery(Conn, 'SELECT s.kind, COALESCE(s.signature, ''''), COALESCE(s.heritage, ''''), f.path, s.start_line FROM symbols s ' +
      'JOIN files f ON f.id = s.file_id JOIN symbols p ON p.id = s.parent_id WHERE s.name = :a COLLATE NOCASE ' +
      'AND p.kind IN (''unit'', ''program'')', [Copy(pName, Dot + 1, MaxInt)]);
    try
      while not Q.Eof do
      begin
        var Near:= Rank(Q.Fields[3].AsString, pPath, Copy(pName, 1, Dot - 1));
        if Near > Best then
        begin
          Best:= Near;
          Home:= Q.Fields[3].AsString;
          Result:= if Q.Fields[0].AsString = 'type' then Q.Fields[2].AsString else '';
          { the index names no target for `TTitle = string`; the source tells it from `type string` }
          if (Result = '') and SameText(Q.Fields[1].AsString, NAME_STRING) and TFile.Exists(Home) then
          begin
            var Lines:= TSourceFile.ReadAllLines(Home);
            var Line:= Q.Fields[4].AsInteger;
            if InRange(Line, 1, Length(Lines)) and TNameRegEx.IsMatch(Lines[Line - 1], '(?i)=\s*string\s*;') then Result:= NAME_STRING;
          end;
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
  if Result <> '' then pPath:= Home;
end;

function TTypeNames.Key(const pType, pPath: string): string;
begin
  var Name:= Trim(pType);
  var Path:= pPath;
  if IsDottedIdent(Name) then
    for var Step:= 1 to CMaxHeritageDepth do
    begin
      var Next:= Target(Name, Path);
      if Next = '' then Break;
      Name:= Next;
    end;
  Result:= NormType(Name);
  for var I:= Low(SAME_TYPES) to High(SAME_TYPES) do
    if Result = SAME_TYPES[I, False] then Exit(SAME_TYPES[I, True]);
end;

function TTypeNames.Same(const pType, pPath, pOther, pOtherPath: string): Boolean;
begin
  Result:= (NormType(pType) = NormType(pOther)) or (Key(pType, pPath) = Key(pOther, pOtherPath));
end;

function TTypeNames.ParamKey(const pP: TCoParam; const pPath: string): string;
begin
  Result:= (if MatchStr(pP.Modifier, ['var', 'out']) then 'ref' else 'val') + ':' + Key(pP.TypeText, pPath);
end;

function TTypeNames.ListKey(const pItems: TCoParams; const pPath: string): string;
begin
  var Keys: TArray<string>:= nil;
  for var P in pItems do Keys:= Keys + [ParamKey(P, pPath)];
  Result:= string.Join(';', Keys);
end;

{ Does a call with pCount arguments fit the list (no more than its parameters, no fewer than its required ones)? }
function Accepts(const pItems: TCoParams; pCount: Integer): Boolean;
begin
  var Required:= 0;
  while (Required < Length(pItems)) and (pItems[Required].DefaultText = '') do Inc(Required);
  Result:= InRange(pCount, Required, Length(pItems));
end;

function TypeFamily(const pType: string): string;
begin
  Result:= CsTypeFamily(NormType(pType));
end;

{ The family of a literal: str (a string or character literal), num (a number), bool; '' for anything else. }
function LiteralFamily(const pText: string): string;
begin
  Result:= '';
  if pText = '' then Exit;
  if CharInSet(pText[1], ['''', '#']) then Exit(CFamStr);
  if SameText(pText, 'True') or SameText(pText, 'False') then Exit(CFamBool);
  var T:= pText;
  if CharInSet(T[1], ['+', '-']) then T:= Trim(Copy(T, 2, MaxInt));
  if (T = '') or not (CharInSet(T[1], ['0'..'9']) or ((T[1] = '$') and (Length(T) > 1))) then Exit;
  for var C in T do
    if not CharInSet(C, ['0'..'9', 'A'..'F', 'a'..'f', '$', '.', '+', '-']) then Exit;
  Result:= CFamNum;
end;

{ The first identifier pName in pFrom..pStop followed by '(', ';' or ':' (a routine header's name); pNext = the
  offset of that character. }
function FindHeaderName(pSrc: TMaskedSource; pFrom, pStop: Integer; const pName: string;  // dl:ok duplicate-code@0764 -- REVIEWED 2026-12-21 v210 INTLINT: the same planner shape as the sibling Refactor.ChangeSignature planner (also flagged there); a shared unit across the two planners is its own refactor, out of scope for a lint pass
  out pNameStart, pNameEnd, pNext: Integer): Boolean;
begin
  pNameStart:= 0;
  pNameEnd:= 0;
  pNext:= 0;
  var I:= pFrom;
  while I <= pStop do
  begin
    if not IsIdentChar(pSrc.Masked[I]) or ((I > 1) and IsIdentChar(pSrc.Masked[I - 1])) then
    begin
      Inc(I);
      Continue;
    end;
    var J:= I;
    while (J <= Length(pSrc.Masked)) and IsIdentChar(pSrc.Masked[J]) do Inc(J);
    var K:= SkipBlanks(pSrc, J);
    if SameText(Copy(pSrc.Masked, I, J - I), pName) and (K <= Length(pSrc.Masked)) and
      CharInSet(pSrc.Masked[K], ['(', ';', ':']) then
    begin
      pNameStart:= I;
      pNameEnd:= J;
      pNext:= K;
      Exit(True);
    end;
    I:= J;
  end;
  Result:= False;
end;

{ Walks the directives after the header's first ';' (pSemi): fills LastSemi and HasOverload. A word followed by ':'
  or ',' is a field, not a directive. }
procedure ScanDirectives(pSrc: TMaskedSource; pSemi: Integer; var pHeader: TCoHeader);
begin
  var Len:= Length(pSrc.Masked);
  pHeader.LastSemi:= pSemi;
  pHeader.OverloadAt:= pSemi;
  var I:= pSemi + 1;
  while I <= Len do
  begin
    var J:= SkipBlanks(pSrc, I);
    var K:= J;
    while (K <= Len) and IsIdentChar(pSrc.Masked[K]) do Inc(K);
    var Word:= LowerCase(Copy(pSrc.Masked, J, K - J));
    var After:= SkipBlanks(pSrc, K);
    if (Word = '') or not MatchStr(Word, CDirectives) or ((After <= Len) and CharInSet(pSrc.Masked[After], [':', ','])) then
      Break;
    if Word = 'overload' then pHeader.HasOverload:= True;
    var S:= K;
    while (S <= Len) and (pSrc.Masked[S] <> ';') do Inc(S);
    if S > Len then Break;
    pHeader.LastSemi:= S;
    if Word = 'reintroduce' then pHeader.OverloadAt:= S;
    if Word = 'static' then pHeader.IsStatic:= True;
    I:= S + 1;
  end;
end;

function LineText(pSrc: TMaskedSource; pLine: Integer): string;
begin
  Result:= Copy(pSrc.Text, pSrc.Starts[pLine], pSrc.LineEnd(pLine) - pSrc.Starts[pLine]);
end;

{ ---- TOverloadPlanner --------------------------------------------------------------------------------------------- }

constructor TOverloadPlanner.Create(const pStore: ISymbolStore; const pReq: TCreateOverloadRequest);
begin
  inherited Create;
  FWalked:= TDictionary<string, Boolean>.Create;
  FStore:= pStore;
  FConn:= (pStore as TSQLiteSymbolStore).GetConnection;
  if pReq.LibraryStore is TSQLiteSymbolStore then FLibConn:= (pReq.LibraryStore as TSQLiteSymbolStore).GetConnection;
  FReq:= pReq;
  FGroup:= 'create-overload:' + pReq.Target;
  FSources:= TObjectDictionary<string, TMaskedSource>.Create([doOwnsValues]);
  FReadFiles:= TDictionary<string, string>.Create;
  FEdits:= TList<TTextEdit>.Create;
  var Conns: TArray<TFDConnection>:= [FConn];
  if FLibConn <> nil then Conns:= Conns + [FLibConn];
  FTypes:= TTypeNames.Create(Conns);
end;

destructor TOverloadPlanner.Destroy;
begin
  FTypes.Free;
  FWalked.Free;
  FClosure.Free;
  FEdits.Free;
  FReadFiles.Free;
  FSources.Free;
  inherited Destroy;
end;

{ An open query; params are :a, :b, ... in order. The caller frees it. }
function TOverloadPlanner.Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
begin
  Result:= OpenCsQuery(FConn, pSql, pArgs);
end;

function TOverloadPlanner.Source(const pPath: string): TMaskedSource;
begin
  var Key:= LowerCase(pPath);
  if FSources.TryGetValue(Key, Result) then Exit;
  if not TFile.Exists(pPath) then
    Refuse(corStaleFile, '%s: the index names this file but it is not on disk', [ExtractFileName(pPath)]);
  Result:= TMaskedSource.Create(pPath);
  FSources.Add(Key, Result);
end;

function TOverloadPlanner.UnderRoots(const pPath: string): Boolean;
begin
  if Length(FReq.Roots) = 0 then Exit(True);
  var Full:= ExpandFileName(pPath);
  for var R in FReq.Roots do
    if StartsText(IncludeTrailingPathDelimiter(ExpandFileName(R)), Full) then Exit(True);
  Result:= False;
end;

function TOverloadPlanner.NewIndex(const pName: string): Integer;
begin
  for var I:= 0 to High(FNew) do
    if SameText(FNew[I].Name, pName) then Exit(I);
  Result:= -1;
end;

procedure TOverloadPlanner.FindTarget;
begin
  var Found: TCsTarget;
  var Why: string;
  case FindCsTarget(FConn, FReq.Target, FReq.Line, Found, Why) of
    ctaBadRequest: Refuse(corBadRequest, '%s', [Why]);
    ctaNone: Refuse(corNoTarget, '%s', [Why]);
    ctaSeveral: Refuse(corAmbiguousTarget, '%s', [Why]);
    ctaFound:
      begin
        FId:= Found.Id;
        FName:= Found.Name;
        FKind:= Found.Kind;
        FGeneric:= Found.Generic;
      end;
  end;
end;
{ What no overload can be added to: a destructor, a generic, a message or external routine, an interface method, a
  member of a dispatch family of more than one (or one the index cannot see whole). }
procedure TOverloadPlanner.CheckTarget;
begin
  if SameText(FKind, 'destructor') then Refuse(corBadRequest, '%s: a destructor takes no overload', [FReq.Target]);
  if FGeneric <> '' then Refuse(corUnparsedSite, '%s: a generic routine (<%s>)', [FReq.Target, FGeneric]);
  var Family:= GatherCsFamily(FStore, FReq.LibraryStore, FId);
  if Length(Family.Members) = 0 then Refuse(corNoTarget, '%s: the index holds no row for it', [FReq.Target]);
  FTarget:= Family.Members[0];
  var Where:= Format('%s:%d', [ExtractFileName(FTarget.Path), FTarget.Line]);
  if HasWord(FTarget.Directives, 'message') then
    Refuse(corMessageMethod, '%s (%s) is a message method; the message dispatch fixes its signature', [FReq.Target, Where]);
  if HasWord(FTarget.Directives, 'external') then
    Refuse(corExternal, '%s (%s) is external; its declaration belongs to the library that exports it', [FReq.Target, Where]);
  if FTarget.ParentKind = 'interface' then
    Refuse(corInterfaceMethod, '%s (%s) is an interface method; every implementor would need the overload too',
      [FReq.Target, Where]);
  if (Family.Verdict = cfvOk) and (Length(Family.Members) = 1) then Exit;
  for var M in Family.Members do
    if M.ParentKind = 'interface' then
      Refuse(corInterfaceMethod, '%s implements %s (%s:%d); every implementor would need the overload too',
        [FReq.Target, M.QName, ExtractFileName(M.Path), M.Line]);
  if Family.Verdict <> cfvOk then Refuse(corOverrideFamily, '%s: %s', [FReq.Target, Family.Reason]);
  var Names: TArray<string>:= nil;
  for var I:= 1 to High(Family.Members) do
    Names:= Names + [Family.Members[I].QName];
  Refuse(corOverrideFamily, '%s is one member of a virtual / override family (%s); an overload beside one member ' +
    'splits the family', [FReq.Target, string.Join(', ', Names)]);
end;

{ A published method (or one that may be: the unlabelled first section of a class with an ancestor), or a method a
  .dfm binds by name, keeps a single signature. }
procedure TOverloadPlanner.CheckPublished;
begin
  var Where:= Format('%s:%d', [ExtractFileName(FTarget.Path), FTarget.Line]);
  var Q:= Query('SELECT COALESCE(modifiers, ''''), COALESCE(vis_explicit, 1) FROM symbols WHERE id = :a', [FId]);
  try
    if SameText(Q.Fields[0].AsString, 'published') then
      Refuse(corPublishedMethod, '%s (%s) is published; RTTI and .dfm streaming find it by name and a published ' +
        'method cannot be overloaded', [FReq.Target, Where]);
    var Ancestor:= if FTarget.ParentHeritage = '' then '' else HeritageTypes(FTarget.ParentHeritage)[0];
    if (Q.Fields[1].AsInteger = 0) and (Ancestor <> '') and not SameText(Ancestor, 'TObject') then
      Refuse(corPublishedMethod, '%s (%s) sits in the unlabelled first section of a class derived from %s, which is ' +
        'published when an ancestor is compiled with $M+; label the section public first', [FReq.Target, Where, Ancestor]);
  finally
    Q.Free;
  end;
  Q:= Query('SELECT f.path, p.start_line, p.name FROM dfm_properties p JOIN files f ON f.id = p.file_id ' +
    'WHERE p.name LIKE ''On%'' AND p.value_text = :a COLLATE NOCASE ORDER BY f.path, p.start_line LIMIT 1', [FName]);
  try
    if not Q.Eof then
      Refuse(corPublishedMethod, '%s: %s:%d binds %s = %s; a streamed event handler keeps one signature', [FReq.Target,
        ExtractFileName(Q.Fields[0].AsString), Q.Fields[1].AsInteger, Q.Fields[2].AsString, FName]);
  finally
    Q.Free;
  end;
end;

{ The routines of the target's name an ancestor class declares (in the index pConn holds it): the new list must differ
  from them too. }
procedure TOverloadPlanner.AddAncestorRoutines(pConn: TFDConnection; pClassId: Int64);
begin
  var Q:= OpenCsQuery(pConn, 'SELECT s.id, s.qualified_name, COALESCE(s.signature, ''''), f.path, s.start_line FROM symbols s ' +
    'JOIN files f ON f.id = s.file_id WHERE s.parent_id = :a AND s.name = :b COLLATE NOCASE AND s.kind IN (' +
    CRoutineKinds + ') ORDER BY f.path, s.start_line', [pClassId, FName]);
  try
    while not Q.Eof do
    begin
      var M: TCoSetMember;
      M.Id:= Q.Fields[0].AsLargeInt;
      M.QName:= Q.Fields[1].AsString;
      M.Path:= Q.Fields[3].AsString;
      M.Line:= Q.Fields[4].AsInteger;
      M.InSet:= False;
      if not ParamsOfText(Q.Fields[2].AsString, M.Items) then
        Refuse(corUnparsedSite, '%s (%s:%d): its parameter list cannot be read with certainty', [M.QName,
          ExtractFileName(M.Path), M.Line]);
      FSet:= FSet + [M];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ Every interface the class implements (directly or through an ancestor the index holds) must not name the routine;
  an implemented interface the index does not hold refuses, except the well-known RTL ones for other names. 2.2 F14:
  a name the project index (pConn = FConn) does not hold is looked up in the library index, and the walk goes on
  there; a type found in the library is walked in the library only. }
procedure TOverloadPlanner.WalkHeritage(pConn: TFDConnection; const pHeritage: string; pDepth: Integer; pIsInterface: Boolean);
begin
  if (pDepth > CMaxHeritageDepth) or (pHeritage = '') then Exit;
  for var Raw in HeritageTypes(pHeritage) do
  begin
    var Name:= Trim(Raw);
    var Lt:= Pos('<', Name);
    if Lt > 0 then Name:= Trim(Copy(Name, 1, Lt - 1));
    var Dot:= LastDelimiter('.', Name);
    if Dot > 0 then Name:= Copy(Name, Dot + 1, MaxInt);
    if Name = '' then Continue;
    var Ids: TArray<Int64>:= nil;
    var Kinds: TArray<string>:= nil;
    var Heritages: TArray<string>:= nil;
    var Conn:= pConn;
    for var Pass:= 0 to 1 do
    begin
      if (Pass = 1) and ((Length(Ids) > 0) or (not Assigned(FLibConn)) or (Conn = FLibConn)) then Break;
      if Pass = 1 then Conn:= FLibConn;
      var Q:= OpenCsQuery(Conn, 'SELECT id, kind, COALESCE(heritage, '''') FROM symbols WHERE name = :a COLLATE NOCASE ' +
        'AND kind IN (''class'', ''interface'') ORDER BY id', [Name]);
      try
        while not Q.Eof do
        begin
          Ids:= Ids + [Q.Fields[0].AsLargeInt];
          Kinds:= Kinds + [Q.Fields[1].AsString];
          Heritages:= Heritages + [Q.Fields[2].AsString];
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
    if (Length(Ids) = 0) and (Length(Name) > 1) and (Name[1] = 'I') and Name[2].IsUpper then
    begin
      if MatchText(Name, CWellKnownInterfaces) and not MatchText(FName, CWellKnownMembers) then Continue;
      Refuse(corInterfaceMethod, '%s: its class implements %s, which the index does not hold; it may declare %s',
        [FReq.Target, Name, FName]);
    end;
    for var I:= 0 to High(Ids) do
    begin
      { by name: `Assert = class(DUnitX.Assert.Assert)` finds itself again }
      var Key: string:= Format('%d:%d', [Ord(Conn = FLibConn), Ids[I]]);
      if FWalked.ContainsKey(Key) then Continue;
      FWalked.Add(Key, True);
      if Kinds[I] = 'interface' then
      begin
        var M:= OpenCsQuery(Conn, 'SELECT f.path, s.start_line FROM symbols s JOIN files f ON f.id = s.file_id WHERE ' +
          's.parent_id = :a AND s.name = :b COLLATE NOCASE AND s.kind IN (' + CRoutineKinds + ') LIMIT 1', [Ids[I], FName]);
        try
          if not M.Eof then
            Refuse(corInterfaceMethod, '%s: the interface %s its class implements declares %s (%s:%d)', [FReq.Target,
              Name, FName, ExtractFileName(M.Fields[0].AsString), M.Fields[1].AsInteger]);
        finally
          M.Free;
        end;
        WalkHeritage(Conn, Heritages[I], pDepth + 1, True);
      end
      else if not pIsInterface then
      begin
        AddAncestorRoutines(Conn, Ids[I]);
        WalkHeritage(Conn, Heritages[I], pDepth + 1, False);
      end;
    end;
  end;
end;

function TOverloadPlanner.ReadHeader(const pPath: string; pLine: Integer): TCoHeader;
begin
  Result:= Default(TCoHeader);
  Result.Path:= pPath;
  var Src:= Source(pPath);
  var Where:= Format('%s:%d', [ExtractFileName(pPath), pLine]);
  var I:= Src.OffsetOf(pLine, 1);
  if I = 0 then Refuse(corUnparsedSite, '%s: no such line', [Where]);
  var Stop:= Min(Length(Src.Masked), I + CHeaderScanChars);
  var Next: Integer;
  if not FindHeaderName(Src, I, Stop, FName, Result.NameStart, Result.NameEnd, Next) then
    Refuse(corUnparsedSite, '%s: no header of %s found', [Where, FName]);
  var After:= Next;
  if Src.Masked[Next] = '(' then
  begin
    Result.Open:= Next;
    Result.Close:= MatchParen(Src, Next);
    if (Result.Close = 0) or not ParseParams(Src, Result.Open, Result.Close, Result.Items) then
      Refuse(corUnparsedSite, '%s: the parameter list of %s cannot be read with certainty', [Where, FName]);
    After:= SkipBlanks(Src, Result.Close + 1);
  end;
  var Semi:= FindTop(Src, After, Min(Length(Src.Masked), After + CHeaderScanChars), ';');
  if Semi = 0 then Refuse(corUnparsedSite, '%s: the header of %s does not end', [Where, FName]);
  if Src.Masked[After] = ':' then Result.ResultText:= ': ' + CleanSlice(Src, After + 1, Semi - 1);
  ScanDirectives(Src, Semi, Result);
end;

procedure TOverloadPlanner.ReadHeaders;
begin
  if FTarget.ImplLine = 0 then
    Refuse(corUnparsedSite, '%s has no implementation in the index to place the new one after', [FReq.Target]);
  FDecl:= ReadHeader(FTarget.Path, FTarget.Line);
  FImplOnly:= SameText(FTarget.ImplPath, FTarget.Path) and (FTarget.ImplLine = FTarget.Line);
  if FImplOnly then
  begin
    FImpl:= FDecl;
    Exit;
  end;
  FImpl:= ReadHeader(FTarget.ImplPath, FTarget.ImplLine);
  var Where:= Format('%s:%d', [ExtractFileName(FTarget.ImplPath), FTarget.ImplLine]);
  if (FImpl.Open = 0) and (Length(FDecl.Items) > 0) then
    Refuse(corUnparsedSite, '%s: the implementation header omits the parameter list, which an overloaded routine must ' +
      'repeat', [Where]);
  if Length(FImpl.Items) <> Length(FDecl.Items) then
    Refuse(corUnparsedSite, '%s: the implementation header lists %d parameters, the declaration %d', [Where,
      Length(FImpl.Items), Length(FDecl.Items)]);
end;

{ The functions of that name the project index (and the library, when given) declare, by result type. }
function TOverloadPlanner.ReturnTypes(const pFunc: string): TArray<string>;
begin
  Result:= nil;
  var Conns: TArray<TFDConnection>:= [FConn];
  if (FReq.LibraryStore <> nil) and (FReq.LibraryStore is TSQLiteSymbolStore) then
    Conns:= Conns + [(FReq.LibraryStore as TSQLiteSymbolStore).GetConnection];
  for var C in Conns do
  begin
    var Q:= OpenCsQuery(C, 'SELECT COALESCE(signature, '''') FROM symbols WHERE name = :a COLLATE NOCASE ' +
      'AND kind IN (''function'', ''method'')', [pFunc]);
    try
      while not Q.Eof do
      begin
        var T:= ResultOfSignature(Q.Fields[0].AsString);
        Result:= Result + [if T = '' then '(no result)' else T];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
end;

{ The text the new body passes for the old parameter pIndex. pStrict: the argument provably has the old parameter's
  exact type where the new parameter's type differs, so the call cannot resolve to the new routine. }
function TOverloadPlanner.BodyArg(pIndex: Integer; out pStrict: Boolean): string;

  function SameAsOld(const pType: string): Boolean;
  begin
    Result:= FTypes.Same(pType, FTarget.Path, FDecl.Items[pIndex].TypeText, FTarget.Path);
  end;

begin
  pStrict:= False;
  var P:= FDecl.Items[pIndex];
  var NewType:= if pIndex < Length(FNew) then FNew[pIndex].TypeText else '';
  var A:= Trim(FReq.Args[pIndex]);
  if (A = '') and (NewIndex(P.Name) < 0) then
    Refuse(corBadRequest, 'no value for parameter %s of %s: give an argument, or a new parameter of that name',
      [P.Name, FReq.Target]);
  if A = '' then A:= P.Name;
  var NI:= NewIndex(A);
  if MatchStr(P.Modifier, ['var', 'out']) and ((NI < 0) or not MatchStr(FNew[NI].Modifier, ['var', 'out']) or
    not SameAsOld(FNew[NI].TypeText)) then
    Refuse(corBadRequest, '%s parameter %s of %s takes only a new var / out parameter of type %s, not "%s"',
      [P.Modifier, P.Name, FReq.Target, P.TypeText, A]);
  if NI >= 0 then
  begin
    if not SameAsOld(FNew[NI].TypeText) then
      Refuse(corUnprovenConversion, 'parameter %s: %s is %s, the parameter is %s; type the conversion call', [P.Name,
        FNew[NI].Name, FNew[NI].TypeText, P.TypeText]);
    pStrict:= not SameAsOld(NewType);
    Exit(FNew[NI].Name);
  end;
  var Fam:= LiteralFamily(A);
  if Fam <> '' then
  begin
    pStrict:= (Fam = TypeFamily(P.TypeText)) and (TypeFamily(NewType) <> '') and (TypeFamily(NewType) <> Fam);
    Exit(A);
  end;
  if SameText(A, 'nil') or (A = '[]') or IsDottedIdent(A) then Exit(A);
  var Src:= TMaskedSource.CreateFromText(A);
  try
    var Open:= Pos('(', Src.Masked);
    var Fn:= Trim(Copy(A, 1, Open - 1));
    if (Open = 0) or not IsDottedIdent(Fn) or (MatchParen(Src, Open) <> Length(A)) then
      Refuse(corUnprovenConversion, 'parameter %s: "%s" is not a value, a new parameter or one call; the plan cannot ' +
        'prove its type', [P.Name, A]);
    var Bare:= Copy(Fn, LastDelimiter('.', Fn) + 1, MaxInt);
    if not SameAsOld(Bare) then
    begin
      var Types:= ReturnTypes(Bare);
      if Length(Types) = 0 then
        Refuse(corUnprovenConversion, 'parameter %s: %s is no function the index declares', [P.Name, Bare]);
      for var T in Types do
        if not SameAsOld(T) then
          Refuse(corUnprovenConversion, 'parameter %s: %s returns %s, the parameter is %s', [P.Name, Bare, T, P.TypeText]);
    end;
  finally
    Src.Free;
  end;
  pStrict:= not SameAsOld(NewType);
  Result:= A;
end;

procedure TOverloadPlanner.ParseRequest;
begin
  if not ParamsOfText('(' + FReq.NewParams + ')', FNew) then
    Refuse(corBadRequest, 'the new parameter list "%s" cannot be read', [FReq.NewParams]);
  var Defaulted:= False;
  for var I:= 0 to High(FNew) do
  begin
    if NewIndex(FNew[I].Name) <> I then Refuse(corBadRequest, 'the new parameter %s is named twice', [FNew[I].Name]);
    if FNew[I].DefaultText <> '' then Defaulted:= True
    else if Defaulted then
      Refuse(corBadRequest, 'the new parameter %s follows a parameter with a default', [FNew[I].Name]);
  end;
  if Length(FReq.Args) <> Length(FDecl.Items) then
    Refuse(corBadRequest, '%s has %d parameters; %d arguments given', [FReq.Target, Length(FDecl.Items), Length(FReq.Args)]);
  SetLength(FBodyArgs, Length(FReq.Args));
  FSelfSafe:= False;
  for var I:= 0 to High(FReq.Args) do
  begin
    var Strict: Boolean;
    FBodyArgs[I]:= BodyArg(I, Strict);
    if Strict then FSelfSafe:= True;
  end;
end;

{ The target and its siblings: same name, same class (or, for a unit-level routine, same unit). }
procedure TOverloadPlanner.LoadSet;
begin
  var T: TCoSetMember;
  T.Id:= FId;
  T.QName:= FTarget.QName;
  T.Path:= FTarget.Path;
  T.Line:= FTarget.Line;
  T.Items:= FDecl.Items;
  T.InSet:= True;
  FSet:= [T];
  var Q:= Query('SELECT s.id, s.qualified_name, COALESCE(s.signature, ''''), f.path, s.start_line FROM symbols s ' +
    'JOIN files f ON f.id = s.file_id WHERE s.name = :a COLLATE NOCASE AND s.id <> :b AND s.kind IN (' + CRoutineKinds +
    ') AND ((:c <> 0 AND s.parent_id = :c) OR (:c = 0 AND s.parent_id IS NULL AND s.file_id = :d)) ' +
    'ORDER BY f.path, s.start_line', [FName, FId, FTarget.ParentId, FTarget.FileId]);
  try
    while not Q.Eof do
    begin
      var M: TCoSetMember;
      M.Id:= Q.Fields[0].AsLargeInt;
      M.QName:= Q.Fields[1].AsString;
      M.Path:= Q.Fields[3].AsString;
      M.Line:= Q.Fields[4].AsInteger;
      M.InSet:= True;
      if not ParamsOfText(Q.Fields[2].AsString, M.Items) then
        Refuse(corUnparsedSite, 'the overload %s (%s:%d) cannot be read with certainty', [M.QName,
          ExtractFileName(M.Path), M.Line]);
      FSet:= FSet + [M];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TOverloadPlanner.CheckCollision;
begin
  var Key:= FTypes.ListKey(FNew, FTarget.Path);
  for var M in FSet do
    if FTypes.ListKey(M.Items, M.Path) = Key then
      Refuse(corOverloadCollision, '%s: the new parameter list %s equals %s%s (%s:%d)', [FReq.Target, RenderList(FNew),
        M.QName, RenderList(M.Items), ExtractFileName(M.Path), M.Line]);
end;

{ A routine without `overload` hides the routines of its name in the used units. With `overload` the compiler looks at them
  too: a call that was clear is then ambiguous (E2251), or goes to the other unit. So a routine of that name in a unit that
  the unit itself or a calling unit uses is refused. }
procedure TOverloadPlanner.CheckNamesakes(const pSites: TArray<TCoSite>);
begin
  if not MatchText(FTarget.ParentKind, ['', 'unit']) or FDecl.HasOverload or FImpl.HasOverload then Exit;
  var Conns: TArray<TFDConnection>:= [FConn];
  if FLibConn <> nil then Conns:= Conns + [FLibConn];
  var Homes: TArray<string>:= nil;
  for var Conn: TFDConnection in Conns do
  begin
    var Q:= OpenCsQuery(Conn, 'SELECT f.path FROM symbols s JOIN files f ON f.id = s.file_id JOIN symbols p ON p.id = s.parent_id WHERE s.name = :a COLLATE NOCASE ' +
      'AND p.kind = ''unit'' AND s.kind IN (''function'', ''procedure'') ORDER BY f.path', [FName]);
    try
      while not Q.Eof do
      begin
        var Home: string:= Q.Fields[0].AsString;
        if not SameText(Home, FTarget.Path) then Homes:= Homes + [ChangeFileExt(ExtractFileName(Home), '')];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
  if Homes = nil then Exit;
  var Users: TArray<Int64>:= [FTarget.FileId];
  for var Site: TCoSite in pSites do
    if not TArray.Contains<Int64>(Users, Site.FileId) then Users:= Users + [Site.FileId];
  for var User: Int64 in Users do
  begin
    var Q:= Query('SELECT u.unit_name, f.path FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE u.file_id = :a ORDER BY u.start_line', [User]);
    try
      while not Q.Eof do
      begin
        for var Home: string in Homes do
          if SameLibraryUnit(Q.Fields[0].AsString, Home) then
            Refuse(corOverloadCollision, '%s: %s uses %s, which has a routine of that name too; with `overload` the compiler would ' +
              'look at both', [FReq.Target, ExtractFileName(Q.Fields[1].AsString), Home]);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
end;

{ The new body calls the target with all its arguments; when the new routine accepts that many, one argument must
  prove the call stays on the target, or the new routine would call itself. }
procedure TOverloadPlanner.CheckSelfCall;
begin
  if Accepts(FNew, Length(FBodyArgs)) and not FSelfSafe then
    Refuse(corAmbiguousCall, '%s: the new body''s call %s(%s) could resolve to the new overload itself; pass one ' +
      'argument of the old parameter''s exact type where the new type differs', [FReq.Target, FName,
      string.Join(CArgSep, FBodyArgs)]);
end;

function TOverloadPlanner.CollectSites: TArray<TCoSite>;
begin
  Result:= nil;
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var MI:= 0 to High(FSet) do
    begin
      if not FSet[MI].InSet then Continue;
      var Q:= Query('SELECT r.kind, r.file_id, f.path, r.start_line, r.start_col, r.end_col, ' +
        'COALESCE(e.confidence, ''''), COALESCE(e.edge_kind, '''') FROM refs r JOIN files f ON f.id = r.file_id ' +
        'LEFT JOIN call_edges e ON e.ref_id = r.id WHERE e.target_symbol_id = :a OR r.symbol_id = :a ' +
        'ORDER BY f.path, r.start_line, r.start_col, r.kind', [FSet[MI].Id]);
      try
        var Others: TArray<TCoSite>:= nil;
        var OtherKinds: TArray<string>:= nil;
        while not Q.Eof do
        begin
          var S: TCoSite;
          S.FileId:= Q.Fields[1].AsLargeInt;
          S.Path:= Q.Fields[2].AsString;
          S.Line:= Q.Fields[3].AsInteger;
          S.Col:= Q.Fields[4].AsInteger;
          S.EndCol:= Q.Fields[5].AsInteger;
          S.Member:= MI;
          var Where:= Format('%s:%d', [ExtractFileName(S.Path), S.Line]);
          var Confidence:= Q.Fields[6].AsString;
          if (Confidence <> '') and (Confidence <> 'certain') then
            Refuse(corAmbiguousCall, '%s: the call of %s at %s is %s, not certain', [FReq.Target, FSet[MI].QName, Where,
              Confidence]);
          if Q.Fields[7].AsString = 'address' then
            Refuse(corAmbiguousCall, '%s: the address of %s is taken at %s; with two overloads it is ambiguous',
              [FReq.Target, FSet[MI].QName, Where]);
          var Key:= Format('%d|%d|%d', [S.FileId, S.Line, S.Col]);
          if Q.Fields[0].AsString = 'call' then
          begin
            if not Seen.ContainsKey(Key) then Result:= Result + [S];
            Seen.AddOrSetValue(Key, True);
          end
          else
          begin
            Others:= Others + [S];
            OtherKinds:= OtherKinds + [Q.Fields[0].AsString];
          end;
          Q.Next;
        end;
        { a non-call reference at the position of a call is the same token; any other is a use as a value }
        for var I:= 0 to High(Others) do
          if not Seen.ContainsKey(Format('%d|%d|%d', [Others[I].FileId, Others[I].Line, Others[I].Col])) then
            Refuse(corAmbiguousCall, '%s: %s is used as a value (%s) at %s:%d; with two overloads it is ambiguous',
              [FReq.Target, FSet[MI].QName, OtherKinds[I], ExtractFileName(Others[I].Path), Others[I].Line]);
      finally
        Q.Free;
      end;
    end;
  finally
    Seen.Free;
  end;
end;

{ The declared type of the variable, parameter, field or constant a reference at this position binds to; '' when
  the index does not say. }
function TOverloadPlanner.SymbolTypeAt(pFileId: Int64; pLine, pCol: Integer): string;
begin
  Result:= '';
  var Q:= Query('SELECT COALESCE(s.signature, ''''), s.kind FROM refs r JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.file_id = :a AND r.start_line = :b AND r.start_col = :c', [pFileId, pLine, pCol]);
  try
    if Q.Eof or not MatchStr(Q.Fields[1].AsString, ['var', 'local_var', 'param', 'field', 'const']) then Exit;
    var Sig:= Q.Fields[0].AsString;
    var Colon:= Pos(':', Sig);
    if Colon > 0 then Sig:= Copy(Sig, Colon + 1, MaxInt);
    var Stop:= Sig.IndexOfAny(['=', ';']);
    if Stop >= 0 then Sig:= Copy(Sig, 1, Stop);
    Result:= Trim(Sig);
  finally
    Q.Free;
  end;
end;

{ Does the argument prove the call stays on pOld: a variable the index types exactly as pOld (where pNew differs), or
  a literal pNew's type cannot take? }
function TOverloadPlanner.ArgStays(pSrc: TMaskedSource; const pSite: TCoSite; const pArg: TCoSpan;
  const pOld, pNew: TCoParam): Boolean;
begin
  var Text:= CleanSlice(pSrc, pArg.First, pArg.Last);
  if IsDelphiName(Text) then
  begin
    var At:= SkipBlanks(pSrc, pArg.First);
    var L:= pSrc.LineOf(At);
    var T:= SymbolTypeAt(pSite.FileId, L, At - pSrc.Starts[L] + 1);
    Exit((T <> '') and FTypes.Same(T, pSite.Path, pOld.TypeText, FSet[pSite.Member].Path) and
      not FTypes.Same(pNew.TypeText, FTarget.Path, T, pSite.Path));
  end;
  var Fam:= LiteralFamily(Text);
  Result:= (Fam <> '') and (Fam = TypeFamily(pOld.TypeText)) and (TypeFamily(pNew.TypeText) <> '') and
    (TypeFamily(pNew.TypeText) <> Fam);
end;

procedure TOverloadPlanner.CheckSite(const pSite: TCoSite);
begin
  var Old:= FSet[pSite.Member];
  var Where:= Format('%s:%d', [ExtractFileName(pSite.Path), pSite.Line]);
  var Src:= Source(pSite.Path);
  FReadFiles.AddOrSetValue(LowerCase(pSite.Path), pSite.Path);
  var NameStart:= Src.OffsetOf(pSite.Line, pSite.Col);
  var NameEnd:= Src.OffsetOf(pSite.Line, pSite.EndCol);
  if not SameText(Copy(Src.Masked, NameStart, NameEnd - NameStart), FName) then
    Refuse(corUnparsedSite, '%s: the call at %s is "%s"', [FReq.Target, Where, Trim(Copy(Src.Masked, NameStart,
      NameEnd - NameStart))]);
  var J:= SkipBlanks(Src, NameEnd);
  if (J <= Length(Src.Masked)) and (Src.Masked[J] = '<') then
    Refuse(corUnparsedSite, '%s: the call at %s names generic arguments', [FReq.Target, Where]);
  var Args: TArray<TCoSpan>:= nil;
  if (J <= Length(Src.Masked)) and (Src.Masked[J] = '(') then
  begin
    var Close:= MatchParen(Src, J);
    if Close = 0 then Refuse(corUnparsedSite, '%s: the argument list at %s is not closed', [FReq.Target, Where]);
    if CleanSlice(Src, J + 1, Close - 1) <> '' then Args:= SplitTop(Src, J + 1, Close - 1, ',');
  end;
  var K:= Length(Args);
  if not Accepts(FNew, K) then Exit;
  var Same:= True;
  var Stays:= False;
  for var I:= 0 to Min(K, Length(Old.Items)) - 1 do
    if FTypes.ParamKey(Old.Items[I], Old.Path) <> FTypes.ParamKey(FNew[I], FTarget.Path) then
    begin
      Same:= False;
      if ArgStays(Src, pSite, Args[I], Old.Items[I], FNew[I]) then Stays:= True;
    end;
  if Same then
    Refuse(corAmbiguousCall, '%s: the call at %s passes %d argument(s), which the new overload %s takes with the same ' +
      'types (E2251 ambiguous overloaded call)', [FReq.Target, Where, K, RenderList(FNew)]);
  if not Stays then
    Refuse(corAmbiguousCall, '%s: the call at %s passes %d argument(s) the new overload %s also takes; the plan ' +
      'cannot prove it stays on %s%s', [FReq.Target, Where, K, RenderList(FNew), Old.QName, RenderList(Old.Items)]);
end;

{ An unresolved reference of the routine's name may be a call the index could not bind -- unless (library store
  given) its file's uses closure is wholly known and does not reach the target's unit. }
procedure TOverloadPlanner.CheckUnresolved;

  { Why a use of the name in this file may mean the routine; '' when it cannot. }
  function WhyIn(pFileId: Int64): string;
  begin
    if FReq.LibraryStore = nil then Exit('no library store to prove its uses closure');
    if FClosure = nil then FClosure:= TCsUnitClosure.Create(FStore, FReq.LibraryStore);
    var Gaps: TArray<TUnitGap>;
    if not FClosure.MayReach(pFileId, [FTarget.FileId], Result, Gaps) then
      Result:= FClosure.WhyBlocked(Gaps, FName, FReq.SearchPath, True, FNotSeen);
  end;

begin
  var Q:= Query('SELECT r.file_id, f.path, r.start_line FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.symbol_id IS NULL AND r.name_text = :a COLLATE NOCASE AND r.kind IN (''call'', ''read'', ''member-access'') ' +
    'AND NOT EXISTS (SELECT 1 FROM refs r2 JOIN call_edges e ON e.ref_id = r2.id WHERE r2.file_id = r.file_id ' +
    'AND r2.start_line = r.start_line AND r2.start_col = r.start_col) ORDER BY f.path, r.start_line, r.start_col', [FName]);
  try
    while not Q.Eof do
    begin
      var Why:= WhyIn(Q.Fields[0].AsLargeInt);
      if Why <> '' then
        Refuse(corAmbiguousCall, '%s: an unresolved reference %s at %s:%d may be a call the index could not bind (%s)',
          [FReq.Target, FName, ExtractFileName(Q.Fields[1].AsString), Q.Fields[2].AsInteger, Why]);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for var Place: TCsPlace in UnreadUses(FConn, FName) do
  begin
    var Why:= WhyIn(Place.FileId);
    if Why <> '' then
      Refuse(corUnreadBranch, '%s: %s at %s:%d stands in a branch of a conditional that the index did not read; a call there could bind to the new routine (%s)',
        [FReq.Target, FName, ExtractFileName(Place.Path), Place.Line, Why]);
  end;
end;

{ One guarded edit replacing a whole line with pText (which may hold line breaks). }
procedure TOverloadPlanner.AddLineEdit(pSrc: TMaskedSource; const pPath: string; pLine: Integer; const pText: string);
begin
  var E:= Default(TTextEdit);
  E.FilePath:= pPath;
  E.Kind:= tekReplaceLines;
  E.Line:= pLine;
  E.EndLine:= pLine;
  E.Text:= pText;
  E.ExpectText:= LineText(pSrc, pLine);
  E.AtomGroup:= FGroup;
  E.Owner:= FGroup;
  FEdits.Add(E);
end;

{ The declaring header gains `overload;` (when it lacks it) and, for a separate declaration, the new declaration on
  the next line; the new implementation follows the old one's `end;`. }
procedure TOverloadPlanner.PlanEdits(const pBodyCall: string);
begin
  for var Path in [FDecl.Path, FImpl.Path] do
    if not UnderRoots(Path) then
      Refuse(corOutsideRoots, '%s: the header in %s lies outside the roots', [FReq.Target, ExtractFileName(Path)]);
  var NewList:= if Length(FNew) = 0 then '' else RenderList(FNew);
  var DSrc:= Source(FDecl.Path);
  var DL:= DSrc.LineOf(FDecl.LastSemi);
  var DText:= LineText(DSrc, DL);
  if not FDecl.HasOverload then
  begin
    var OL: Integer:= DSrc.LineOf(FDecl.OverloadAt);
    var OText: string:= LineText(DSrc, OL);
    var Cut: Integer:= FDecl.OverloadAt - DSrc.Starts[OL] + 1;
    OText:= Copy(OText, 1, Cut) + ' overload;' + Copy(OText, Cut + 1, MaxInt);
    if OL = DL then DText:= OText else AddLineEdit(DSrc, FDecl.Path, OL, OText);
  end;
  var ISrc:= Source(FImpl.Path);
  var HL:= ISrc.LineOf(FImpl.NameStart);
  var EL:= FTarget.ImplEnd;
  var Where:= Format('%s:%d', [ExtractFileName(FImpl.Path), EL]);
  if (EL <= ISrc.LineOf(FImpl.LastSemi)) or (EL >= Length(ISrc.Starts)) then
    Refuse(corUnparsedSite, '%s: the implementation of %s sits on its header''s line', [Where, FName]);
  if not SameText(Trim(Copy(ISrc.Masked, ISrc.Starts[EL], ISrc.LineEnd(EL) - ISrc.Starts[EL])), 'end;') then
    Refuse(corUnparsedSite, '%s: the implementation of %s does not end on a line of its own ("end;")', [Where, FName]);
  if not FImplOnly then
  begin
    var NL:= DSrc.LineOf(FDecl.NameStart);
    DText:= DText + CCrLf + Copy(DSrc.Text, DSrc.Starts[NL], FDecl.NameStart - DSrc.Starts[NL]) + FName + NewList +
      FDecl.ResultText + '; overload;' + (if FDecl.IsStatic then ' static;' else '');
  end;
  if DText <> LineText(DSrc, DL) then AddLineEdit(DSrc, FDecl.Path, DL, DText);
  var HLine:= LineText(ISrc, HL);
  var Indent:= Copy(HLine, 1, Length(HLine) - Length(TrimLeft(HLine)));
  var Prefix:= Copy(ISrc.Text, ISrc.Starts[HL] + Length(Indent), FImpl.NameStart - ISrc.Starts[HL] - Length(Indent));
  var Body:= Indent + CBodyIndent + (if FDecl.ResultText <> '' then 'Result := ' else '') + pBodyCall + ';';
  AddLineEdit(ISrc, FImpl.Path, EL, LineText(ISrc, EL) + CCrLf + CCrLf + Indent + Prefix + FName + NewList +
    FDecl.ResultText + ';' + (if FImplOnly then ' overload;' else '') + CCrLf + Indent + 'begin' + CCrLf + Body + CCrLf +
    Indent + 'end;');
end;

{ Every file the plan edits or read a call from must be as the index saw it. }
procedure TOverloadPlanner.CheckFresh;
begin
  for var E in FEdits do
    FReadFiles.AddOrSetValue(LowerCase(E.FilePath), E.FilePath);
  var Keys:= FReadFiles.Keys.ToArray;
  TArray.Sort<string>(Keys);
  for var K in Keys do
    if not IsFileCurrent(FStore, FReadFiles[K]) then
      Refuse(corStaleFile, '%s changed since it was indexed; reindex, then plan again', [ExtractFileName(FReadFiles[K])]);
end;

procedure TOverloadPlanner.Run(var pPlan: TCreateOverloadPlan);
begin
  if Trim(FReq.Target) = '' then Refuse(corBadRequest, 'no target routine given', []);
  FindTarget;
  CheckTarget;
  ReadHeaders;
  LoadSet;
  if FTarget.ParentKind = 'class' then
  begin
    CheckPublished;
    WalkHeritage(FConn, FTarget.ParentHeritage, 0, False);
  end;
  ParseRequest;
  pPlan.Existing:= RenderList(FDecl.Items);
  pPlan.NewList:= RenderList(FNew);
  pPlan.BodyCall:= FName + (if Length(FBodyArgs) > 0 then '(' + string.Join(CArgSep, FBodyArgs) + ')' else '');
  CheckCollision;
  CheckSelfCall;
  var Sites: TArray<TCoSite>:= CollectSites;
  CheckNamesakes(Sites);
  for var S in Sites do
  begin
    CheckSite(S);
    var C: TCreateOverloadSite;
    C.FilePath:= S.Path;
    C.Line:= S.Line;
    pPlan.CallSites:= pPlan.CallSites + [C];
  end;
  CheckUnresolved;
  PlanEdits(pPlan.BodyCall);
  CheckFresh;
  FEdits.Sort(TComparer<TTextEdit>.Construct(
    function(const pA, pB: TTextEdit): Integer
    begin
      Result:= CompareText(pA.FilePath, pB.FilePath);
      if Result = 0 then Result:= pA.Line - pB.Line;
    end));
  pPlan.Edits:= FEdits.ToArray;
  pPlan.NotSeen:= FNotSeen;
end;

function PlanCreateOverload(const pStore: ISymbolStore; const pRequest: TCreateOverloadRequest): TCreateOverloadPlan;
begin
  Result:= Default(TCreateOverloadPlan);
  Result.Target:= pRequest.Target;
  if (pStore = nil) or (pStore is not TSQLiteSymbolStore) then
  begin
    Result.Refusal:= corNoTarget;
    Result.Reason:= 'no SQLite index';
    Exit;
  end;
  var Planner:= TOverloadPlanner.Create(pStore, pRequest);
  try
    try
      Planner.Run(Result);
    except
      on E: ECoRefused do
      begin
        Result.Refusal:= E.Why;
        Result.Reason:= E.Message;
        Result.Edits:= nil;
        Result.CallSites:= nil;
      end;
    end;
  finally
    Planner.Free;
  end;
end;

function RenderCreateOverloadPlan(const pPlan: TCreateOverloadPlan): string;
begin
  var Lines: TArray<string>:= ['create-overload ' + pPlan.Target];
  if pPlan.Refused then
    Lines:= Lines + [Format('refused: %s: %s', [CreateOverloadRefusalCode(pPlan.Refusal), pPlan.Reason])]
  else
  begin
    Lines:= Lines + ['existing: ' + pPlan.Existing, 'new: ' + pPlan.NewList, 'body: ' + pPlan.BodyCall,
      Format('call sites: %d', [Length(pPlan.CallSites)])];
    for var Unseen: string in pPlan.NotSeen do Lines:= Lines + ['not seen: ' + Unseen];
    for var E in pPlan.Edits do
      if E.Kind = tekReplaceInLine then
        Lines:= Lines + [Format('edit %s:%d:%d-%d "%s" -> "%s"', [ExtractFileName(E.FilePath), E.Line, E.Col, E.EndCol,
          E.ExpectText, E.Text])]
      else
        Lines:= Lines + [Format('edit %s:%d-%d "%s" -> "%s"', [ExtractFileName(E.FilePath), E.Line, E.EndLine,
          E.ExpectText, E.Text.Replace(CCrLf, '\n')])];
  end;
  Result:= string.Join(CCrLf, Lines);
end;

end.
