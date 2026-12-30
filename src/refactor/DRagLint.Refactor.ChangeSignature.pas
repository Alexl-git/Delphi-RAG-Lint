unit DRagLint.Refactor.ChangeSignature;

// ---------------------------------------------------------------------------
// change-signature, first slice (2.1 wave, refactoring track): the PLAN only. Nothing here writes a file; the verb,
// the compile gate and --apply come in the next slice, interface methods and override families in the one after.
//
// Three operations on one routine: add a parameter (its value written at every call site), remove a parameter the
// body never reads, reorder the parameters. The plan is the declaration header, the implementation header and every
// call site the index knows as a CERTAIN caller, each as a guarded TTextEdit of one atomic group. Anything the index
// cannot prove is REFUSED with a named reason (TChangeSignatureRefusal); the planner never guesses.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Refactor.TextEdit;

type
  /// <summary>The three change-signature operations.</summary>
  /// <remarks>csoAdd: a new parameter, its value written at every call site. csoRemove: a parameter no body reads.
  /// csoReorder: the same parameters in a new order.</remarks>
  TChangeSignatureOp = (csoAdd, csoRemove, csoReorder);

  /// <summary>Why a plan was refused; csrNone = planned.</summary>
  /// <remarks>
  /// Each value has a stable code (ChangeSignatureRefusalCode) that a verb prints and a test asserts.
  /// csrBadRequest: the request itself is invalid (unknown parameter, no permutation, a parameter without a default
  /// after defaulted ones). csrNoTarget / csrAmbiguousTarget: no routine, or several (overloads: add /N, N = arity).
  /// csrStaleFile: a file the plan edits changed since it was indexed. csrAmbiguousCaller: an ambiguous call edge to
  /// the routine, or an unresolved reference that carries its name. csrMethodPointer: the routine is used other than
  /// as a call (@Routine, an event assignment, a property accessor). csrDfmHandler: a .dfm binds an event to its
  /// name. csrOverloadCollision: the new signature equals a sibling overload's. csrOverrideFamily: virtual, dynamic,
  /// override, abstract or message. csrInterfaceMethod: declared in an interface, or the name of a member of an
  /// interface its class implements (or of an implemented interface that is not in the index). csrExternal: an
  /// external routine. csrCallerOutsideIndex: an edit would land outside the request's Roots, or in a file that does
  /// not exist. csrParamRead: remove of a parameter the body reads. csrArgumentHasCall: an argument holding a call
  /// would be dropped, or two of them would swap evaluation order, or an argument that is not proved to be only read (a call
  /// without brackets, a property, a name the index does not know) would be dropped or evaluated in another order. csrOmittedArgument: a call site omits a defaulted
  /// argument the new order needs. csrUnparsedSite: a header or call site the planner cannot read with certainty
  /// (generic call, bare inherited, attribute on a parameter, nested or overlapping sites).
  /// csrFamilyOutsideIndex: a member of the routine's dispatch family (interface method, implementor, virtual base,
  /// override) may exist where the plan cannot edit it: an override whose base is not in the index, an implementor
  /// answering through a method the index lacks, a library implementor, a project unit the index does not resolve
  /// (or, with a library store, any unit neither index resolves), or a member header outside Roots.
  /// csrFamilyMismatch: the family cannot take one positional change: a method resolution clause
  /// (`procedure I.M = Other`), a delegated (`implements`) answer, members with other parameter counts, or too many
  /// members. An added parameter whose name a member already uses (a parameter, or a declaration or reference in its
  /// body) is csrBadRequest, and so is `Result` on a function and `Self` on a method (the implicit locals, E2004).
  /// csrUnreadBranch: the name stands in a branch of a conditional that the index did not read, in a unit that can
  /// reach the routine; a call there would keep its old arguments.
  /// csrCommentInList: a comment the rewrite cannot keep -- any comment in a header's parameter list (the header is
  /// rendered from its parameters), a `//` comment or a directive in a rewritten argument list, a comment on an
  /// argument that is removed, or one between the routine name and its `(`. A block comment inside a kept argument
  /// is not refused: it moves with that argument.
  /// Since R06 a virtual / override / abstract method or an interface method is planned as its whole family;
  /// csrOverrideFamily remains for message methods and csrInterfaceMethod for an interface the index cannot see.
  /// </remarks>
  TChangeSignatureRefusal = (csrNone, csrBadRequest, csrNoTarget, csrAmbiguousTarget, csrStaleFile, csrAmbiguousCaller,
    csrMethodPointer, csrDfmHandler, csrOverloadCollision, csrOverrideFamily, csrInterfaceMethod, csrExternal,
    csrCallerOutsideIndex, csrParamRead, csrArgumentHasCall, csrOmittedArgument, csrUnparsedSite,
    csrFamilyOutsideIndex, csrFamilyMismatch, csrCommentInList, csrUnreadBranch);

  /// <summary>One change-signature request.</summary>
  /// <remarks>Fields an operation does not use are ignored. Default(TChangeSignatureRequest) plus Target and the
  /// operation's own fields is a complete request.</remarks>
  TChangeSignatureRequest = record
    /// <summary>The routine's qualified name (unit.class.method or unit.routine); a suffix /N picks the overload
    /// with N parameters, `(Integer, string)` the one with these types.</summary>
    Target: string;
    /// <summary>1-based line of the routine's heading or of its body, for an overload; 0 = not given.</summary>
    Line: Integer;
    /// <summary>The operation.</summary>
    Op: TChangeSignatureOp;
    /// <summary>csoAdd: the new parameter as declared, e.g. 'const pTag: string' (no default here).</summary>
    AddDecl: string;
    /// <summary>csoAdd: the value written at every call site, e.g. '''t''' or '0'; required.</summary>
    AddDefault: string;
    /// <summary>csoAdd: 1-based position of the new parameter; 0 = last.</summary>
    AddAt: Integer;
    /// <summary>csoAdd: also declare the parameter with '= AddDefault'; only legal when it becomes the last.</summary>
    KeepDefault: Boolean;
    /// <summary>csoRemove: the parameter's name.</summary>
    RemoveName: string;
    /// <summary>csoReorder: every parameter name exactly once, in the new order.</summary>
    NewOrder: TArray<string>;
    /// <summary>Folders the plan may edit; empty = no bound. An edit outside them refuses the plan.</summary>
    Roots: TArray<string>;
    /// <summary>The platform library index; nil = R04 behaviour (every unresolved reference of the routine's name
    /// refuses, and only an unresolved `in` entry of the project file counts as a unit outside the index).</summary>
    /// <remarks>With it, an unresolved reference in a file whose uses closure reaches no family member's unit is ignored. A unit that
    /// neither index resolves is searched and read: it blocks the plan only when it names the routine.</remarks>
    LibraryStore: ISymbolStore;
    /// <summary>The folders of the project's search path, where a unit outside the index is looked for; empty = no project is known.</summary>
    SearchPath: TArray<string>;
  end;

  /// <summary>One certain call site of the routine.</summary>
  TChangeSignatureSite = record
    /// <summary>The file.</summary>
    FilePath: string;
    /// <summary>1-based line of the routine's name.</summary>
    Line: Integer;
  end;

  /// <summary>The result of PlanChangeSignature: the edits, or the refusal.</summary>
  /// <remarks>When Refusal is not csrNone, Edits is empty and Reason names the blocker with a file name and line.
  /// Every edit carries ExpectText (the stale-position guard) and the same AtomGroup, so an applier writes all of
  /// them or none.</remarks>
  TChangeSignaturePlan = record
    /// <summary>The request's Target, as given.</summary>
    Target: string;
    /// <summary>The request's operation.</summary>
    Op: TChangeSignatureOp;
    /// <summary>csrNone = planned.</summary>
    Refusal: TChangeSignatureRefusal;
    /// <summary>Why it was refused; '' when planned.</summary>
    Reason: string;
    /// <summary>The parameter list before, rendered: '(A: Integer; const B: string)' or '()'.</summary>
    Before: string;
    /// <summary>The parameter list after, rendered the same way.</summary>
    After: string;
    /// <summary>The certain call sites the plan edits or proved need no edit.</summary>
    CallSites: TArray<TChangeSignatureSite>;
    /// <summary>The edits, sorted by file, line and column.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>One line for each used unit that was found nowhere, so that its calls and overrides are unknown.</summary>
    NotSeen: TArray<string>;
    /// <summary>True when the plan was refused.</summary>
    /// <returns>Refusal &lt;&gt; csrNone.</returns>
    function Refused: Boolean;
  end;

/// <summary>Plans one change-signature: reads the index and the source files, writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with csrNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan, or a refusal with its reason.</returns>
/// <remarks>Only CERTAIN call edges are call sites. The plan covers the declaration header, the implementation
/// header (left alone when it omits the parameter list and the routine had parameters) and every call site.
/// A block comment inside a kept argument moves with it (that argument's text is kept as written); every other
/// comment in a rewritten list refuses with csrCommentInList, so none is dropped. A call site whose argument list
/// spans lines is rewritten onto its first line. Not thread-safe per store connection.</remarks>
function PlanChangeSignature(const pStore: ISymbolStore; const pRequest: TChangeSignatureRequest): TChangeSignaturePlan;

/// <summary>The stable code of a refusal, e.g. 'method-pointer'.</summary>
/// <param name="pRefusal">The refusal.</param>
/// <returns>The code; 'none' for csrNone.</returns>
function ChangeSignatureRefusalCode(pRefusal: TChangeSignatureRefusal): string;

/// <summary>A deterministic text form of a plan, for golden tests and the plan print.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>CRLF-separated lines; files are named without their folder, so two runs on two copies compare
/// byte-equal.</returns>
function RenderChangeSignaturePlan(const pPlan: TChangeSignaturePlan): string;

implementation

uses
  DRagLint.Core.Model, DRagLint.Core.DelphiName,
  System.SysUtils, System.Classes, System.StrUtils, System.Math, System.IOUtils, System.Generics.Collections,
  System.Generics.Defaults, System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.Refactor.RedundantCast, DRagLint.Refactor.TextScan, DRagLint.Refactor.ChangeSignature.Family, DRagLint.Refactor.UnitGap, DRagLint.Storage.SQLite;

const
  CRoutineKinds = '''method'',''function'',''procedure'',''constructor'',''destructor''';
  CMaxHeritageDepth = 32;     // a heritage walk deeper than this is a cycle in the index, not a real hierarchy
  CHeaderScanChars  = 4000;   // how far past its first line a header's name may lie
  CColBits          = 20;     // position key: line in the high bits, column in the low CColBits
  CArgSep           = ', ';
  CParamSep         = '; ';
  CCrLf             = #13#10;
  CNoGroup          = -1;
  CAdded            = -1;     // Map entry of the added parameter

type
  /// <summary>One parameter as declared.</summary>
  TParamItem = record
    Modifier: string;     // '', const, var, out, constref
    Name: string;
    TypeText: string;     // '' = untyped (var X)
    DefaultText: string;  // '' = no default
    Group: Integer;       // items of one declaration group (A, B: Integer) share it; CNoGroup = a group of its own
  end;

  /// <summary>A routine header found in a source: where its name and its parameter list are.</summary>
  THeader = record
    Path: string;
    NameStart: Integer;   // 1-based offset of the name
    NameEnd: Integer;     // offset one past it
    Open: Integer;        // offset of '('; 0 = the header has no parameter list
    Close: Integer;       // offset of the matching ')'
    Items: TArray<TParamItem>;
    IsFunction: Boolean;  // a ':' (the result type) follows the parameter list or the name
  end;

  /// <summary>One certain call of the target.</summary>
  TCallSite = record
    Path: string;
    FileId: Int64;
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
  end;

  /// <summary>One argument of a call: offsets of its first and last character.</summary>
  TArgSpan = TTextSpan;

  /// <summary>The span an edit occupies, for the overlap check.</summary>
  TEditSpan = record
    Key: string;
    Lo: Integer;
    Hi: Integer;
  end;

  /// <summary>Raised inside the planner to stop with a refusal; never leaves PlanChangeSignature.</summary>
  ECsRefused = class(Exception)
  public
    Why: TChangeSignatureRefusal;
    constructor Create(pWhy: TChangeSignatureRefusal; const pReason: string);
  end;

  /// <summary>One planning run. Owns the source cache; reads the index through one connection.</summary>
  TSigPlanner = class  // dl:ok god-class@5bcf, high-response@5bcf -- REVIEWED 2026-12-20 R04: one planning run (index reads, header/call parsing, edit building) sharing one source cache and one refusal path; the same shape as TNarrowPlanner -- splitting it spreads one proof over several classes
  strict private
    FStore: ISymbolStore;
    FConn: TFDConnection;
    FReq: TChangeSignatureRequest;
    FSources: TObjectDictionary<string, TMaskedSource>;
    FCallKeys: TObjectDictionary<Int64, TList<Int64>>;
    FBoundCallKeys: TObjectDictionary<Int64, TDictionary<Int64, Boolean>>;
    FPlainNames: TObjectDictionary<Int64, TDictionary<Int64, Boolean>>;
    FEdits: TList<TTextEdit>;
    FSpans: TList<TEditSpan>;
    FGroup: string;
    { the target }
    FId: Int64;
    FName: string;
    FParamCount: Integer;
    { the target's dispatch family (Members[0] = the target) and, when needed, the uses closure }
    FFamily: TCsFamily;
    FClosure: TCsUnitClosure;
    FMustFind: Boolean; { a call in a unit that is not found could change its meaning }
    FNotSeen: TArray<string>;
    FWalked: TDictionary<Int64, Boolean>; { the types WalkHeritage has judged }
    { the change }
    FMap: TArray<Integer>;
    FAdded: TParamItem;
    function Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
    function Source(const pPath: string): TMaskedSource;
    function UnderRoots(const pPath: string): Boolean;
    function CallKeys(pFileId: Int64): TList<Int64>;
    function IsBoundCallAt(pFileId: Int64; pLine, pCol: Integer): Boolean;
    function ArgHasCall(pSrc: TMaskedSource; pFileId: Int64; const pArg: TArgSpan): Boolean;
    function PlainNames(pFileId: Int64): TDictionary<Int64, Boolean>;
    procedure RequirePlain(pSrc: TMaskedSource; const pSite: TCallSite; const pArg: TArgSpan; const pWhat: string);
    procedure FindTarget;
    procedure GatherFamily;
    function OnlyOwnUnits: Boolean;
    function OldCallChangesMeaning(const pOld, pNew: TArray<TParamItem>): Boolean;
    procedure CheckGaps(const pOld, pNew: TArray<TParamItem>);
    function OverloadScopes(pConn: TFDConnection; const pM: TCsMember): TDictionary<Int64, Boolean>;
    procedure CheckRebinding(const pM: TCsMember; const pOld, pNew: TArray<TParamItem>; const pSites: TArray<TCallSite>);
    function ArgCountAt(const pPath: string; pLine, pEndCol: Integer): Integer;
    procedure CheckUncertainCalls(const pM: TCsMember; const pOld: TArray<TParamItem>);
    procedure CheckMember(const pM: TCsMember);
    procedure WalkHeritage(const pHeritage: string; pDepth: Integer; pIsInterface: Boolean);
    function ReadHeader(const pPath: string; pLine: Integer): THeader;
    function BuildNew(const pOld: TArray<TParamItem>): TArray<TParamItem>;
    procedure CheckDefaultOrder(const pItems: TArray<TParamItem>);
    function Mapped(const pOld: TArray<TParamItem>; pWithDefault: Boolean): TArray<TParamItem>;
    procedure CheckAddedName(const pM: TCsMember; const pOld: TArray<TParamItem>; pIsFunction: Boolean);
    procedure CheckRemoveRead(const pM: TCsMember; const pName: string);
    procedure CheckOverloads(const pM: TCsMember; const pNew: TArray<TParamItem>);
    procedure CheckMemberChange(const pM: TCsMember; const pOld, pNew: TArray<TParamItem>; pIsFunction: Boolean);
    procedure CheckDfm;
    function CollectSites: TArray<TCallSite>;
    procedure CheckUnresolved;
    procedure AddSpanEdit(pSrc: TMaskedSource; const pPath: string; pLo, pHiExcl: Integer; const pText: string);
    procedure PlanHeader(const pHeader: THeader; const pNew: TArray<TParamItem>; pOutside: TChangeSignatureRefusal);
    procedure PlanMember(const pM: TCsMember; const pDecl: THeader; const pNew: TArray<TParamItem>; pIsTarget: Boolean);
    function InFamilyBody(const pPath: string; pLine: Integer): Boolean;
    procedure CheckSiteComments(pSrc: TMaskedSource; const pWhere: string; pNameEnd, pOpen, pClose: Integer;
      const pArgs: TArray<TArgSpan>; const pUsed: TArray<Boolean>);
    procedure PlanSite(const pSite: TCallSite);
    procedure CheckFresh;
  public
    constructor Create(const pStore: ISymbolStore; const pReq: TChangeSignatureRequest);
    destructor Destroy; override;
    procedure Run(var pPlan: TChangeSignaturePlan);
  end;

constructor ECsRefused.Create(pWhy: TChangeSignatureRefusal; const pReason: string);
begin
  inherited Create(pReason);
  Why:= pWhy;
end;

{ Stops the plan with a refusal. }
procedure Refuse(pWhy: TChangeSignatureRefusal; const pFmt: string; const pArgs: array of const); noreturn;
begin
  raise ECsRefused.Create(pWhy, Format(pFmt, pArgs));
end;

function TChangeSignaturePlan.Refused: Boolean;
begin
  Result:= Refusal <> csrNone;
end;

function ChangeSignatureRefusalCode(pRefusal: TChangeSignatureRefusal): string;
const
  CCodes: array[TChangeSignatureRefusal] of string = ('none', 'bad-request', 'no-target', 'ambiguous-target',
    'stale-file', 'ambiguous-caller', 'method-pointer', 'dfm-handler', 'overload-collision', 'override-family',
    'interface-method', 'external', 'caller-outside-index', 'param-read', 'argument-has-call', 'omitted-argument',
    'unparsed-site', 'family-outside-index', 'family-mismatch', 'comment-in-list', 'unread-branch');
begin
  Result:= CCodes[pRefusal];
end;

function OpName(pOp: TChangeSignatureOp): string;
const
  CNames: array[TChangeSignatureOp] of string = ('add', 'remove', 'reorder');
begin
  Result:= CNames[pOp];
end;

{ ---- text helpers ------------------------------------------------------------------------------------------------- }

{ The items of the parameter list between pOpen '(' and pClose ')'. False when a group cannot be read with certainty
  (an attribute, a name that is not an identifier). }
function ParseParams(pSrc: TMaskedSource; pOpen, pClose: Integer;
  out pItems: TArray<TParamItem>): Boolean;
begin
  pItems:= nil;
  if Trim(CleanSlice(pSrc, pOpen + 1, pClose - 1)) = '' then Exit(True);
  var Group:= 0;
  for var Seg in SplitTop(pSrc, pOpen + 1, pClose - 1, ';') do
  begin
    if CleanSlice(pSrc, Seg.First, Seg.Last) = '' then Continue;
    var Colon:= FindTop(pSrc, Seg.First, Seg.Last, ':');
    var NamesLast:= if Colon > 0 then Colon - 1 else Seg.Last;
    var TypeText:= '';
    var DefaultText:= '';
    if Colon > 0 then
    begin
      var Eq:= FindTop(pSrc, Colon + 1, Seg.Last, '=');
      TypeText:= CleanSlice(pSrc, Colon + 1, if Eq > 0 then Eq - 1 else Seg.Last);
      if Eq > 0 then DefaultText:= CleanSlice(pSrc, Eq + 1, Seg.Last);
    end;
    var Names:= CleanSlice(pSrc, Seg.First, NamesLast);
    var Modifier:= '';
    var Space:= Pos(' ', Names);
    if Space > 0 then
    begin
      var Word:= LowerCase(Copy(Names, 1, Space - 1));
      if MatchStr(Word, ['const', 'var', 'out', 'constref']) then
      begin
        Modifier:= Word;
        Names:= Trim(Copy(Names, Space + 1, MaxInt));
      end;
    end;
    for var N in Names.Split([',']) do
    begin
      var Item: TParamItem;
      Item.Modifier:= Modifier;
      Item.Name:= Trim(N);
      Item.TypeText:= TypeText;
      Item.DefaultText:= DefaultText;
      Item.Group:= Group;
      if not IsDelphiName(Item.Name) then Exit(False);
      pItems:= pItems + [Item];
    end;
    Inc(Group);
  end;
  Result:= True;
end;

{ The parameter list of a signature text such as '(A, B: Integer): Integer'; empty when it has none. }
function ParamsOfSignature(const pSignature: string; out pItems: TArray<TParamItem>): Boolean;
begin
  pItems:= nil;
  var Src:= TMaskedSource.CreateFromText(pSignature);
  try
    var Open:= Pos('(', Src.Masked);
    if Open = 0 then Exit(True);
    var Close:= MatchParen(Src, Open);
    Result:= (Close > 0) and ParseParams(Src, Open, Close, pItems);
  finally
    Src.Free;
  end;
end;

function RenderItems(const pItems: TArray<TParamItem>): string;
begin
  Result:= '';
  var I:= 0;
  while I <= High(pItems) do
  begin
    var J:= I;
    while (J < High(pItems)) and (pItems[I].Group <> CNoGroup) and (pItems[J + 1].Group = pItems[I].Group) do Inc(J);
    var Part:= if pItems[I].Modifier <> '' then pItems[I].Modifier + ' ' else '';
    for var K:= I to J do
      Part:= Part + (if K > I then CArgSep else '') + pItems[K].Name;
    if pItems[I].TypeText <> '' then Part:= Part + ': ' + pItems[I].TypeText;
    if (I = J) and (pItems[I].DefaultText <> '') then Part:= Part + ' = ' + pItems[I].DefaultText;
    Result:= Result + (if I > 0 then CParamSep else '') + Part;
    I:= J + 1;
  end;
end;

function RenderList(const pItems: TArray<TParamItem>): string;
begin
  Result:= '(' + RenderItems(pItems) + ')';
end;

{ The overload key of a parameter list: what Delphi compares to tell two overloads apart. const / constref / none
  are one passing class, var / out another. }
function OverloadKey(const pItems: TArray<TParamItem>): string;
begin
  var Parts: TArray<string>:= nil;
  for var P in pItems do
    Parts:= Parts + [(if MatchStr(P.Modifier, ['var', 'out']) then 'ref' else 'val') + ':' +
      LowerCase(P.TypeText.Replace(' ', ''))];
  Result:= string.Join(';', Parts);
end;

{ The first identifier pName in pFrom..pStop followed by '(', ';' or ':' (a routine header's name); pNext = the
  offset of that character. }
function FindHeaderName(pSrc: TMaskedSource; pFrom, pStop: Integer; const pName: string;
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

{ Is the character at pAt part of a comment (or a directive)? The mask blanks them; a real blank stays a blank. }
function IsCommentAt(pSrc: TMaskedSource; pAt: Integer): Boolean;
begin
  Result:= (pSrc.Masked[pAt] = ' ') and not IsBlank(pSrc.Text[pAt]);
end;

{ Does pFirst..pLast hold a comment or a directive? }
function HasComment(pSrc: TMaskedSource; pFirst, pLast: Integer): Boolean;
begin
  for var I:= pFirst to pLast do
    if IsCommentAt(pSrc, I) then Exit(True);
  Result:= False;
end;

{ Does pFirst..pLast hold a // comment or a directive ({$ or (*$)? Joined onto one line, a // comment would swallow
  what follows it; a directive moved with an argument changes what compiles. A '//' or '{$' quoted inside a block
  comment counts too (refusing it is safe). }
function HasLineCommentOrDirective(pSrc: TMaskedSource; pFirst, pLast: Integer): Boolean;
begin
  for var I:= pFirst to pLast do
    if IsCommentAt(pSrc, I) and (MatchStr(Copy(pSrc.Text, I, Length('//')), ['//', '{$']) or
      (Copy(pSrc.Text, I, Length('(*$')) = '(*$')) then
      Exit(True);
  Result:= False;
end;

{ The text an argument is rewritten with: as written when it holds a comment (a block comment moves with it), else
  cleaned (blank runs folded). }
function ArgText(pSrc: TMaskedSource; const pArg: TTextSpan): string;
begin
  Result:= if HasComment(pSrc, pArg.First, pArg.Last) then Trim(Copy(pSrc.Text, pArg.First, pArg.Last - pArg.First + 1))
    else CleanSlice(pSrc, pArg.First, pArg.Last);
end;

{ ---- TSigPlanner -------------------------------------------------------------------------------------------------- }

constructor TSigPlanner.Create(const pStore: ISymbolStore; const pReq: TChangeSignatureRequest);
begin
  inherited Create;
  FStore:= pStore;
  FConn:= (pStore as TSQLiteSymbolStore).GetConnection;
  FReq:= pReq;
  FGroup:= 'change-signature:' + pReq.Target;
  FSources:= TObjectDictionary<string, TMaskedSource>.Create([doOwnsValues]);
  FCallKeys:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FWalked:= TDictionary<Int64, Boolean>.Create;
  FBoundCallKeys:= TObjectDictionary<Int64, TDictionary<Int64, Boolean>>.Create([doOwnsValues]);
  FPlainNames:= TObjectDictionary<Int64, TDictionary<Int64, Boolean>>.Create([doOwnsValues]);
  FEdits:= TList<TTextEdit>.Create;
  FSpans:= TList<TEditSpan>.Create;
end;

destructor TSigPlanner.Destroy;
begin
  FClosure.Free;
  FSpans.Free;
  FEdits.Free;
  FPlainNames.Free;
  FBoundCallKeys.Free;
  FWalked.Free;
  FCallKeys.Free;
  FSources.Free;
  inherited Destroy;
end;

{ An open query; params are :a, :b, ... in order. The caller frees it. }
function TSigPlanner.Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
begin
  Result:= OpenCsQuery(FConn, pSql, pArgs);
end;

function TSigPlanner.Source(const pPath: string): TMaskedSource;
begin
  var Key:= LowerCase(pPath);
  if FSources.TryGetValue(Key, Result) then Exit;
  if not TFile.Exists(pPath) then
    Refuse(csrCallerOutsideIndex, '%s: the index names this file but it is not on disk', [ExtractFileName(pPath)]);
  Result:= TMaskedSource.Create(pPath);
  FSources.Add(Key, Result);
end;

function TSigPlanner.UnderRoots(const pPath: string): Boolean;
begin
  if Length(FReq.Roots) = 0 then Exit(True);
  var Full:= ExpandFileName(pPath);
  for var R in FReq.Roots do
    if StartsText(IncludeTrailingPathDelimiter(ExpandFileName(R)), Full) then Exit(True);
  Result:= False;
end;

function PosKey(pLine, pCol: Integer): Int64;
begin
  Result:= (Int64(pLine) shl CColBits) or pCol;
end;

function KeyAt(pSrc: TMaskedSource; pOffset: Integer): Int64;
begin
  var L:= pSrc.LineOf(pOffset);
  Result:= PosKey(L, pOffset - pSrc.Starts[L] + 1);
end;

{ The positions of every call ref of a file, sorted. }
function TSigPlanner.CallKeys(pFileId: Int64): TList<Int64>;
begin
  if FCallKeys.TryGetValue(pFileId, Result) then Exit;
  Result:= TList<Int64>.Create;
  FCallKeys.Add(pFileId, Result);
  var Q:= Query('SELECT start_line, start_col FROM refs WHERE file_id = :a AND kind = ''call''', [pFileId]);
  try
    while not Q.Eof do
    begin
      Result.Add(PosKey(Q.Fields[0].AsInteger, Q.Fields[1].AsInteger));
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  Result.Sort;
end;

{ Does a call ref with a call edge (to any routine) start at this position? }
function TSigPlanner.IsBoundCallAt(pFileId: Int64; pLine, pCol: Integer): Boolean;
var
  Keys: TDictionary<Int64, Boolean>;
begin
  if not FBoundCallKeys.TryGetValue(pFileId, Keys) then
  begin
    Keys:= TDictionary<Int64, Boolean>.Create;
    FBoundCallKeys.Add(pFileId, Keys);
    var Q:= Query('SELECT r.start_line, r.start_col FROM refs r JOIN call_edges e ON e.ref_id = r.id ' +
      'WHERE r.file_id = :a AND r.kind = ''call''', [pFileId]);
    try
      while not Q.Eof do
      begin
        Keys.AddOrSetValue(PosKey(Q.Fields[0].AsInteger, Q.Fields[1].AsInteger), True);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
  Result:= Keys.ContainsKey(PosKey(pLine, pCol));
end;

function TSigPlanner.ArgHasCall(pSrc: TMaskedSource; pFileId: Int64; const pArg: TArgSpan): Boolean;
begin
  var Lo:= KeyAt(pSrc, pArg.First);
  var Hi:= KeyAt(pSrc, pArg.Last);
  for var K in CallKeys(pFileId) do
    if InRange(K, Lo, Hi) then Exit(True);
  Result:= False;
end;

{ Position -> True for each name of a file the index binds to something that is only read: a constant, a local, a parameter, a
  field, or the type or unit in front of one. False when one row at the position says otherwise: a property, a routine, a call,
  a variable of a routine type, which runs what it holds. A name without an entry is not known. }
function TSigPlanner.PlainNames(pFileId: Int64): TDictionary<Int64, Boolean>;
const
  READ_ONLY = [TSymbolKind.skConstDecl, TSymbolKind.skEnumValue, TSymbolKind.skLocalVar, TSymbolKind.skParam, TSymbolKind.skField,
    TSymbolKind.skEnum, TSymbolKind.skClass, TSymbolKind.skRecord, TSymbolKind.skInterface, TSymbolKind.skTypeAlias, TSymbolKind.skUnit];
  HOLDERS = [TSymbolKind.skLocalVar, TSymbolKind.skParam, TSymbolKind.skField];
begin
  if FPlainNames.TryGetValue(pFileId, Result) then Exit;
  Result:= TDictionary<Int64, Boolean>.Create;
  FPlainNames.Add(pFileId, Result);
  var Q:= Query('SELECT r.start_line, r.start_col, r.kind, r.symbol_id, (SELECT COUNT(*) FROM call_edges e WHERE e.ref_id = r.id) ' +
    'FROM refs r WHERE r.file_id = :a AND (r.symbol_id IS NOT NULL OR r.kind = ''call'')', [pFileId]);
  try
    while not Q.Eof do
    begin
      var Plain:= (not Q.Fields[3].IsNull) and (Q.Fields[2].AsString <> 'call') and (Q.Fields[4].AsInteger = 0);
      if Plain then
      begin
        var Bound:= FStore.GetSymbolById(Q.Fields[3].AsLargeInt);
        Plain:= (Bound.Kind in READ_ONLY) and not ((Bound.Kind in HOLDERS) and
          TNameRegEx.IsMatch(Bound.Signature, '^\s*(reference\s+to\s+)?(function\b|TFunc\s*<|TPredicate\s*<)', [roIgnoreCase]));
      end;
      var Key:= PosKey(Q.Fields[0].AsInteger, Q.Fields[1].AsInteger);
      var Before: Boolean;
      if Result.TryGetValue(Key, Before) then Plain:= Plain and Before;
      Result.AddOrSetValue(Key, Plain);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ Refuses unless each name of the argument is only read (PlainNames). The other way round -- looking for calls -- misses a call
  without brackets and a property with a getter, which are no refs of the kind call, and each name the index does not know. }
procedure TSigPlanner.RequirePlain(pSrc: TMaskedSource; const pSite: TCallSite; const pArg: TArgSpan; const pWhat: string);
const
  { a number or a character code is skipped as one piece; @ takes an address, [ after a name may read a default property }
  PIECES = '[$%#]\w+|\d\w*|[^\W\d]\w*|@|(?<=[\w)\]^])\s*\[';
  WORDS: array[0..12] of string = ('nil', 'true', 'false', 'and', 'or', 'xor', 'not', 'div', 'mod', 'shl', 'shr', 'in', 'is');
begin
  var Names:= PlainNames(pSite.FileId);
  for var Piece in TNameRegEx.Matches(Copy(pSrc.Masked, pArg.First, pArg.Last - pArg.First + 1), PIECES) do
  begin
    if CharInSet(Piece.Value[1], ['$', '%', '#', '0'..'9']) or MatchText(Piece.Value, WORDS) then Continue;
    var At:= pArg.First + Piece.Index - 1;
    var IsPlain:= False;
    if Names.TryGetValue(KeyAt(pSrc, At), IsPlain) and IsPlain then Continue;
    Refuse(csrArgumentHasCall, '%s: %s:%d: the argument "%s" would be %s, and reading "%s" may do more than give a value (' +
      'only a constant, a local variable, a parameter and a field are safe)',
      [FReq.Target, pSite.Path, pSrc.LineOf(At), CleanSlice(pSrc, pArg.First, pArg.Last), pWhat, Piece.Value]);
  end;
end;

procedure TSigPlanner.FindTarget;
begin
  var Found: TCsTarget;
  var Why: string;
  case FindCsTarget(FConn, FReq.Target, FReq.Line, Found, Why) of
    ctaBadRequest: Refuse(csrBadRequest, '%s', [Why]);
    ctaNone: Refuse(csrNoTarget, '%s', [Why]);
    ctaSeveral: Refuse(csrAmbiguousTarget, '%s', [Why]);
    ctaFound:
      begin
        FId:= Found.Id;
        FName:= Found.Name;
        FParamCount:= Found.ParamCount;
      end;
  end;
end;
{ Well-known RTL interfaces a project index without a library does not hold, with their members. }
function WellKnownInterfaceMembers(const pName: string; out pMembers: TArray<string>): Boolean;
begin
  Result:= True;
  pMembers:= nil;
  if MatchText(pName, ['IInterface', 'IUnknown']) then pMembers:= ['QueryInterface', '_AddRef', '_Release']
  else if SameText(pName, 'IDispatch') then
    pMembers:= ['QueryInterface', '_AddRef', '_Release', 'GetTypeInfoCount', 'GetTypeInfo', 'GetIDsOfNames', 'Invoke']
  else Result:= False;
end;

{ Walks a heritage list: refuses when an interface on it (or above it) declares a member of the target's name, or
  when an implemented interface is not in the index. An unknown first entry of a class is its ancestor class, which
  cannot make a non-virtual method part of a family. }
procedure TSigPlanner.WalkHeritage(const pHeritage: string; pDepth: Integer; pIsInterface: Boolean);
begin
  if (pHeritage = '') or (pDepth > CMaxHeritageDepth) then Exit;
  var Entries:= HeritageTypes(pHeritage);
  for var I:= 0 to High(Entries) do
  begin
    var E:= Trim(Entries[I]);
    var Lt:= Pos('<', E);
    if Lt > 0 then E:= Trim(Copy(E, 1, Lt - 1));
    var Dot:= LastDelimiter('.', E);
    if Dot > 0 then E:= Copy(E, Dot + 1, MaxInt);
    if E = '' then Continue;
    var Hit:= False;
    var Q:= Query('SELECT id, kind, COALESCE(heritage, '''') FROM symbols WHERE name = :a COLLATE NOCASE ' +
      'AND kind IN (''class'', ''interface'') ORDER BY id', [E]);
    try
      while not Q.Eof do
      begin
        Hit:= True;
        { by name: `Assert = class(DUnitX.Assert.Assert)` finds itself again }
        if FWalked.ContainsKey(Q.Fields[0].AsLargeInt) then
        begin
          Q.Next;
          Continue;
        end;
        FWalked.Add(Q.Fields[0].AsLargeInt, True);
        var Kind:= Q.Fields[1].AsString;
        if Kind = 'interface' then
        begin
          { a same-name member the family holds changes with the plan; any other is a family the edges miss }
          var M:= Query('SELECT id FROM symbols WHERE parent_id = :a AND name = :b COLLATE NOCASE ORDER BY id',
            [Q.Fields[0].AsLargeInt, FName]);
          try
            while not M.Eof do
            begin
              if not FFamily.Contains(M.Fields[0].AsLargeInt) then
                Refuse(csrInterfaceMethod, '%s: interface %s declares %s, which no dispatch edge links to the family',
                  [FReq.Target, E, FName]);
              M.Next;
            end;
          finally
            M.Free;
          end;
        end;
        WalkHeritage(Q.Fields[2].AsString, pDepth + 1, Kind = 'interface');
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    if Hit or ((I = 0) and not pIsInterface) then Continue;
    var Members: TArray<string>;
    if WellKnownInterfaceMembers(E, Members) then
    begin
      if MatchText(FName, Members) then
        Refuse(csrInterfaceMethod, '%s: %s declares %s', [FReq.Target, E, FName]);
    end
    else
      Refuse(csrInterfaceMethod, '%s: implements %s, which is not in the index; cannot prove it has no member %s',
        [FReq.Target, E, FName]);
  end;
end;

{ The target's dispatch family, judged; with a library store or a dispatched family also the uses closure. }
procedure TSigPlanner.GatherFamily;
begin
  FFamily:= GatherCsFamily(FStore, FReq.LibraryStore, FId);
  case FFamily.Verdict of
    cfvAmbiguous: Refuse(csrAmbiguousCaller, '%s: %s', [FReq.Target, FFamily.Reason]);
    cfvOutside: Refuse(csrFamilyOutsideIndex, '%s: %s', [FReq.Target, FFamily.Reason]);
    cfvMismatch: Refuse(csrFamilyMismatch, '%s: %s', [FReq.Target, FFamily.Reason]);
  end;
  if FFamily.Dispatched or (FReq.LibraryStore <> nil) then FClosure:= TCsUnitClosure.Create(FStore, FReq.LibraryStore);
end;

{ True when no code outside the declaring units can name a member of the family: private members, types of the implementation
  section, the program file. }
function TSigPlanner.OnlyOwnUnits: Boolean;
begin
  Result:= True;
  for var M: TCsMember in FFamily.Members do
  begin
    if SameText(ExtractFileExt(M.Path), '.dpr') then Continue;
    var Q:= Query('SELECT COALESCE(s.modifiers, ''''), COALESCE(s.section, ''''), COALESCE(p.section, ''''), COALESCE(p.modifiers, '''') FROM symbols s ' +
      'LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.id = :a', [M.Id]);
    try
      var IsPrivate: Boolean:= HasWord(Q.Fields[0].AsString, 'private') or HasWord(Q.Fields[3].AsString, 'private');
      var IsHidden: Boolean:= SameText(Q.Fields[1].AsString, 'implementation') or SameText(Q.Fields[2].AsString, 'implementation');
      Result:= Result and not Q.Eof and (IsPrivate or IsHidden);
    finally
      Q.Free;
    end;
  end;
end;

{ True when a call written for the old parameters could compile with the new ones and pass a value to another parameter: the same
  number of arguments fits both, and one of them stands for another parameter. }
function TSigPlanner.OldCallChangesMeaning(const pOld, pNew: TArray<TParamItem>): Boolean;

  function Needed(const pItems: TArray<TParamItem>): Integer;
  begin
    Result:= 0;
    for var P: TParamItem in pItems do
      if P.DefaultText = '' then Inc(Result);
  end;

begin
  Result:= False;
  for var Count: Integer:= Max(Needed(pOld), Needed(pNew)) to Min(Length(pOld), Length(pNew)) do
    for var I: Integer:= 0 to Count - 1 do Result:= Result or (FMap[I] <> I);
end;

{ The types whose routines form one overload set with those of pM: its own, its ancestors and its descendants, by name. For a routine of a unit,
  the units and `0`. }
function TSigPlanner.OverloadScopes(pConn: TFDConnection; const pM: TCsMember): TDictionary<Int64, Boolean>;
begin
  Result:= TDictionary<Int64, Boolean>.Create;
  var Up: TQueue<string>:= TQueue<string>.Create;
  var Down: TQueue<string>:= TQueue<string>.Create;
  var Asked: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    if pConn = FConn then Result.Add(pM.ParentId, True);
    if pM.ParentKind <> 'class' then Exit;
    for var Name: string in HeritageTypes(pM.ParentHeritage) do Up.Enqueue(CsBareType(Name));
    while Up.Count > 0 do
    begin
      var Name: string:= Up.Dequeue;
      if not Asked.TryAdd(LowerCase(Name), True) then Continue;
      var Q:= OpenCsQuery(pConn, 'SELECT id, COALESCE(heritage, '''') FROM symbols WHERE name = :a COLLATE NOCASE AND kind = ''class''', [Name]);
      try
        while not Q.Eof do
        begin
          Result.AddOrSetValue(Q.Fields[0].AsLargeInt, True);
          for var Next: string in HeritageTypes(Q.Fields[1].AsString) do Up.Enqueue(CsBareType(Next));
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
    if pConn <> FConn then Exit; { no library class descends from one of the project }
    Asked.Clear;
    var Own:= Query('SELECT name FROM symbols WHERE id = :a', [pM.ParentId]);
    try
      if not Own.Eof then Down.Enqueue(CsBareType(Own.Fields[0].AsString));
    finally
      Own.Free;
    end;
    while Down.Count > 0 do
    begin
      var Name: string:= Down.Dequeue;
      if not Asked.TryAdd(LowerCase(Name), True) then Continue;
      var Q:= Query('SELECT id, name, heritage FROM symbols WHERE kind = ''class'' AND heritage LIKE :a', ['%' + Name + '%']);
      try
        while not Q.Eof do
        begin
          for var Base: string in HeritageTypes(Q.Fields[2].AsString) do
            if SameText(CsBareType(Base), Name) then
            begin
              Result.AddOrSetValue(Q.Fields[0].AsLargeInt, True);
              Down.Enqueue(CsBareType(Q.Fields[1].AsString));
            end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
  finally
    Asked.Free;
    Down.Free;
    Up.Free;
  end;
end;

function Takes(const pItems: TArray<TParamItem>; pCount: Integer): Boolean;
begin
  var Needed: Integer:= 0;
  for var P: TParamItem in pItems do
    if P.DefaultText = '' then Inc(Needed);
  Result:= InRange(pCount, Needed, Length(pItems));
end;

{ The number of arguments of the call whose name ends at the column; -1 when its list cannot be read. }
function TSigPlanner.ArgCountAt(const pPath: string; pLine, pEndCol: Integer): Integer;
begin
  var Src: TMaskedSource:= Source(pPath);
  var Open: Integer:= SkipBlanks(Src, Src.OffsetOf(pLine, pEndCol));
  if (Open > Length(Src.Masked)) or CharInSet(Src.Masked[Open], ['<']) then Exit(-1);
  if Src.Masked[Open] <> '(' then Exit(0);
  var Close: Integer:= MatchParen(Src, Open);
  if Close = 0 then Exit(-1);
  Result:= if CleanSlice(Src, Open + 1, Close - 1) = '' then 0 else Length(SplitTop(Src, Open + 1, Close - 1, ','));
end;

{ A call the index binds without certainty carries one routine of an overload set, not always the right one. When it names another routine of the set
  and passes a number of arguments that this one takes too, it may be a call of this one. }
procedure TSigPlanner.CheckUncertainCalls(const pM: TCsMember; const pOld: TArray<TParamItem>);
begin
  if not HasWord(pM.Directives, 'overload') then Exit;
  var Scopes: TDictionary<Int64, Boolean>:= OverloadScopes(FConn, pM);
  var Q:= Query('SELECT f.path, r.start_line, r.end_col, e.confidence, COALESCE(t.parent_id, 0), COALESCE(p.kind, ''''), t.start_line FROM call_edges e ' +
    'JOIN refs r ON r.id = e.ref_id JOIN files f ON f.id = r.file_id JOIN symbols t ON t.id = e.target_symbol_id LEFT JOIN symbols p ON p.id = t.parent_id ' +
    'WHERE t.name = :a COLLATE NOCASE AND COALESCE(e.confidence, '''') NOT IN ('''', ''certain'') ORDER BY f.path, r.start_line, r.start_col', [pM.Name]);
  try
    while not Q.Eof do
    begin
      var InSet: Boolean:= Scopes.ContainsKey(Q.Fields[4].AsLargeInt) or MatchText(pM.ParentKind, ['', 'unit']) and MatchText(Q.Fields[5].AsString, ['', 'unit']);
      var Count: Integer:= if InSet then ArgCountAt(Q.Fields[0].AsString, Q.Fields[1].AsInteger, Q.Fields[2].AsInteger) else 0;
      if InSet and ((Count < 0) or Takes(pOld, Count)) then
        Refuse(csrAmbiguousCaller, '%s: the call at %s:%d is %s, not certain: the index gives it to the overload at line %d, it may be this one', [FReq.Target,
          ExtractFileName(Q.Fields[0].AsString), Q.Fields[1].AsInteger, Q.Fields[3].AsString, Q.Fields[6].AsInteger]);
      Q.Next;
    end;
  finally
    Q.Free;
    Scopes.Free;
  end;
end;

{ Among overloads a call goes to the one whose parameters fit best. When the new parameters take arguments that the old ones did not, a call of
  a sibling, or a changed call of the target, could go to the other one and still compile. A sibling of a class stands in the class, in an
  ancestor or in a descendant, one of a unit in any unit. }
procedure TSigPlanner.CheckRebinding(const pM: TCsMember; const pOld, pNew: TArray<TParamItem>; const pSites: TArray<TCallSite>);

  { True when the old parameters took these arguments too, each for the same type. }
  function TookBefore(pCount: Integer): Boolean;
  begin
    Result:= Takes(pOld, pCount) and (OverloadKey(Copy(pOld, 0, pCount)) = OverloadKey(Copy(pNew, 0, pCount)));
  end;

  { False only when a parameter of one takes numbers and the same one of the other takes text or Boolean values. }
  function CouldSwap(const pOther: TArray<TParamItem>; pCount: Integer): Boolean;
  begin
    Result:= True;
    for var I: Integer:= 0 to pCount - 1 do
    begin
      var Mine: string:= CsTypeFamily(pNew[I].TypeText);
      var Theirs: string:= CsTypeFamily(pOther[I].TypeText);
      Result:= Result and ((Mine = '') or (Theirs = '') or (Mine = Theirs));
    end;
  end;

  { A call of the sibling: '' when there is none. A library routine has no edges; there any call of the name that goes to no routine of the
    project counts. }
  function CallOf(pConn: TFDConnection; pSibling: Int64): string;
  begin
    var Calls: TFDQuery:= if pConn = FConn then
      Query('SELECT f.path, r.start_line FROM call_edges e JOIN refs r ON r.id = e.ref_id JOIN files f ON f.id = r.file_id ' +
        'WHERE e.target_symbol_id = :a ORDER BY f.path, r.start_line LIMIT 1', [pSibling])
    else
      Query('SELECT f.path, r.start_line FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = :a COLLATE NOCASE AND r.kind = ''call'' AND ' +
        'NOT EXISTS (SELECT 1 FROM call_edges e JOIN symbols t ON t.id = e.target_symbol_id WHERE e.ref_id = r.id) ORDER BY f.path, r.start_line LIMIT 1', [FName]);
    try
      Result:= if Calls.Eof then '' else Format('%s:%d', [ExtractFileName(Calls.Fields[0].AsString), Calls.Fields[1].AsInteger]);
    finally
      Calls.Free;
    end;
  end;

  procedure Compare(pConn: TFDConnection; pSibling: Int64; const pItems: TArray<TParamItem>; const pPlace: string);
  begin
    for var Count: Integer:= 0 to Length(pNew) do  // dl:ok off-by-one-count@dc0b -- Count is a number of arguments, not an index
    begin
      if not Takes(pNew, Count) or TookBefore(Count) or not Takes(pItems, Count) or not CouldSwap(pItems, Count) then Continue;
      var Call: string:= CallOf(pConn, pSibling);
      if Call <> '' then
        Refuse(csrOverloadCollision, '%s: with %d argument(s) the new parameters %s and the overload at %s could both take the call at %s, and it would still compile',
          [FReq.Target, Count, RenderList(pNew), pPlace, Call]);
      if pSites <> nil then
        Refuse(csrOverloadCollision, '%s: with %d argument(s) the changed call at %s:%d could go to the overload at %s, and it would still compile',
          [FReq.Target, Count, ExtractFileName(pSites[0].Path), pSites[0].Line, pPlace]);
    end;
  end;

  procedure Search(pConn: TFDConnection);
  begin
    var Scopes: TDictionary<Int64, Boolean>:= OverloadScopes(pConn, pM);
    var Q: TFDQuery:= nil;
    try
      Q:= OpenCsQuery(pConn, 'SELECT s.id, COALESCE(s.signature, ''''), f.path, s.start_line, COALESCE(s.parent_id, 0), COALESCE(p.kind, ''''), COALESCE(s.directives, '''') ' +
        'FROM symbols s JOIN files f ON f.id = s.file_id LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.name = :a COLLATE NOCASE AND s.kind IN (' + CRoutineKinds + ')', [pM.Name]);
      while not Q.Eof do
      begin
        var Own: Boolean:= (pConn = FConn) and FFamily.Contains(Q.Fields[0].AsLargeInt);
        var Same: Boolean:= (pConn = FConn) and (Q.Fields[4].AsLargeInt = pM.ParentId);
        var OfUnits: Boolean:= MatchText(pM.ParentKind, ['', 'unit']) and MatchText(Q.Fields[5].AsString, ['', 'unit']) and HasWord(Q.Fields[6].AsString, 'overload');
        var InSet: Boolean:= Same or HasWord(pM.Directives, 'overload') and (OfUnits or Scopes.ContainsKey(Q.Fields[4].AsLargeInt));
        var Items: TArray<TParamItem>;
        if not Own and InSet and ParamsOfSignature(Q.Fields[1].AsString, Items) then
          Compare(pConn, Q.Fields[0].AsLargeInt, Items, Format('%s:%d', [ExtractFileName(Q.Fields[2].AsString), Q.Fields[3].AsInteger]));
        Q.Next;
      end;
    finally
      Q.Free;
      Scopes.Free;
    end;
  end;

begin
  Search(FConn);
  if (FReq.LibraryStore is TSQLiteSymbolStore) and HasWord(pM.Directives, 'overload') then Search(TSQLiteSymbolStore(FReq.LibraryStore).GetConnection);
end;

{ The units outside the index, for a dispatched family. }
procedure TSigPlanner.CheckGaps(const pOld, pNew: TArray<TParamItem>);
begin
  FMustFind:= OldCallChangesMeaning(pOld, pNew);
  if not FFamily.Dispatched or (FClosure.Gaps = nil) or OnlyOwnUnits then Exit;
  var Why: string:= FClosure.WhyBlocked(FClosure.Gaps, FName, FReq.SearchPath, FMustFind, FNotSeen);
  if Why <> '' then Refuse(csrFamilyOutsideIndex, '%s: %s', [FReq.Target, Why]);
end;

{ What no family plan can change: a message method, an external routine, an interface member the edges do not link. }
procedure TSigPlanner.CheckMember(const pM: TCsMember);
begin
  var Where:= Format('%s (%s:%d)', [pM.QName, ExtractFileName(pM.Path), pM.Line]);
  if HasWord(pM.Directives, 'message') then
    Refuse(csrOverrideFamily, '%s: %s is a message method; the message dispatch fixes its signature', [FReq.Target, Where]);
  if HasWord(pM.Directives, 'external') then
    Refuse(csrExternal, '%s: %s is external; its signature is fixed by the library that exports it', [FReq.Target, Where]);
  if pM.ParentKind = 'class' then WalkHeritage(pM.ParentHeritage, 0, False);
end;

function TSigPlanner.ReadHeader(const pPath: string; pLine: Integer): THeader;
begin
  Result:= Default(THeader);
  Result.Path:= pPath;
  var Src:= Source(pPath);
  var I:= Src.OffsetOf(pLine, 1);
  if I = 0 then Refuse(csrUnparsedSite, '%s:%d: no such line', [ExtractFileName(pPath), pLine]);
  var Next: Integer;
  if not FindHeaderName(Src, I, Min(Length(Src.Masked), I + CHeaderScanChars), FName, Result.NameStart,
    Result.NameEnd, Next) then
    Refuse(csrUnparsedSite, '%s:%d: no header of %s found', [ExtractFileName(pPath), pLine, FName]);
  if Src.Masked[Next] <> '(' then
  begin
    Result.IsFunction:= Src.Masked[Next] = ':';
    Exit;
  end;
  Result.Open:= Next;
  Result.Close:= MatchParen(Src, Next);
  if (Result.Close = 0) or not ParseParams(Src, Result.Open, Result.Close, Result.Items) then
    Refuse(csrUnparsedSite, '%s:%d: the parameter list of %s cannot be read with certainty',
      [ExtractFileName(pPath), pLine, FName]);
  var After:= SkipBlanks(Src, Result.Close + 1);
  Result.IsFunction:= (After <= Length(Src.Masked)) and (Src.Masked[After] = ':');
end;

{ The new declaration list; fills FMap (new position -> old index, CAdded = the new parameter). }
function TSigPlanner.BuildNew(const pOld: TArray<TParamItem>): TArray<TParamItem>;
begin
  var N:= Length(pOld);
  case FReq.Op of
    csoAdd:
      begin
        var Parsed: TArray<TParamItem>;
        var Src:= TMaskedSource.CreateFromText('(' + FReq.AddDecl + ')');
        try
          if not ParseParams(Src, 1, Length(Src.Masked), Parsed) or (Length(Parsed) <> 1) then
            Refuse(csrBadRequest, 'add: "%s" is not one parameter declaration', [FReq.AddDecl]);
        finally
          Src.Free;
        end;
        FAdded:= Parsed[0];
        FAdded.Group:= CNoGroup;
        if FAdded.DefaultText <> '' then
          Refuse(csrBadRequest, 'add: give the value separately (AddDefault), not in "%s"', [FReq.AddDecl]);
        if Trim(FReq.AddDefault) = '' then Refuse(csrBadRequest, 'add: the value for the call sites is missing', []);
        for var P in pOld do
          if SameText(P.Name, FAdded.Name) then Refuse(csrBadRequest, 'add: %s already has a parameter %s', [FReq.Target, P.Name]);
        var At:= if FReq.AddAt = 0 then N else FReq.AddAt - 1;
        if (At < 0) or (At > N) then Refuse(csrBadRequest, 'add: position %d is outside 1..%d', [FReq.AddAt, N + 1]);
        if FReq.KeepDefault then
        begin
          if At <> N then Refuse(csrBadRequest, 'add: a parameter with a default must be the last', []);
          FAdded.DefaultText:= Trim(FReq.AddDefault);
        end;
        FMap:= nil;
        for var I:= 0 to N do
          if I < At then FMap:= FMap + [I]
          else if I = At then FMap:= FMap + [CAdded]
          else FMap:= FMap + [I - 1];
      end;
    csoRemove:
      begin
        var R:= -1;
        for var I:= 0 to N - 1 do
          if SameText(pOld[I].Name, FReq.RemoveName) then R:= I;
        if R < 0 then Refuse(csrBadRequest, 'remove: %s has no parameter %s', [FReq.Target, FReq.RemoveName]);
        FMap:= nil;
        for var I:= 0 to N - 1 do
          if I <> R then FMap:= FMap + [I];
      end;
    csoReorder:
      begin
        if Length(FReq.NewOrder) <> N then
          Refuse(csrBadRequest, 'reorder: %d names given, %s has %d parameters', [Length(FReq.NewOrder), FReq.Target, N]);
        FMap:= nil;
        for var Name in FReq.NewOrder do
        begin
          var R:= -1;
          for var I:= 0 to N - 1 do
            if SameText(pOld[I].Name, Trim(Name)) then R:= I;
          if (R < 0) or TArray.Contains<Integer>(FMap, R) then
            Refuse(csrBadRequest, 'reorder: "%s" is not a parameter of %s or is named twice', [Name, FReq.Target]);
          FMap:= FMap + [R];
        end;
      end;
  end;
  Result:= Mapped(pOld, True);
  CheckDefaultOrder(Result);
end;

procedure TSigPlanner.CheckDefaultOrder(const pItems: TArray<TParamItem>);
begin
  var Defaulted:= False;
  for var P in pItems do
    if P.DefaultText <> '' then Defaulted:= True
    else if Defaulted then
      Refuse(csrBadRequest, '%s: parameter %s would follow a parameter with a default', [FReq.Target, P.Name]);
end;

{ pOld through FMap; the added parameter carries its default only when pWithDefault (an implementation header may omit
  defaults). }
function TSigPlanner.Mapped(const pOld: TArray<TParamItem>; pWithDefault: Boolean): TArray<TParamItem>;
begin
  Result:= nil;
  for var M in FMap do
    if M = CAdded then
    begin
      var A:= FAdded;
      if not pWithDefault then A.DefaultText:= '';
      Result:= Result + [A];
    end
    else
      Result:= Result + [pOld[M]];
end;

{ The added parameter's name must be new to every member: no parameter of that name (members name their parameters
  differently), no declaration or reference of that name in a body -- a new parameter would hide a field or global
  the body reads, or clash with a local (E2004) -- and not an implicit local: Result of a function, Self of a method
  (E2004 even when the body never names them). }
procedure TSigPlanner.CheckAddedName(const pM: TCsMember; const pOld: TArray<TParamItem>; pIsFunction: Boolean);
begin
  for var P in pOld do
    if SameText(P.Name, FAdded.Name) then
      Refuse(csrBadRequest, 'add: %s already has a parameter %s (%s:%d)', [pM.QName, P.Name, ExtractFileName(pM.Path),
        pM.Line]);
  if pIsFunction and SameText(FAdded.Name, 'Result') then
    Refuse(csrBadRequest, 'add: %s is a function (%s:%d); a parameter named Result redeclares its implicit result (E2004)',
      [pM.QName, ExtractFileName(pM.Path), pM.Line]);
  if (pM.ParentId <> 0) and SameText(FAdded.Name, 'Self') then
    Refuse(csrBadRequest, 'add: %s is a method (%s:%d); a parameter named Self redeclares its implicit Self (E2004)',
      [pM.QName, ExtractFileName(pM.Path), pM.Line]);
  if pM.ImplLine = 0 then Exit;
  var Q:= Query('SELECT s.start_line, s.kind FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path = :a COLLATE NOCASE ' +
    'AND s.name = :b COLLATE NOCASE AND s.start_line BETWEEN :c AND :d AND s.kind <> ''param'' ' +
    'ORDER BY s.start_line LIMIT 1', [pM.ImplPath, FAdded.Name, pM.ImplLine, pM.ImplEnd]);
  try
    if not Q.Eof then
      Refuse(csrBadRequest, 'add: the body of %s declares %s %s at %s:%d; pick another parameter name', [pM.QName,
        Q.Fields[1].AsString, FAdded.Name, ExtractFileName(pM.ImplPath), Q.Fields[0].AsInteger]);
  finally
    Q.Free;
  end;
  Q:= Query('SELECT r.start_line FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path = :a COLLATE NOCASE ' +
    'AND r.name_text = :b COLLATE NOCASE AND r.start_line BETWEEN :c AND :d ORDER BY r.start_line LIMIT 1',
    [pM.ImplPath, FAdded.Name, pM.ImplLine, pM.ImplEnd]);
  try
    if not Q.Eof then
      Refuse(csrBadRequest, 'add: the body of %s names %s at %s:%d; a parameter of that name would hide it', [pM.QName,
        FAdded.Name, ExtractFileName(pM.ImplPath), Q.Fields[0].AsInteger]);
  finally
    Q.Free;
  end;
end;

{ Remove: pName is pM's own name of the removed parameter (members name it differently). }
procedure TSigPlanner.CheckRemoveRead(const pM: TCsMember; const pName: string);
begin
  var Q:= Query('SELECT f.path, r.start_line FROM symbols p JOIN refs r ON r.symbol_id = p.id ' +
    'JOIN files f ON f.id = r.file_id WHERE p.parent_id = :a AND p.kind = ''param'' AND p.name = :b COLLATE NOCASE ' +
    'ORDER BY f.path, r.start_line LIMIT 1', [pM.Id, pName]);
  try
    if not Q.Eof then
      Refuse(csrParamRead, '%s: parameter %s of %s is read at %s:%d', [FReq.Target, pName, pM.QName,
        ExtractFileName(Q.Fields[0].AsString), Q.Fields[1].AsInteger]);
  finally
    Q.Free;
  end;
  if pM.ImplLine = 0 then Exit;
  { an unresolved reference of that name inside the body may be a read the resolver could not bind (with, generics) }
  Q:= Query('SELECT r.start_line FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path = :a COLLATE NOCASE ' +
    'AND r.symbol_id IS NULL AND r.name_text = :b COLLATE NOCASE AND r.start_line BETWEEN :c AND :d ' +
    'ORDER BY r.start_line LIMIT 1', [pM.ImplPath, pName, pM.ImplLine, pM.ImplEnd]);
  try
    if not Q.Eof then
      Refuse(csrParamRead, '%s: an unresolved reference %s at %s:%d may read the parameter', [FReq.Target,
        pName, ExtractFileName(pM.ImplPath), Q.Fields[0].AsInteger]);
  finally
    Q.Free;
  end;
end;

{ The per-member checks of the change: default order, the added name, the removed parameter's reads (by pM's own name
  at the removed position), the overload collision. }
procedure TSigPlanner.CheckMemberChange(const pM: TCsMember; const pOld, pNew: TArray<TParamItem>; pIsFunction: Boolean);
begin
  CheckDefaultOrder(pNew);
  if FReq.Op = csoAdd then CheckAddedName(pM, pOld, pIsFunction)
  else if FReq.Op = csoRemove then
    for var I:= 0 to High(pOld) do
      if not TArray.Contains<Integer>(FMap, I) then CheckRemoveRead(pM, pOld[I].Name);
  CheckOverloads(pM, pNew);
end;

procedure TSigPlanner.CheckOverloads(const pM: TCsMember; const pNew: TArray<TParamItem>);
begin
  var Key:= OverloadKey(pNew);
  var Q:= Query('SELECT COALESCE(s.signature, ''''), f.path, s.start_line FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE COALESCE(s.parent_id, 0) = :a AND s.name = :b COLLATE NOCASE AND s.id <> :c AND s.kind IN (' +
    CRoutineKinds + ') ORDER BY f.path, s.start_line', [pM.ParentId, pM.Name, pM.Id]);
  try
    while not Q.Eof do
    begin
      var Items: TArray<TParamItem>;
      if not ParamsOfSignature(Q.Fields[0].AsString, Items) then
        Refuse(csrUnparsedSite, 'the overload of %s at %s:%d cannot be read with certainty', [FName,
          ExtractFileName(Q.Fields[1].AsString), Q.Fields[2].AsInteger]);
      if OverloadKey(Items) = Key then
        Refuse(csrOverloadCollision, '%s: the new signature %s equals the overload at %s:%d', [FReq.Target,
          RenderList(pNew), ExtractFileName(Q.Fields[1].AsString), Q.Fields[2].AsInteger]);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSigPlanner.CheckDfm;
begin
  var AnyClass:= False;
  for var M in FFamily.Members do
    if M.ParentKind = 'class' then AnyClass:= True;
  if not AnyClass then Exit;
  var Q:= Query('SELECT f.path, p.start_line, p.name FROM dfm_properties p JOIN files f ON f.id = p.file_id ' +
    'WHERE p.name LIKE ''On%'' AND p.value_text = :a COLLATE NOCASE ORDER BY f.path, p.start_line LIMIT 1', [FName]);
  try
    if not Q.Eof then
      Refuse(csrDfmHandler, '%s: %s:%d binds %s = %s; a streamed event handler keeps its signature', [FReq.Target,
        ExtractFileName(Q.Fields[0].AsString), Q.Fields[1].AsInteger, Q.Fields[2].AsString, FName]);
  finally
    Q.Free;
  end;
end;

function TSigPlanner.CollectSites: TArray<TCallSite>;
begin
  Result:= nil;
  var Others: TArray<TCallSite>:= nil;
  var OtherKinds: TArray<string>:= nil;
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var M in FFamily.Members do
    begin
      var Q:= Query('SELECT r.kind, r.file_id, f.path, r.start_line, r.start_col, r.end_col, ' +
        'COALESCE(e.confidence, ''''), COALESCE(e.edge_kind, '''') FROM refs r JOIN files f ON f.id = r.file_id ' +
        'LEFT JOIN call_edges e ON e.ref_id = r.id WHERE e.target_symbol_id = :a OR r.symbol_id = :a ' +
        'ORDER BY f.path, r.start_line, r.start_col', [M.Id]);
      try
        while not Q.Eof do
        begin
          var S: TCallSite;
          S.FileId:= Q.Fields[1].AsLargeInt;
          S.Path:= Q.Fields[2].AsString;
          S.Line:= Q.Fields[3].AsInteger;
          S.Col:= Q.Fields[4].AsInteger;
          S.EndCol:= Q.Fields[5].AsInteger;
          var Confidence:= Q.Fields[6].AsString;
          var Where:= Format('%s:%d', [ExtractFileName(S.Path), S.Line]);
          if (Confidence <> '') and (Confidence <> 'certain') then
            Refuse(csrAmbiguousCaller, '%s: the call at %s is %s, not certain', [FReq.Target, Where, Confidence]);
          if Q.Fields[7].AsString = 'address' then
            Refuse(csrMethodPointer, '%s: its address is taken at %s (method pointer / event)', [FReq.Target, Where]);
          { one token may carry edges to several members (a call through an interface or a base) }
          var Key:= Format('%s|%d|%d|%d', [Q.Fields[0].AsString, S.FileId, S.Line, S.Col]);
          if not Seen.ContainsKey(Key) then
          begin
            Seen.Add(Key, True);
            if Q.Fields[0].AsString = 'call' then
              Result:= Result + [S]
            else
            begin
              Others:= Others + [S];
              OtherKinds:= OtherKinds + [Q.Fields[0].AsString];
            end;
          end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
  finally
    Seen.Free;
  end;
  TArray.Sort<TCallSite>(Result, TComparer<TCallSite>.Construct(
    function(const pA, pB: TCallSite): Integer
    begin
      Result:= CompareText(pA.Path, pB.Path);
      if Result = 0 then Result:= pA.Line - pB.Line;
      if Result = 0 then Result:= pA.Col - pB.Col;
    end));
  { a non-call reference at the position of a call is the same token; any other is a use as a value }
  for var I:= 0 to High(Others) do
  begin
    var AtCall:= False;
    for var S in Result do
      if (S.FileId = Others[I].FileId) and (S.Line = Others[I].Line) and (S.Col = Others[I].Col) then AtCall:= True;
    if not AtCall then
      Refuse(csrMethodPointer, '%s: used as a value (%s) at %s:%d', [FReq.Target, OtherKinds[I],
        ExtractFileName(Others[I].Path), Others[I].Line]);
  end;
end;

{ An unresolved reference of the routine's name may be a call the index could not bind -- unless (library store
  given) its file's uses closure is wholly known and reaches no family member's unit, so no value there can have a
  type that declares the routine. }
procedure TSigPlanner.CheckUnresolved;

  { Why a use of the name in this file may mean the routine; '' when it cannot. }
  function WhyIn(pFileId: Int64): string;
  begin
    if FClosure = nil then Exit('no library store to prove its uses closure');
    var Units: TArray<Int64>:= nil;
    for var M in FFamily.Members do Units:= Units + [M.FileId];
    var Gaps: TArray<TUnitGap>;
    if not FClosure.MayReach(pFileId, Units, Result, Gaps) then
      Result:= if OnlyOwnUnits then '' else FClosure.WhyBlocked(Gaps, FName, FReq.SearchPath, FMustFind, FNotSeen);
  end;

begin
  var Q:= Query('SELECT r.file_id, f.path, r.start_line, r.start_col FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.symbol_id IS NULL AND r.name_text = :a COLLATE NOCASE AND r.kind IN (''call'', ''read'', ''member-access'') ' +
    'AND NOT EXISTS (SELECT 1 FROM call_edges e WHERE e.ref_id = r.id) ORDER BY f.path, r.start_line, r.start_col', [FName]);
  try
    while not Q.Eof do
    begin
      var Why:= if IsBoundCallAt(Q.Fields[0].AsLargeInt, Q.Fields[2].AsInteger, Q.Fields[3].AsInteger) then '' else WhyIn(Q.Fields[0].AsLargeInt);
      if Why <> '' then
        Refuse(csrAmbiguousCaller, '%s: an unresolved reference %s at %s:%d may be a call the index could not bind (%s)',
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
      Refuse(csrUnreadBranch, '%s: %s at %s:%d %s; a call there would not be changed (%s)',
        [FReq.Target, FName, ExtractFileName(Place.Path), Place.Line, Place.Why, Why]);
  end;
end;

{ One guarded edit replacing pLo..pHiExcl-1 with pText: in-line when the span is on one line, else the whole lines. }
procedure TSigPlanner.AddSpanEdit(pSrc: TMaskedSource; const pPath: string; pLo, pHiExcl: Integer; const pText: string);
begin
  var L1:= pSrc.LineOf(pLo);
  var L2:= pSrc.LineOf(Max(pLo, pHiExcl - 1));
  var Span: TEditSpan;
  Span.Key:= LowerCase(pPath);
  Span.Lo:= if L1 = L2 then pLo else pSrc.Starts[L1];
  Span.Hi:= if L1 = L2 then pHiExcl - 1 else pSrc.LineEnd(L2);
  for var Other in FSpans do
    if (Other.Key = Span.Key) and (Other.Lo <= Span.Hi) and (Span.Lo <= Other.Hi) then
      Refuse(csrUnparsedSite, '%s:%d: two edits of the plan overlap (a nested or repeated call)',
        [ExtractFileName(pPath), L1]);
  FSpans.Add(Span);
  var E:= Default(TTextEdit);
  E.FilePath:= pPath;
  E.AtomGroup:= FGroup;
  E.Owner:= FGroup;
  E.Line:= L1;
  var First:= Copy(pSrc.Text, pSrc.Starts[L1], pSrc.LineEnd(L1) - pSrc.Starts[L1]);
  if L1 = L2 then
  begin
    E.Kind:= tekReplaceInLine;
    E.Col:= pLo - pSrc.Starts[L1] + 1;
    E.EndCol:= pHiExcl - pSrc.Starts[L1] + 1;
    E.Text:= pText;
    E.ExpectText:= Copy(pSrc.Text, pLo, pHiExcl - pLo);
  end
  else
  begin
    var Last:= Copy(pSrc.Text, pSrc.Starts[L2], pSrc.LineEnd(L2) - pSrc.Starts[L2]);
    E.Kind:= tekReplaceLines;
    E.EndLine:= L2;
    E.Text:= Copy(First, 1, pLo - pSrc.Starts[L1]) + pText + Copy(Last, pHiExcl - pSrc.Starts[L2] + 1, MaxInt);
    E.ExpectText:= First;
  end;
  FEdits.Add(E);
end;

procedure TSigPlanner.PlanHeader(const pHeader: THeader; const pNew: TArray<TParamItem>; pOutside: TChangeSignatureRefusal);
begin
  if not UnderRoots(pHeader.Path) then
    Refuse(pOutside, '%s: the header in %s lies outside the roots', [FReq.Target, ExtractFileName(pHeader.Path)]);
  var Src:= Source(pHeader.Path);
  if (pHeader.Open > 0) and HasComment(Src, pHeader.Open, pHeader.Close) then
    Refuse(csrCommentInList, '%s:%d: the parameter list of %s holds a comment, which a header rendered from its ' +
      'parameters would lose; move the comment out of the list first', [ExtractFileName(pHeader.Path),
      Src.LineOf(pHeader.Open), FName]);
  var NewList:= if Length(pNew) = 0 then '' else RenderList(pNew);
  if pHeader.Open > 0 then
    AddSpanEdit(Src, pHeader.Path, pHeader.Open, pHeader.Close + 1, NewList)
  else if NewList <> '' then
    AddSpanEdit(Src, pHeader.Path, pHeader.NameStart, pHeader.NameEnd,
      Copy(Src.Text, pHeader.NameStart, pHeader.NameEnd - pHeader.NameStart) + NewList);
end;

{ Both headers of one member; a member other than the target whose header lies outside Roots is a family member the
  plan cannot edit. }
procedure TSigPlanner.PlanMember(const pM: TCsMember; const pDecl: THeader; const pNew: TArray<TParamItem>;
  pIsTarget: Boolean);
begin
  var Outside:= if pIsTarget then csrCallerOutsideIndex else csrFamilyOutsideIndex;
  PlanHeader(pDecl, pNew, Outside);
  if (pM.ImplLine = 0) or (SameText(pM.ImplPath, pM.Path) and (pM.ImplLine = pM.Line)) then Exit;
  var Impl:= ReadHeader(pM.ImplPath, pM.ImplLine);
  if Impl.Open > 0 then
  begin
    if Length(Impl.Items) <> Length(pDecl.Items) then
      Refuse(csrUnparsedSite, '%s:%d: the implementation header lists %d parameters, the declaration %d',
        [ExtractFileName(pM.ImplPath), pM.ImplLine, Length(Impl.Items), Length(pDecl.Items)]);
    PlanHeader(Impl, Mapped(Impl.Items, False), Outside);
  end
  else if Length(pDecl.Items) = 0 then
    PlanHeader(Impl, Mapped(Impl.Items, False), Outside);
end;

{ Is pToken the keyword `inherited` with no routine name or argument list after it (pNext = the next non-blank)? }
function IsBareInherited(pSrc: TMaskedSource; const pToken: string; pNext: Integer): Boolean;
begin
  if not SameText(Trim(pToken), 'inherited') then Exit(False);
  Result:= (pNext > Length(pSrc.Masked)) or not (IsIdentChar(pSrc.Masked[pNext]) or (pSrc.Masked[pNext] = '('));
end;

{ Is the line inside the implementation body of a family member? }
function TSigPlanner.InFamilyBody(const pPath: string; pLine: Integer): Boolean;
begin
  for var M in FFamily.Members do
    if (M.ImplLine > 0) and SameText(M.ImplPath, pPath) and InRange(pLine, M.ImplLine, M.ImplEnd) then Exit(True);
  Result:= False;
end;

{ A rewritten call keeps a block comment inside a kept argument (ArgText); it refuses every comment it would lose or
  break: one between the name and '(', a // comment or a directive among the arguments (joined onto one line it would
  swallow the rest of the call), a comment on an argument that is removed. }
procedure TSigPlanner.CheckSiteComments(pSrc: TMaskedSource; const pWhere: string; pNameEnd, pOpen, pClose: Integer;
  const pArgs: TArray<TArgSpan>; const pUsed: TArray<Boolean>);
begin
  if HasComment(pSrc, pNameEnd, pOpen - 1) or HasLineCommentOrDirective(pSrc, pOpen, pClose) then
    Refuse(csrCommentInList, '%s: the call at %s holds a // comment or a directive in its argument list (or a comment ' +
      'before it), which the rewritten call would lose or break', [FReq.Target, pWhere]);
  for var I:= 0 to Min(High(pArgs), High(pUsed)) do
    if not pUsed[I] and HasComment(pSrc, pArgs[I].First, pArgs[I].Last) then
      Refuse(csrCommentInList, '%s: the argument removed at %s carries a comment', [FReq.Target, pWhere]);
end;

procedure TSigPlanner.PlanSite(const pSite: TCallSite);
begin
  var Where:= Format('%s:%d', [ExtractFileName(pSite.Path), pSite.Line]);
  if not UnderRoots(pSite.Path) then
    Refuse(csrCallerOutsideIndex, '%s: the caller at %s lies outside the roots', [FReq.Target, Where]);
  var Src:= Source(pSite.Path);
  var NameStart:= Src.OffsetOf(pSite.Line, pSite.Col);
  var NameEnd:= Src.OffsetOf(pSite.Line, pSite.EndCol);
  var Token:= Copy(Src.Masked, NameStart, NameEnd - NameStart);
  var J:= SkipBlanks(Src, NameEnd);
  if not SameText(Token, FName) then
  begin
    { a bare `inherited;` in a member's body passes that member's own parameters, which change with the plan }
    if IsBareInherited(Src, Token, J) and InFamilyBody(pSite.Path, pSite.Line) then Exit;
    Refuse(csrUnparsedSite, '%s: the call at %s is "%s" (a bare inherited passes its arguments implicitly)',
      [FReq.Target, Where, Trim(Token)]);
  end;
  var HasParens:= (J <= Length(Src.Masked)) and (Src.Masked[J] = '(');
  if (J <= Length(Src.Masked)) and (Src.Masked[J] = '<') then
    Refuse(csrUnparsedSite, '%s: the call at %s names generic arguments', [FReq.Target, Where]);
  var Args: TArray<TArgSpan>:= nil;
  var Close:= 0;
  if HasParens then
  begin
    Close:= MatchParen(Src, J);
    if Close = 0 then Refuse(csrUnparsedSite, '%s: the argument list at %s is not closed', [FReq.Target, Where]);
    if CleanSlice(Src, J + 1, Close - 1) <> '' then Args:= SplitTop(Src, J + 1, Close - 1, ',');
  end;
  var K:= Length(Args);
  if K > FParamCount then
    Refuse(csrUnparsedSite, '%s: the call at %s passes %d arguments for %d parameters', [FReq.Target, Where, K, FParamCount]);
  var Values: TArray<string>:= nil;
  var Changed:= False;
  var Omitted:= False;
  var LastCall:= -1;
  var Order: TArray<Integer>:= nil;
  var Used: TArray<Boolean>;
  SetLength(Used, K);
  for var From in FMap do
  begin
    if (From <> CAdded) and (From >= K) then
    begin
      Omitted:= True;
      Continue;
    end;
    if Omitted then
      Refuse(csrOmittedArgument, '%s: the call at %s omits a defaulted argument the new signature needs before %s',
        [FReq.Target, Where, if From = CAdded then FAdded.Name else 'another']);
    if From = CAdded then
      Values:= Values + [Trim(FReq.AddDefault)]
    else
    begin
      Used[From]:= True;
      Order:= Order + [From];
      if ArgHasCall(Src, pSite.FileId, Args[From]) then
      begin
        if From < LastCall then
          Refuse(csrArgumentHasCall, '%s: at %s two arguments holding calls would swap evaluation order', [FReq.Target, Where]);
        LastCall:= From;
      end;
      Values:= Values + [ArgText(Src, Args[From])];
    end;
    if From <> Length(Values) - 1 then Changed:= True;
  end;
  for var I:= 0 to K - 1 do
    if not Used[I] then
    begin
      if ArgHasCall(Src, pSite.FileId, Args[I]) then
        Refuse(csrArgumentHasCall, '%s: the argument dropped at %s holds a call', [FReq.Target, Where]);
      RequirePlain(Src, pSite, Args[I], 'dropped');
      Changed:= True;
    end;
  for var I:= 0 to High(Order) do
    for var J2:= I + 1 to High(Order) do
      if Order[I] > Order[J2] then
      begin
        RequirePlain(Src, pSite, Args[Order[I]], 'evaluated in another order');
        RequirePlain(Src, pSite, Args[Order[J2]], 'evaluated in another order');
      end;
  if not Changed then Exit;
  if HasParens then CheckSiteComments(Src, Where, NameEnd, J, Close, Args, Used);
  var Text:= Copy(Src.Text, NameStart, NameEnd - NameStart);
  if Length(Values) > 0 then Text:= Text + '(' + string.Join(CArgSep, Values) + ')'
  else if HasParens and (K = 0) then Text:= Text + '()';
  AddSpanEdit(Src, pSite.Path, NameStart, if HasParens then Close + 1 else NameEnd, Text);
end;

procedure TSigPlanner.CheckFresh;
begin
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var E in FEdits do
      if not Seen.ContainsKey(LowerCase(E.FilePath)) then
      begin
        Seen.Add(LowerCase(E.FilePath), True);
        if not IsFileCurrent(FStore, E.FilePath) then
          Refuse(csrStaleFile, '%s changed since it was indexed; reindex, then plan again', [ExtractFileName(E.FilePath)]);
      end;
  finally
    Seen.Free;
  end;
end;

procedure TSigPlanner.Run(var pPlan: TChangeSignaturePlan);
begin
  if Trim(FReq.Target) = '' then Refuse(csrBadRequest, 'no target routine given', []);
  FindTarget;
  GatherFamily;
  var Members:= FFamily.Members;
  for var M in Members do
    CheckMember(M);
  var Decls: TArray<THeader>;
  SetLength(Decls, Length(Members));
  for var I:= 0 to High(Members) do
  begin
    Decls[I]:= ReadHeader(Members[I].Path, Members[I].Line);
    if Length(Decls[I].Items) <> FParamCount then
      Refuse(csrUnparsedSite, '%s:%d: the header lists %d parameters, the index %d', [ExtractFileName(Members[I].Path),
        Members[I].Line, Length(Decls[I].Items), FParamCount]);
  end;
  pPlan.Before:= RenderList(Decls[0].Items);
  var News: TArray<TArray<TParamItem>>;
  SetLength(News, Length(Members));
  News[0]:= BuildNew(Decls[0].Items);
  pPlan.After:= RenderList(News[0]);
  for var I:= 0 to High(Members) do
  begin
    if I > 0 then News[I]:= Mapped(Decls[I].Items, True);
    CheckMemberChange(Members[I], Decls[I].Items, News[I], Decls[I].IsFunction);
  end;
  CheckGaps(Decls[0].Items, News[0]);
  CheckDfm;
  var Sites:= CollectSites;
  CheckUnresolved;
  for var I:= 0 to High(Members) do
  begin
    CheckUncertainCalls(Members[I], Decls[I].Items);
    CheckRebinding(Members[I], Decls[I].Items, News[I], Sites);
  end;
  for var I:= 0 to High(Members) do
    PlanMember(Members[I], Decls[I], News[I], I = 0);
  for var S in Sites do
  begin
    PlanSite(S);
    var C: TChangeSignatureSite;
    C.FilePath:= S.Path;
    C.Line:= S.Line;
    pPlan.CallSites:= pPlan.CallSites + [C];
  end;
  CheckFresh;
  FEdits.Sort(TComparer<TTextEdit>.Construct(
    function(const pA, pB: TTextEdit): Integer
    begin
      Result:= CompareText(pA.FilePath, pB.FilePath);
      if Result = 0 then Result:= pA.Line - pB.Line;
      if Result = 0 then Result:= pA.Col - pB.Col;
    end));
  pPlan.Edits:= FEdits.ToArray;
  pPlan.NotSeen:= FNotSeen;
end;

function PlanChangeSignature(const pStore: ISymbolStore; const pRequest: TChangeSignatureRequest): TChangeSignaturePlan;
begin
  Result:= Default(TChangeSignaturePlan);
  Result.Target:= pRequest.Target;
  Result.Op:= pRequest.Op;
  if (pStore = nil) or (pStore is not TSQLiteSymbolStore) then
  begin
    Result.Refusal:= csrNoTarget;
    Result.Reason:= 'no SQLite index';
    Exit;
  end;
  var Planner:= TSigPlanner.Create(pStore, pRequest);
  try
    try
      Planner.Run(Result);
    except
      on E: ECsRefused do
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

function RenderChangeSignaturePlan(const pPlan: TChangeSignaturePlan): string;
begin
  var Lines: TArray<string>:= [Format('change-signature %s %s', [pPlan.Target, OpName(pPlan.Op)])];
  if pPlan.Refused then
    Lines:= Lines + [Format('refused: %s: %s', [ChangeSignatureRefusalCode(pPlan.Refusal), pPlan.Reason])]
  else
  begin
    Lines:= Lines + ['before: ' + pPlan.Before, 'after: ' + pPlan.After, Format('call sites: %d', [Length(pPlan.CallSites)])];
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
