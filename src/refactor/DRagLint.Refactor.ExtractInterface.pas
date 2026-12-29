unit DRagLint.Refactor.ExtractInterface;

// ---------------------------------------------------------------------------
// `extract-interface` (E-REFACTOR-5): declares an interface holding the members of a class that the rest of the project
// uses, and adds it to the class's heritage. Purely additive: no consumer is retyped, so no lifetime changes.
// Spec: docs\superpowers\specs\2026-11-06-extract-interface-lazy-init.md
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces;

type
  /// <summary>The flags of one `extract-interface` run.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.ExtractInterface.pas) ?, DRagLint.CLI.OtherVerbs.DoExtractInterface (DRagLint.CLI.OtherVerbs.pas), DRagLint.Refactor.ExtractInterface.RunExtractInterface (DRagLint.Refactor.ExtractInterface.pas) ?, DRagLint.Refactor.ExtractInterface.TIfacePlanner.Create (DRagLint.Refactor.ExtractInterface.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs, DRagLint.Refactor.ExtractInterface</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExtractInterfaceOptions = record
    /// <summary>--class: the class's name or qualified name; 2.1: a comma list of several classes extracts the members
    /// they have in common (same name, same declaration) and adds the interface to every one of them (--name required).</summary>
    ClassRef: string;
    /// <summary>--own-unit (2.1): the interface goes into a NEW unit of this name, in the folder of the (first) class's
    /// unit; every class's unit gains it in its uses and, with Project, the .dpr / .dproj register it. '' = the interface
    /// goes into the class's own unit, in front of the class.</summary>
    OwnUnit: string;
    /// <summary>--members: comma list that replaces the computed set; '' = the members used from outside the class.</summary>
    Members: string;
    /// <summary>--name: the interface's name; '' = I + the class's name without its T.</summary>
    IfaceName: string;
    /// <summary>--reparent-interfaced: a class whose direct parent is TObject becomes a TInterfacedObject.</summary>
    Reparent: Boolean;
    /// <summary>--reparent-interfaced=norefcount: with Reparent, the new parent is TSingletonImplementation (System.Generics.Defaults), an IInterface base that never counts references, so Free stays the owner's call. The unit must already use System.Generics.Defaults.</summary>
    NoRefCount: Boolean;
    /// <summary>--project: required with --apply; bounds the edit to the project's own roots.</summary>
    Project: string;
    /// <summary>--platform, '' = win64.</summary>
    Platform: string;
    /// <summary>--rsvars, '' = the Studio the registry / BDS names.</summary>
    RsVars: string;
    /// <summary>--build-timeout in whole seconds, as typed; '' or '0' = no limit.</summary>
    BuildTimeout: string;
    /// <summary>--apply: write through the scratch build and the compile gate; otherwise the plan is printed.</summary>
    Apply: Boolean;
    /// <summary>--preview-json (2.1 F01): print refactor-preview/1 of the rewrite --apply would write; write nothing.</summary>
    PreviewJson: Boolean;
    /// <summary>--no-backup (apply only).</summary>
    NoBackup: Boolean;
    /// <summary>--no-compile: legal on the plan only; refused with --apply.</summary>
    NoCompile: Boolean;
    /// <summary>--format json.</summary>
    Json: Boolean;
    /// <summary>--retype-consumer &lt;Routine&gt;.&lt;param&gt;: the second step, after the interface exists and the project is
    /// re-indexed. The one parameter, typed as the class, is retyped to the interface the class implements; nothing is
    /// extracted. '' = extract.</summary>
    RetypeConsumer: string;
  end;

/// <summary>Runs the verb: prints the plan and, with --apply, writes through ApplyThroughScratch.</summary>
/// <param name="pStore">The project's index; must be a SQLite store.</param>
/// <param name="pLibraries">The platform library indexes, or none; without them an ancestor the project does not declare is
/// unresolved-ancestor unless it is TInterfacedObject or another class known to implement IInterface.</param>
/// <param name="pOpts">The flags.</param>
/// <returns>0: plan (a refusal included, named in it), or applied and built. 1: --apply refused or a gate refused, the project is
/// unchanged. 2: bad flags, no such class, an ambiguous class, or a rollback that failed.</returns>
/// <remarks>
/// A member counts as used when a reference from outside the class resolves to it, or names it through a receiver
/// typed as the class or a descendant; a reference in the class or an implicit-Self one in a descendant does not. Left out, the
/// run carrying on: field, not-public, class-member, generic-method, class-scope-name, field-backed-property,
/// property-specifier, no-such-member. Refused whole, in this order: include-file, stale-file, outside-roots, class-helper,
/// generic-class, nested-class, ifdef-in-class, type-on-same-line, name-taken, unresolved-ancestor, no-iinterface,
/// no-used-members. The GUID is a hash of the unit, the interface and its members, so the plan shows the bytes --apply
/// writes.
/// With RetypeConsumer the run retypes ONE parameter instead (P22, lane v151 REPARENT): from the class to the interface
/// the class or an ancestor lists (--name picks one). The proof is a lifetime proof plus a use proof. Lifetime: the
/// class's IInterface must never count references -- the chain reaches TSingletonImplementation, TNoRefCountObject or
/// TComponent, or a project class whose own _AddRef body is `Result:= -1` -- because a caller passes an object reference
/// and the compiler's hidden interface temporary would otherwise free that caller's instance at count 0, which no build
/// shows. Use: in the body every occurrence of the parameter is `p.Member` with Member in the interface, `p = nil`,
/// `p &lt;&gt; nil` or `Assigned(p)`. Callers are not edited: an object converts to an interface it implements. Refused,
/// in this order: param-not-class, include-file, stale-file, outside-roots, var-param, param-group, virtual-method,
/// overloaded, no-body, no-iinterface / unresolved-ancestor / lifetime-refcounted / lifetime-unknown, not-implemented,
/// interface-ambiguous, method-resolution, reimplemented, use-not-interface, header-shape. --retype-consumer with
/// --members or --reparent-interfaced is exit 2: one step per run.
/// 2.1, several classes (ClassRef `TA,TB`): each class passes the refusals above, the refusal naming the class; the set
/// is every member all of them declare publicly with the same declaration (whitespace and case aside; an overloaded
/// name compares its whole overload set, a property its declaration and its accessors'), the text the first class's.
/// Left out besides the kinds above: not-common, signature-mismatch. Refused whole: classes-in-different-units (without
/// OwnUnit), no-common-members. Exit 2: a class named twice, several classes without --name, several classes with
/// --retype-consumer. `uses` is 0 for several classes: the set is the common members, not the used ones.
/// 2.1, OwnUnit: the interface is the whole of a new unit whose uses are the source units' uses its signatures need
/// (found through the indexes; one name resolved in none copies the source's interface uses whole, the plan says
/// which). Left out: names-source-type (a declaration names a type or constant of a source unit, the class included).
/// Refused: own-unit-exists, own-unit-package, own-unit-project-shape, own-unit-no-uses-place. Exit 2: a name that is
/// not a (dotted) identifier, OwnUnit with --retype-consumer. Classes in different units are allowed with OwnUnit.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.OtherVerbs.DoExtractInterface (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: Default, DRagLint.Refactor.CompileGate.GateMessageReport, DRagLint.Refactor.ExtractInterface.PrintJson, DRagLint.Refactor.ExtractInterface.PrintText, DRagLint.Refactor.ExtractInterface.RunExtractInterface.Fail, DRagLint.Refactor.ExtractInterface.TIfacePlanner.Create, DRagLint.Refactor.ExtractInterface.TIfacePlanner.Run, DRagLint.Refactor.ExtractInterface.Units.IsUnitName, DRagLint.Refactor.Preview.EmitNoProjectPreview, DRagLint.Refactor.Preview.EmitPreview (+13 more)</para>
/// <para>Returns: Fail(Format('%s --own-unit %s is not a unit name (an identifier, or dotted identifiers)', [CVerb, pOpts.OwnUnit])); Fail(CVerb + ' --retype-consumer is a step of its own: extract (and reparent) first, re-index, then retype'); Fail(CVerb + ' --retype-consumer retypes one parameter to one class''s interface: it takes neither several classes nor --own-unit'); CExitOk; EmitPreview(P); CExitRefused</para>
/// <para>Complexity: 32 (cyclomatic, outer body), 84 lines (full implementation)</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.GateMessageReport"/>
/// <seealso cref="DRagLint.Refactor.ExtractInterface.PrintJson"/>
/// <seealso cref="DRagLint.Refactor.ExtractInterface.PrintText"/>
/// <seealso cref="DRagLint.Refactor.ExtractInterface.RunExtractInterface.Fail"/>
/// <seealso cref="DRagLint.Refactor.ExtractInterface.TIfacePlanner.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunExtractInterface(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>;
  const pOpts: TExtractInterfaceOptions): Integer;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.JsonFile, { JsonDocText }
  System.Classes, System.IOUtils, System.JSON, System.StrUtils, System.RegularExpressions, DRagLint.Core.DelphiName, System.Hash,
  System.Generics.Collections, Winapi.Windows,
  FireDAC.Comp.Client,
  DRagLint.Project.OwnRoots, DRagLint.Report.CyclePlan, DRagLint.Refactor.CompileGate, DRagLint.Refactor.VerbShape, DRagLint.Refactor.Preview,
  DRagLint.Refactor.RedundantCast, DRagLint.Refactor.ChangeSignature.Family, DRagLint.Refactor.ExtractInterface.Units, DRagLint.Storage.SQLite;

const
  CExitOk      = 0;
  CExitRefused = 1;
  CExitError   = 2;
  CMaxChain    = 64;
  CVerb        = 'extract-interface';
  CSchema      = 'extract-interface/1';
  CKeptDirectives: array[0..10] of string = ('overload', 'stdcall', 'cdecl', 'pascal', 'safecall', 'register', 'winapi',
    'deprecated', 'platform', 'experimental', 'library');
  CKnownInterfaced: array[0..4] of string = ('TInterfacedObject', 'TComponent', 'TAggregatedObject', 'TContainedObject',
    'TInterfacedPersistent');
  CIUnknownMembers: array[0..2] of string = ('QueryInterface', '_AddRef', '_Release');
  { --retype-consumer: RTL bases whose _AddRef / _Release never free the instance (TComponent: while no VCLComObject) }
  CNoRefCount: array[0..2] of string = ('TSingletonImplementation', 'TNoRefCountObject', 'TComponent');
  { ... and the ones that count, themselves or through a controller / owner interface }
  CRefCounted: array[0..3] of string = ('TInterfacedObject', 'TAggregatedObject', 'TContainedObject', 'TInterfacedPersistent');
  CRoutineKinds = '''procedure'', ''function'', ''method'', ''constructor'', ''destructor''';
  { --own-unit: the unit-level kinds a declaration can name, and System's names, which need no uses entry }
  CNamedKinds = '''class'', ''record'', ''enum'', ''type'', ''interface'', ''classref'', ''const''';
  CSystemNames: array[0..37] of string = ('Integer', 'Cardinal', 'ShortInt', 'SmallInt', 'LongInt', 'Int64', 'UInt64', 'Byte',
    'Word', 'LongWord', 'NativeInt', 'NativeUInt', 'Boolean', 'ByteBool', 'WordBool', 'LongBool', 'Char', 'AnsiChar', 'WideChar',
    'string', 'AnsiString', 'WideString', 'UnicodeString', 'ShortString', 'RawByteString', 'UTF8String', 'Single', 'Double',
    'Extended', 'Real', 'Currency', 'Pointer', 'Variant', 'TObject', 'TClass', 'IInterface', 'TGUID', 'TDateTime');

type
  TClassRow = record
    Id, FileId, ParentId: Int64;
    Name, QName, Heritage, GenericParams, Path, ParentKind: string;
    IsHelper: Boolean;
    StartLine, StartCol, EndLine, EndCol: Integer;
  end;

  TMemberRow = record
    Id: Int64;
    Kind, Name, Modifiers, GenericParams: string;
    VisExplicit, IsClassMethod: Boolean;
    StartLine, StartCol, EndLine, EndCol: Integer;
  end;

  TUseCount = record
    Count: Integer;
    First: string;
  end;

  TUseRow = record
    Enclosing, Target, Symbol: Int64;
    Receiver, ReceiverType, Place: string;
  end;

  TPlannedMember = record
    Name, Kind: string;
    Uses_: Integer;
    FirstUse: string;
    Reason: string; // the left-out reason's words; '' for a member that went in
    LeftKind: string;
  end;

  { one line of a --retype-consumer edit, whole, before and after }
  TRetypeEdit = record
    Line: Integer;
    Before, After: string;
  end;

  { one class's heritage, before and after (2.1: several classes, --own-unit) }
  THeritageChange = record
    ClassQName, Path, Before, After: string;
  end;

  { one file of a several-file plan (2.1): its whole new text, and its edits in whole lines (an --own-unit edit) }
  TPlanFile = record
    Path, Text, What: string;
    Enc: TEncoding;
    IsNew: Boolean;
    Edits: TArray<TRetypeEdit>;
  end;

  TIfacePlan = record
    ClassQName, FilePath, IfaceName, Guid, RefusalKind, RefusalReason: string;
    Line: Integer;
    Text: string;            // the interface's declaration, as inserted
    HeritageBefore, HeritageAfter: string;
    NeedsForward: Boolean;
    Members, LeftOut: TArray<TPlannedMember>;
    NewText: string;         // the whole file after the edit; '' on a refusal
    Enc: TEncoding;
    { --retype-consumer only }
    Retype: Boolean;
    Consumer, Param, Lifetime: string;
    Edits: TArray<TRetypeEdit>;
    { 2.1: several classes and --own-unit }
    Classes: TArray<string>;            // the classes' qualified names, in --class order
    Heritages: TArray<THeritageChange>;
    OwnUnit, OwnUnitPath, OwnUnitText: string;
    OwnUnitUses: TArray<string>;
    UsesCopiedFor: string;              // '' = uses computed; else the name no index resolved (uses copied whole)
    ProjectNote: string;                // '' = the project files are planned; else why not
    Files: TArray<TPlanFile>;           // every file an --apply writes; empty = NewText into FilePath
  end;

  TIfacePlanner = class  // dl:ok high-response@e0ef -- one planner class holds one proof and its connections; the split would hide the order of the refusals
  strict private
    FConn    : TFDConnection;
    FLibs    : TArray<TFDConnection>;
    FOpts    : TExtractInterfaceOptions;
    FStore   : ISymbolStore;
    FOwn     : TOwnRoots;
    FSource  : TMaskedSource;
    FClass   : TClassRow;
    FMembers : TArray<TMemberRow>;
    FPlan    : TIfacePlan;
    { 2.1: several classes / --own-unit }
    FOwned     : TObjectList<TMaskedSource>;  // every source read; FSource is one of them
    FClasses   : TArray<TClassRow>;
    FSrcOf     : TArray<TMaskedSource>;
    FMembersOf : TArray<TArray<TMemberRow>>;
    FSourceNames: TDictionary<string, string>; // --own-unit: lower name of a source unit's type / const -> its unit
    procedure UseClass(pIndex: Integer);
    function Multi: Boolean;
    function Shape(const pM: TMemberRow; out pReason, pDecl: string; out pAccessors: TArray<TMemberRow>): string;
    procedure ChooseCommon;
    function RefuseOwnUnit: Boolean;
    procedure LoadSourceNames;
    function NamesSourceType(const pText: string; out pName: string): Boolean;
    function UnitsDeclaring(const pName: string): TArray<string>;
    function OwnUnitUses(const pBody: string; out pCopiedFor: string): TArray<string>;
    class function MainSourceOf(const pProject: string): string; static;
    procedure PlaceSameUnit(const pInsertLine: Integer);
    procedure PlaceOwnUnit(const pEol: string);
    procedure Refuse(const pKind, pReason: string);
    procedure LeaveOut(const pName, pKind, pReason: string; const pUse: TUseCount);
    class function Rows(pConn: TFDConnection; const pSql: string; const pName: string): TArray<TClassRow>; static;
    function ReadMembers: TArray<TMemberRow>;
    function ComputeUses: TDictionary<string, TUseCount>;
    function Descendants: TDictionary<Int64, Boolean>;
    function ChainVerdict(out pReparentable: Boolean): string;
    function Slice(const pM: TMemberRow): string;
    function HeaderEnd(pFrom, pTo: Integer): Integer;
    function MethodText(const pM: TMemberRow): string;
    function NamesClassScope(const pM: TMemberRow): Boolean;
    function RefuseClass: Boolean;
    function ReparentBase: string;
    function HeritageEdit(out pOffset, pRemove: Integer; out pInsert, pBefore, pAfter: string): Boolean;
    function PropertyFits(const pM: TMemberRow; out pKind, pReason: string; out pAccessors: TArray<TMemberRow>; out pDecl: string): Boolean;
    procedure Build(const pInGoes: TArray<TMemberRow>; const pProps: TArray<string>);
    procedure Choose(const pUsed: TDictionary<string, TUseCount>);
    function ResolveClass(const pName: string; out pRow: TClassRow; out pConn: TFDConnection): Boolean;
    class function QuietAddRef(pConn: TFDConnection; const pRow: TClassRow; out pDeclares: Boolean): Boolean; static;
    function LifetimeVerdict(out pWhy: string): string;
    function PickInterface(out pIfaceId: Int64; out pKind, pReason: string): string;
    function InterfaceMembers(pIfaceId: Int64): TArray<string>;
    function MapsInterface(const pIface: string): string;
    function ReimplementedBy(const pIface: string): string;
    class function ForeignUse(pSrc: TMaskedSource; pFrom, pTo: Integer; const pParam: string; const pMembers: TArray<string>): Integer; static;
    procedure PlanRetype(out pError: string);
  public
    constructor Create(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>; const pOpts: TExtractInterfaceOptions);
    destructor Destroy; override;
    /// <summary>Plans the run.</summary>
    /// <param name="pError">Receives the message of an exit-2 failure.</param>
    /// <returns>The plan.</returns>
    function Run(out pError: string): TIfacePlan;
  end;

function Leaf(const pName: string): string;
begin
  Result:= Trim(TNameRegEx.Replace(pName, '<.*$', ''));
  while Result.Contains('.') do Result:= Copy(Result, Pos('.', Result) + 1, MaxInt);
end;

function HeritageList(const pHeritage: string): TArray<string>;
begin
  Result:= nil;
  for var P in HeritageTypes(pHeritage) do Result:= Result + [Leaf(P)];
end;

function NameBasedGuid(const pSeed: string): string;
begin
  Result:= GUIDToString(TGUID.Create(THashMD5.GetHashBytes(LowerCase(pSeed))));
end;

// One row of the class query.
function ClassRowOf(pQ: TFDQuery): TClassRow;
begin
  Result:= Default(TClassRow);
  Result.Id:= pQ.FieldByName('id').AsLargeInt;
  Result.FileId:= pQ.FieldByName('file_id').AsLargeInt;
  Result.ParentId:= pQ.FieldByName('pid').AsLargeInt;
  Result.Name:= pQ.FieldByName('name').AsString;
  Result.QName:= pQ.FieldByName('qualified_name').AsString;
  Result.Heritage:= pQ.FieldByName('h').AsString;
  Result.GenericParams:= pQ.FieldByName('g').AsString;
  Result.Path:= pQ.FieldByName('path').AsString;
  Result.ParentKind:= pQ.FieldByName('pk').AsString;
  Result.IsHelper:= pQ.FieldByName('hp').AsInteger <> 0;
  Result.StartLine:= pQ.FieldByName('start_line').AsInteger;
  Result.StartCol:= pQ.FieldByName('start_col').AsInteger;
  Result.EndLine:= pQ.FieldByName('end_line').AsInteger;
  Result.EndCol:= pQ.FieldByName('end_col').AsInteger;
end;

// One row of the member query.
function MemberRowOf(pQ: TFDQuery): TMemberRow;
begin
  Result:= Default(TMemberRow);
  Result.Id:= pQ.FieldByName('id').AsLargeInt;
  Result.Kind:= pQ.FieldByName('kind').AsString;
  Result.Name:= pQ.FieldByName('name').AsString;
  Result.Modifiers:= pQ.FieldByName('m').AsString;
  Result.GenericParams:= pQ.FieldByName('g').AsString;
  Result.VisExplicit:= pQ.FieldByName('ve').AsInteger <> 0;
  Result.IsClassMethod:= pQ.FieldByName('cm').AsInteger <> 0;
  Result.StartLine:= pQ.FieldByName('start_line').AsInteger;
  Result.StartCol:= pQ.FieldByName('start_col').AsInteger;
  Result.EndLine:= pQ.FieldByName('end_line').AsInteger;
  Result.EndCol:= pQ.FieldByName('end_col').AsInteger;
end;

// One row of the reference query.
function UseRowOf(pQ: TFDQuery): TUseRow;
begin
  Result.Enclosing:= pQ.FieldByName('enc').AsLargeInt;
  Result.Target:= pQ.FieldByName('tgt').AsLargeInt;
  Result.Symbol:= pQ.FieldByName('sym').AsLargeInt;
  Result.Receiver:= pQ.FieldByName('rcv').AsString;
  Result.ReceiverType:= pQ.FieldByName('rty').AsString;
  Result.Place:= pQ.FieldByName('path').AsString + ':' + pQ.FieldByName('start_line').AsString;
end;

constructor TIfacePlanner.Create(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>; const pOpts: TExtractInterfaceOptions);
begin
  inherited Create;
  FStore:= pStore;
  FOpts := pOpts;
  FConn := (pStore as TSQLiteSymbolStore).GetConnection;
  for var L in pLibraries do
    if L is TSQLiteSymbolStore then FLibs:= FLibs + [(L as TSQLiteSymbolStore).GetConnection];
  if pOpts.Project <> '' then FOwn:= TOwnRoots.Load(ExtractFilePath(ExpandFileName(pOpts.Project)));
  FOwned:= TObjectList<TMaskedSource>.Create(True);
  FSourceNames:= TDictionary<string, string>.Create;
end;

destructor TIfacePlanner.Destroy;
begin
  FSourceNames.Free;
  FOwned.Free;  // FSource is one of them
  inherited Destroy;
end;

procedure TIfacePlanner.UseClass(pIndex: Integer);
begin
  FClass  := FClasses[pIndex];  // dl:ok index-possibly-out-of-range@78c7 -- every caller passes an index of FClasses (0, a loop over it, or one kept from such a loop)
  FSource := FSrcOf[pIndex];
  FMembers:= FMembersOf[pIndex];
end;

function TIfacePlanner.Multi: Boolean;
begin
  Result:= Length(FClasses) > 1;
end;

procedure TIfacePlanner.Refuse(const pKind, pReason: string);
begin
  FPlan.RefusalKind  := pKind;
  FPlan.RefusalReason:= pReason;
end;

procedure TIfacePlanner.LeaveOut(const pName, pKind, pReason: string; const pUse: TUseCount);
begin
  var M:= Default(TPlannedMember);
  M.Name    := pName;
  M.LeftKind:= pKind;
  M.Reason  := pReason;
  M.Uses_   := pUse.Count;
  M.FirstUse:= pUse.First;
  FPlan.LeftOut:= FPlan.LeftOut + [M];
end;

class function TIfacePlanner.Rows(pConn: TFDConnection; const pSql: string; const pName: string): TArray<TClassRow>;
begin
  Result:= nil;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT s.id, s.file_id, COALESCE(s.parent_id, 0) AS pid, s.name, s.qualified_name, COALESCE(s.heritage, '''') AS h, ' +
      'COALESCE(s.generic_params, '''') AS g, f.path, COALESCE(p.kind, '''') AS pk, COALESCE(s.is_helper, 0) AS hp, ' +
      's.start_line, s.start_col, s.end_line, s.end_col, ' +
      '(SELECT COUNT(*) FROM symbols c WHERE c.parent_id = s.id) AS kids ' +
      'FROM symbols s JOIN files f ON f.id = s.file_id LEFT JOIN symbols p ON p.id = s.parent_id ' +
      'WHERE s.kind = ''class'' AND ' + pSql;
    Q.ParamByName('n').AsWideString:= pName;
    Q.Open;
    var KidsField:= Q.FieldByName('kids');
    while not Q.Eof do
    begin
      var R:= ClassRowOf(Q);
      { a forward `TFoo = class;` is one line, no heritage, no members }
      var Forward_:= (R.StartLine = R.EndLine) and (R.Heritage = '') and (KidsField.AsInteger = 0);
      if not Forward_ then Result:= Result + [R];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TIfacePlanner.ReadMembers: TArray<TMemberRow>;
begin
  Result:= nil;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT id, kind, name, COALESCE(modifiers, '''') AS m, COALESCE(generic_params, '''') AS g, COALESCE(vis_explicit, 0) AS ve, ' +
      'COALESCE(is_class_method, 0) AS cm, start_line, start_col, end_line, end_col FROM symbols WHERE parent_id = :c ORDER BY start_line, start_col';
    Q.ParamByName('c').AsLargeInt:= FClass.Id;
    Q.Open;
    while not Q.Eof do
    begin
      Result:= Result + [MemberRowOf(Q)];

      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TIfacePlanner.Descendants: TDictionary<Int64, Boolean>;
begin
  Result:= TDictionary<Int64, Boolean>.Create;
  var Names:= TDictionary<string, Boolean>.Create;
  var Q:= TFDQuery.Create(nil);
  try
    Names.Add(LowerCase(FClass.Name), True);
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT id, name, heritage FROM symbols WHERE kind = ''class'' AND heritage IS NOT NULL AND heritage <> ''''';
    Q.Open;
    var IdField:= Q.FieldByName('id');
    var NameField:= Q.FieldByName('name');
    var HeritageField:= Q.FieldByName('heritage');
    var Grew:= True;
    while Grew do
    begin
      Grew:= False;
      Q.First;
      while not Q.Eof do
      begin
        var Parents:= HeritageList(HeritageField.AsString);
        var Id:= IdField.AsLargeInt;
        if (Length(Parents) > 0) and Names.ContainsKey(LowerCase(Parents[0])) and not Result.ContainsKey(Id) then
        begin
          Result.Add(Id, True);
          Names.AddOrSetValue(LowerCase(NameField.AsString), True);
          Grew:= True;
        end;
        Q.Next;
      end;
    end;
  finally
    Q.Free;
    Names.Free;
  end;
end;

function TIfacePlanner.ComputeUses: TDictionary<string, TUseCount>;
var
  Parent: TDictionary<Int64, Int64>;
  Family: TDictionary<Int64, Boolean>;
  Ids: TDictionary<Int64, Boolean>;
  FamilyNames: TDictionary<string, Boolean>;
  Counts: TDictionary<string, TUseCount>;

  function ReachesOwner(pFrom: Int64; out pInDescendant: Boolean): Boolean;
  begin
    Result:= False;
    pInDescendant:= False;
    var Cur:= pFrom;
    var Guard:= 0;
    while (Cur > 0) and (Guard < CMaxChain) do
    begin
      if Cur = FClass.Id then Exit(True);
      if Family.ContainsKey(Cur) then pInDescendant:= True;
      var Up: Int64;
      if not Parent.TryGetValue(Cur, Up) then
      begin
        var Q:= TFDQuery.Create(nil);
        try
          Q.Connection:= FConn;
          Q.SQL.Text:= 'SELECT COALESCE(parent_id, 0) FROM symbols WHERE id = :i';
          Q.ParamByName('i').AsLargeInt:= Cur;
          Q.Open;
          Up:= if Q.Eof then 0 else Q.Fields[0].AsLargeInt;
        finally
          Q.Free;
        end;
        Parent.Add(Cur, Up);
      end;
      Cur:= Up;
      Inc(Guard);
    end;
  end;

  function IsOutsideUse(const pRow: TUseRow): Boolean;
  begin
    Result:= Ids.ContainsKey(pRow.Target) or Ids.ContainsKey(pRow.Symbol) or
      ((pRow.ReceiverType <> '') and FamilyNames.ContainsKey(LowerCase(Leaf(pRow.ReceiverType))));
    if not Result then Exit;
    var InDescendant: Boolean;
    var Owned:= ReachesOwner(pRow.Enclosing, InDescendant);
    var ImplicitSelf:= InDescendant and ((pRow.Receiver = '') or SameText(pRow.Receiver, 'Self') or SameText(pRow.Receiver, 'inherited'));
    Result:= not Owned and not ImplicitSelf;
  end;

  procedure Tally(const pName, pPlace: string);
  begin
    var U: TUseCount;
    if not Counts.TryGetValue(LowerCase(pName), U) then
    begin
      U:= Default(TUseCount);
      U.First:= pPlace;
    end;
    Inc(U.Count);
    Counts.AddOrSetValue(LowerCase(pName), U);
  end;

begin
  Counts:= TDictionary<string, TUseCount>.Create;
  Result:= Counts;
  Parent:= TDictionary<Int64, Int64>.Create;
  Family:= Descendants;
  Ids:= TDictionary<Int64, Boolean>.Create;
  FamilyNames:= TDictionary<string, Boolean>.Create;
  var Q:= TFDQuery.Create(nil);
  try
    FamilyNames.AddOrSetValue(LowerCase(FClass.Name), True);
    for var M in FMembers do Ids.AddOrSetValue(M.Id, True);
    Q.Connection:= FConn;
    { the descendants' names: a receiver typed as one of them still reaches the class's members }
    Q.SQL.Text:= 'SELECT name FROM symbols WHERE id = :i';
    for var D in Family.Keys do
    begin
      Q.Close;
      Q.ParamByName('i').AsLargeInt:= D;
      Q.Open;
      if not Q.Eof then FamilyNames.AddOrSetValue(LowerCase(Q.Fields[0].AsString), True);
    end;
    Q.Close;
    Q.SQL.Text:= 'SELECT COALESCE(r.enclosing_symbol_id, 0) AS enc, COALESCE(r.receiver_text, '''') AS rcv, COALESCE(r.receiver_type_text, '''') AS rty, ' +
      'COALESCE(c.target_symbol_id, 0) AS tgt, COALESCE(r.symbol_id, 0) AS sym, f.path, r.start_line ' +
      'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id WHERE r.name_text = :n COLLATE NOCASE ORDER BY f.path, r.start_line';
    var Asked:= TDictionary<string, Boolean>.Create;
    try
      for var M in FMembers do
      begin
        if Asked.ContainsKey(LowerCase(M.Name)) then Continue;
        Asked.Add(LowerCase(M.Name), True);
        Q.Close;
        Q.ParamByName('n').AsWideString:= M.Name;
        Q.Open;
        var Seen:= TDictionary<string, Boolean>.Create;  { a call has a call row and a member-access row at one place }
        try
          while not Q.Eof do
          begin
            var Row:= UseRowOf(Q);
            if IsOutsideUse(Row) and not Seen.ContainsKey(LowerCase(Row.Place)) then
            begin
              Seen.Add(LowerCase(Row.Place), True);
              Tally(M.Name, Row.Place);
            end;
            Q.Next;
          end;
        finally
          Seen.Free;
        end;
      end;
    finally
      Asked.Free;
    end;
  finally
    Q.Free;
    FamilyNames.Free;
    Ids.Free;
    Family.Free;
    Parent.Free;
  end;
end;

// '' when the chain implements IInterface; else the refusal's kind.
function TIfacePlanner.ChainVerdict(out pReparentable: Boolean): string;  // dl:ok too-many-exit-points@1934 -- one guard per named refusal, in the documented order: the exits are the contract
begin
  Result:= '';
  pReparentable:= False;
  var Cur:= FClass.Heritage;
  var Depth:= 0;
  var All:= [FConn] + FLibs;
  while Depth < CMaxChain do
  begin
    var Entries:= HeritageList(Cur);
    if Length(Entries) >= 2 then Exit; { it already takes an interface and compiles }
    if (Length(Entries) = 0) or SameText(Entries[0], 'TObject') then
    begin
      pReparentable:= Depth = 0;
      Exit('no-iinterface');
    end;
    if MatchText(Entries[0], CKnownInterfaced) then Exit;
    var Found: TArray<TClassRow>:= nil;
    var FromConn: TFDConnection:= nil;
    for var C in All do
    begin
      Found:= Rows(C, 's.name = :n COLLATE NOCASE', Entries[0]);
      if Length(Found) > 0 then
      begin
        FromConn:= C;
        Break;
      end;
    end;
    if Length(Found) = 0 then
    begin
      { an interface as the first entry: `TFoo = class(IBar)` }
      var Q:= TFDQuery.Create(nil);
      try
        Q.Connection:= FConn;
        Q.SQL.Text:= 'SELECT 1 FROM symbols WHERE kind = ''interface'' AND name = :n COLLATE NOCASE';
        Q.ParamByName('n').AsWideString:= Entries[0];
        Q.Open;
        if not Q.Eof then Exit;
      finally
        Q.Free;
      end;
      Exit('unresolved-ancestor');
    end;
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FromConn;
      Q.SQL.Text:= 'SELECT COUNT(DISTINCT name) FROM symbols WHERE parent_id = :p AND name IN (''' + String.Join(''',''', CIUnknownMembers) + ''')';
      Q.ParamByName('p').AsLargeInt:= Found[0].Id;
      Q.Open;
      if Q.Fields[0].AsInteger = Length(CIUnknownMembers) then Exit;
    finally
      Q.Free;
    end;
    Cur:= Found[0].Heritage;
    Inc(Depth);
  end;
  Result:= 'unresolved-ancestor';
end;

function TIfacePlanner.Slice(const pM: TMemberRow): string;
begin
  var A:= FSource.OffsetOf(pM.StartLine, pM.StartCol);
  var B:= FSource.OffsetOf(pM.EndLine, pM.EndCol);
  Result:= Copy(FSource.Text, A, B - A);
end;

// The offset of the first `;` outside parentheses and brackets in [pFrom, pTo); 0 when there is none.
function TIfacePlanner.HeaderEnd(pFrom, pTo: Integer): Integer;
begin
  Result:= 0;
  var Depth:= 0;
  for var I:= pFrom to pTo - 1 do
    case FSource.Masked[I] of
      '(', '[': Inc(Depth);
      ')', ']': Dec(Depth);
      ';': if Depth = 0 then Exit(I);
    end;
end;

function TIfacePlanner.MethodText(const pM: TMemberRow): string;
begin
  var A:= FSource.OffsetOf(pM.StartLine, pM.StartCol);
  var B:= FSource.OffsetOf(pM.EndLine, pM.EndCol);
  var H:= HeaderEnd(A, B);
  if H = 0 then Exit(Trim(Copy(FSource.Text, A, B - A)));
  Result:= Copy(FSource.Text, A, H - A + 1);
  { the directives after the header: each kept one in its source form }
  var P:= H + 1;
  while P < B do
  begin
    var Q:= HeaderEnd(P, B);
    if Q = 0 then Q:= B;
    var Word_:= LowerCase(Trim(Copy(FSource.Masked, P, Q - P)));
    if Word_.Contains(' ') then Word_:= Copy(Word_, 1, Pos(' ', Word_) - 1);
    if MatchText(Word_, CKeptDirectives) then Result:= Result + ' ' + Trim(Copy(FSource.Text, P, Q - P)) + ';';
    P:= Q + 1;
  end;
end;

// True when the member's declaration names a type or constant declared inside the class: not in scope in front of it.
function TIfacePlanner.NamesClassScope(const pM: TMemberRow): Boolean;
begin
  Result:= False;
  var A:= FSource.OffsetOf(pM.StartLine, pM.StartCol);
  var B:= FSource.OffsetOf(pM.EndLine, pM.EndCol);
  var Masked:= Copy(FSource.Masked, A, B - A);
  for var Other in FMembers do
    if not MatchText(Other.Kind, ['method', 'property', 'field', 'function', 'procedure', 'constructor', 'destructor']) and
       TRegEx.IsMatch(Masked, NamePattern('\b' + TRegEx.Escape(Other.Name) + '\b'), [roIgnoreCase]) then Exit(True);
end;

function TIfacePlanner.RefuseClass: Boolean;  // dl:ok too-many-exit-points@bb67 -- one guard per named refusal, in the documented order: the exits are the contract
begin
  Result:= True;
  if not MatchText(ExtractFileExt(FClass.Path), ['.pas', '.dpr', '.dpk']) then
  begin
    Refuse('include-file', 'an include file compiles in every unit that includes it');
    Exit;
  end;
  if not TFile.Exists(FClass.Path) or not IsFileCurrent(FStore, FClass.Path) then
  begin
    Refuse('stale-file', 'the file changed since it was indexed; re-index');
    Exit;
  end;
  if (FOpts.Project <> '') and not FOwn.IsOurs(FClass.Path) then
  begin
    Refuse('outside-roots', 'the file lies outside the project''s own roots');
    Exit;
  end;
  if FClass.IsHelper then
  begin
    Refuse('class-helper', 'a class helper cannot implement an interface');
    Exit;
  end;
  if FClass.GenericParams <> '' then
  begin
    Refuse('generic-class', 'the interface would have to be generic over the same parameters');
    Exit;
  end;
  if MatchText(FClass.ParentKind, ['class', 'record']) then
  begin
    Refuse('nested-class', 'a nested class has no type block of its own to take the interface');
    Exit;
  end;
  FSource:= TMaskedSource.Create(FClass.Path);
  FOwned.Add(FSource);
  for var L:= FClass.StartLine to FClass.EndLine do
    if FSource.CondAt[L] or FSource.DirAt[L] then
    begin
      Refuse('ifdef-in-class', Format('line %d holds a directive: the plan would see one branch', [L]));
      Exit;
    end;
  var LineStart:= FSource.OffsetOf(FClass.StartLine, 1);
  if Trim(Copy(FSource.Masked, LineStart, FClass.StartCol - 1)) <> '' then
  begin
    Refuse('type-on-same-line', 'the class does not start its own line; there is no line to insert in front of');
    Exit;
  end;
  FPlan.IfaceName:= if FOpts.IfaceName <> '' then FOpts.IfaceName else 'I' + (if StartsText('T', FClass.Name) then Copy(FClass.Name, 2, MaxInt) else FClass.Name);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT qualified_name FROM symbols WHERE name = :n COLLATE NOCASE AND kind NOT IN (''param'', ''local_var'')';
    Q.ParamByName('n').AsWideString:= FPlan.IfaceName;
    Q.Open;
    if not Q.Eof then
    begin
      Refuse('name-taken', Format('%s already names %s; pass --name', [FPlan.IfaceName, Q.Fields[0].AsString]));
      Exit;
    end;
  finally
    Q.Free;
  end;
  var Reparentable: Boolean;
  var Chain:= ChainVerdict(Reparentable);
  if Chain = 'unresolved-ancestor' then
  begin
    Refuse(Chain, 'an ancestor is in no index given: --library-db / --platform name the platform library');
    Exit;
  end;
  if Chain = 'no-iinterface' then
  begin
    if not Reparentable then
    begin
      Refuse(Chain, 'no class of the chain implements IInterface, and the direct parent is not TObject: give the base class IInterface first');
      Exit;
    end;
    if not FOpts.Reparent then
    begin
      Refuse(Chain, 'the class does not implement IInterface; --reparent-interfaced makes its parent TInterfacedObject');
      Exit;
    end;
    if FOpts.NoRefCount and not TRegEx.IsMatch(FSource.Masked, NamePattern('\bSystem\.Generics\.Defaults\b'), [roIgnoreCase]) then
    begin
      Refuse('base-unit-missing', 'norefcount makes the parent TSingletonImplementation: add System.Generics.Defaults to the unit''s uses first');
      Exit;
    end;
  end;
  Result:= False;
end;

// The parent --reparent-interfaced writes: TInterfacedObject counts references, norefcount's TSingletonImplementation never does.
function TIfacePlanner.ReparentBase: string;
begin
  Result:= if FOpts.NoRefCount then 'TSingletonImplementation' else 'TInterfacedObject';
end;

// The edit of `TFoo = class(...)`; False when the shape is not understood.
function TIfacePlanner.HeritageEdit(out pOffset, pRemove: Integer; out pInsert, pBefore, pAfter: string): Boolean;
begin
  pOffset:= 0;
  pRemove:= 0;
  pInsert:= '';
  pBefore:= '';
  pAfter := '';
  var A:= FSource.OffsetOf(FClass.StartLine, FClass.StartCol);
  var B:= FSource.OffsetOf(FClass.EndLine, FClass.EndCol);
  var M:= TRegEx.Match(Copy(FSource.Masked, A, B - A), NamePattern('^\w+\s*=\s*(packed\s+)?class(\s+(abstract|sealed))?(\s*\()?'), [roIgnoreCase]);
  Result:= M.Success;
  if not Result then Exit;
  var After:= A + M.Index - 1 + M.Length;
  var Bare:= not EndsStr('(', M.Value);
  if Bare then
  begin
    pOffset:= After;
    pInsert:= '(' + (if FOpts.Reparent then ReparentBase else 'TObject') + ', ' + FPlan.IfaceName + ')';
    pBefore:= Copy(FSource.Text, A, After - A);
    pAfter := pBefore + pInsert;
    Exit;
  end;
  var Close_:= PosEx(')', FSource.Masked, After);
  Result:= Close_ > 0;
  if not Result then Exit;
  var Inner:= Copy(FSource.Text, After, Close_ - After);
  pBefore:= Copy(FSource.Text, A, Close_ - A + 1);
  if FOpts.Reparent and SameText(Trim(Inner), 'TObject') then
  begin
    pOffset:= After;
    pRemove:= Close_ - After;
    pInsert:= ReparentBase + ', ' + FPlan.IfaceName;
  end
  else
  begin
    pOffset:= Close_;
    pInsert:= ', ' + FPlan.IfaceName;
  end;
  pAfter:= Copy(FSource.Text, A, pOffset - A) + pInsert + Copy(FSource.Text, pOffset + pRemove, Close_ - pOffset - pRemove + 1);
end;

// True when the member is public: an explicit public / published, or the class's default visibility.
function IsPublicMember(const pM: TMemberRow): Boolean;
begin
  Result:= ContainsText(pM.Modifiers, 'public') or ContainsText(pM.Modifiers, 'published') or not pM.VisExplicit;
end;

// A declaration's comparison key: whitespace collapsed, case ignored.
function DeclKey(const pDecl: string): string;
begin
  Result:= LowerCase(TNameRegEx.Replace(Trim(pDecl), '\s+', ' '));
end;

// One whole-line change as a plan edit.
function EditOf(const pChange: TLineChange): TRetypeEdit;
begin
  Result.Line  := pChange.Line;
  Result.Before:= pChange.Before;
  Result.After := pChange.After;
end;

// The line break a text uses.
function EolOf(const pText: string): string;
begin
  Result:= if pText.Contains(#13#10) then #13#10 else #10;
end;

procedure TIfacePlanner.Build(const pInGoes: TArray<TMemberRow>; const pProps: TArray<string>);
begin
  { the text is the first class's; in the same unit it goes in front of the class that comes first }
  UseClass(0);
  var First:= 0;  // dl:ok index-possibly-out-of-range@c072 -- Run leaves at least one class; First only takes loop indexes of FClasses
  if FOpts.OwnUnit = '' then
    for var I:= 1 to High(FClasses) do
      if FClasses[I].StartLine < FClasses[First].StartLine then First:= I;  // dl:ok index-possibly-out-of-range@f6f3 -- I and First are indexes of FClasses
  var Eol:= EolOf(FSource.Text);
  var Pad:= if FOpts.OwnUnit <> '' then '  ' else StringOfChar(' ', FClasses[First].StartCol - 1);
  var Inner:= Pad + '  ';
  var Seed: TArray<string>:= nil;
  var Names: TArray<string>:= nil;
  for var C in FClasses do
  begin
    Seed:= Seed + [C.QName];
    Names:= Names + [C.Name];
  end;
  Seed:= Seed + [FPlan.IfaceName];
  var Decls: TArray<string>:= nil;
  for var M in pInGoes do
  begin
    Seed:= Seed + [M.Name];
    Decls:= Decls + [Inner + MethodText(M) + Eol];
  end;
  for var P in pProps do Decls:= Decls + [Inner + P + Eol];
  FPlan.Guid:= NameBasedGuid(String.Join('|', Seed));
  var Body:= String.Join('', Decls);
  { a class's own name in a signature needs a forward declaration, unless the block has one (--own-unit: such a member
    was left out as names-source-type) }
  var Forward_:= '';
  if FOpts.OwnUnit = '' then
  begin
    var Before:= Copy(FSource.Masked, 1, FSource.OffsetOf(FClasses[First].StartLine, 1) - 1);
    for var C in FClasses do
      if TRegEx.IsMatch(Body, NamePattern('\b' + TRegEx.Escape(C.Name) + '\b'), [roIgnoreCase]) and
         not TRegEx.IsMatch(Before, NamePattern('\b' + TRegEx.Escape(C.Name) + '\s*=\s*class\s*;'), [roIgnoreCase]) then
      begin
        Forward_:= Forward_ + Pad + C.Name + ' = class;' + Eol;
        FPlan.NeedsForward:= True;
      end;
    if Forward_ <> '' then Forward_:= Forward_ + Eol;
  end;
  var Summary:= if Multi then 'The members ' + String.Join(', ', Names) + ' have in common' else 'The members of ' + FClass.Name + ' the project uses';
  FPlan.Text:= Forward_ +
    Pad + '/// <summary>' + Summary + ' (drag-lint extract-interface).</summary>' + Eol +
    Pad + FPlan.IfaceName + ' = interface' + Eol +
    Inner + '[''' + FPlan.Guid + ''']' + Eol +
    Body +
    Pad + 'end;' + Eol + Eol;
  if FOpts.OwnUnit <> '' then
  begin
    PlaceOwnUnit(Eol);
    Exit;
  end;
  { in front of the class AND its doc comment or attributes }
  UseClass(First);
  var InsertLine:= FClass.StartLine;
  while InsertLine > 1 do
  begin
    var Prev:= Trim(Copy(FSource.Text, FSource.OffsetOf(InsertLine - 1, 1), FSource.LineEnd(InsertLine - 1) - FSource.OffsetOf(InsertLine - 1, 1)));
    if StartsStr('//', Prev) or StartsStr('{', Prev) or StartsStr('(*', Prev) or (StartsStr('[', Prev) and EndsStr(']', Prev)) then Dec(InsertLine)
    else Break;
  end;
  PlaceSameUnit(InsertLine);
end;

// The interface in front of line pInsertLine, every class's heritage edited; one text, applied from the last offset back.
procedure TIfacePlanner.PlaceSameUnit(const pInsertLine: Integer);
begin
  var Ats: TArray<Integer>:= [FSource.OffsetOf(pInsertLine, 1)];
  var Removes: TArray<Integer>:= [0];
  var Inserts: TArray<string>:= [FPlan.Text];
  for var I:= 0 to High(FClasses) do
  begin
    UseClass(I);
    var Offset, Remove: Integer;
    var Ins, Before, After: string;
    if not HeritageEdit(Offset, Remove, Ins, Before, After) then
    begin
      Refuse('type-on-same-line', (if Multi then FClass.QName + ': ' else '') + 'the class''s declaration line is not of the form `TFoo = class(...)`');
      Exit;
    end;
    var H:= Default(THeritageChange);
    H.ClassQName:= FClass.QName;
    H.Path      := FClass.Path;
    H.Before    := Before;
    H.After     := After;
    FPlan.Heritages:= FPlan.Heritages + [H];
    Ats:= Ats + [Offset];
    Removes:= Removes + [Remove];
    Inserts:= Inserts + [Ins];
  end;
  UseClass(0);
  FPlan.HeritageBefore:= FPlan.Heritages[0].Before;
  FPlan.HeritageAfter := FPlan.Heritages[0].After;
  var Text:= FSource.Text;
  var Applied: TArray<Boolean>;
  SetLength(Applied, Length(Ats));
  for var N:= 1 to Length(Ats) do
  begin
    var K:= -1;
    for var J:= 0 to High(Ats) do
      if not Applied[J] and ((K < 0) or (Ats[J] > Ats[K])) then K:= J;
    Applied[K]:= True;
    Text:= Copy(Text, 1, Ats[K] - 1) + Inserts[K] + Copy(Text, Ats[K] + Removes[K], MaxInt);
  end;
  FPlan.NewText:= Text;
  FPlan.Enc:= FSource.Enc;
end;

// --own-unit: the new unit, each source unit's heritages and uses entry, and the .dpr / .dproj registration.
procedure TIfacePlanner.PlaceOwnUnit(const pEol: string);  // dl:ok too-many-exit-points@f68b -- one guard per named refusal (type-on-same-line, own-unit-no-uses-place, own-unit-project-shape): the exits are the contract
begin
  var Iface:= TMaskedSource.CreateFromText(FPlan.Text);
  try
    var CopiedFor: string;
    FPlan.OwnUnitUses:= OwnUnitUses(Iface.Masked, CopiedFor);
    FPlan.UsesCopiedFor:= CopiedFor;
  finally
    Iface.Free;
  end;
  FPlan.OwnUnit:= FOpts.OwnUnit;
  FPlan.OwnUnitPath:= TPath.Combine(ExtractFilePath(FClasses[0].Path), FOpts.OwnUnit + '.pas');
  FPlan.OwnUnitText:= OwnUnitText(FOpts.OwnUnit, FPlan.OwnUnitUses, FPlan.Text, pEol);
  var Hs: TArray<THeritageChange>;
  SetLength(Hs, Length(FClasses));
  var Paths: TArray<string>:= nil;
  for var C in FClasses do
    if not MatchText(C.Path, Paths) then Paths:= Paths + [C.Path];
  for var P in Paths do
  begin
    { the classes of this unit, the last one first: each heritage edit keeps the lines above it where they were }
    var Idx: TArray<Integer>:= nil;
    for var I:= 0 to High(FClasses) do
      if SameText(FClasses[I].Path, P) then Idx:= Idx + [I];
    for var A:= 0 to High(Idx) - 1 do
      for var B:= A + 1 to High(Idx) do
        if FClasses[Idx[B]].StartLine > FClasses[Idx[A]].StartLine then
        begin
          var T:= Idx[A];
          Idx[A]:= Idx[B];
          Idx[B]:= T;
        end;
    UseClass(Idx[0]);
    var Eol:= EolOf(FSource.Text);
    var Cur:= FSource.Text;
    var Enc:= FSource.Enc;
    var Edits: TArray<TRetypeEdit>:= nil;
    var TopLine:= FClass.StartLine;
    for var I in Idx do
    begin
      UseClass(I);
      var Offset, Remove: Integer;
      var Ins, Before, After: string;
      if not HeritageEdit(Offset, Remove, Ins, Before, After) then
      begin
        Refuse('type-on-same-line', (if Multi then FClass.QName + ': ' else '') + 'the class''s declaration line is not of the form `TFoo = class(...)`');
        Exit;
      end;
      Hs[I].ClassQName:= FClass.QName;
      Hs[I].Path      := FClass.Path;
      Hs[I].Before    := Before;
      Hs[I].After     := After;
      var Next:= Copy(Cur, 1, Offset - 1) + Ins + Copy(Cur, Offset + Remove, MaxInt);
      Edits:= [EditOf(ChangeOf(Cur, Next, Eol))] + Edits;
      Cur:= Next;
      TopLine:= FClass.StartLine;
    end;
    { the uses entry sits above every class of the unit: its line is the same before and after the heritage edits }
    var WithUses: string;
    if not AddToSectionUses(Cur, Eol, TopLine, FOpts.OwnUnit, WithUses) then
    begin
      Refuse('own-unit-no-uses-place', Format('%s has no uses clause to take %s', [ExtractFileName(P), FOpts.OwnUnit]));
      Exit;
    end;
    var F:= Default(TPlanFile);
    F.Path := P;
    F.Text := WithUses;
    F.Enc  := Enc;
    F.What := 'edit';
    F.Edits:= [EditOf(ChangeOf(Cur, WithUses, Eol))] + Edits;
    FPlan.Files:= FPlan.Files + [F];
  end;
  UseClass(0);
  FPlan.Heritages:= Hs;
  FPlan.HeritageBefore:= Hs[0].Before;
  FPlan.HeritageAfter := Hs[0].After;
  var NewFile:= Default(TPlanFile);
  NewFile.Path := FPlan.OwnUnitPath;
  NewFile.Text := FPlan.OwnUnitText;
  NewFile.Enc  := FSource.Enc;
  NewFile.What := 'new';
  NewFile.IsNew:= True;
  FPlan.Files:= FPlan.Files + [NewFile];
  if FOpts.Project = '' then
  begin
    FPlan.ProjectNote:= 'no --project: the .dpr and .dproj are not planned; register the new unit by hand';
    Exit;
  end;
  var Proj:= ExpandFileName(FOpts.Project);
  var Main:= MainSourceOf(Proj);
  var Dpr:= TMaskedSource.Create(Main);
  FOwned.Add(Dpr);
  var NewDpr: string;
  if not AddToDprUses(Dpr.Text, FOpts.OwnUnit, ExtractRelativePath(ExtractFilePath(Main), FPlan.OwnUnitPath), EolOf(Dpr.Text), NewDpr) then
  begin
    Refuse('own-unit-project-shape', Format('%s has no uses clause to register %s in', [ExtractFileName(Main), FOpts.OwnUnit]));
    Exit;
  end;
  var DprFile:= Default(TPlanFile);
  DprFile.Path := Main;
  DprFile.Text := NewDpr;
  DprFile.Enc  := Dpr.Enc;
  DprFile.What := 'edit';
  DprFile.Edits:= [EditOf(ChangeOf(Dpr.Text, NewDpr, EolOf(Dpr.Text)))];
  if NewDpr <> Dpr.Text then FPlan.Files:= FPlan.Files + [DprFile];
  if not SameText(ExtractFileExt(Proj), '.dproj') then Exit;
  var DprojEnc: TEncoding;
  var Dproj:= DecodeSource(TSourceFile.ReadAllBytes(Proj), DprojEnc, Proj);
  var NewDproj: string;
  if not AddDprojReference(Dproj, ExtractRelativePath(ExtractFilePath(Proj), FPlan.OwnUnitPath), EolOf(Dproj), NewDproj) then
  begin
    Refuse('own-unit-project-shape', Format('%s has neither a DCCReference nor </Project>', [ExtractFileName(Proj)]));
    Exit;
  end;
  var DprojFile:= Default(TPlanFile);
  DprojFile.Path := Proj;
  DprojFile.Text := NewDproj;
  DprojFile.Enc  := DprojEnc;
  DprojFile.What := 'edit';
  DprojFile.Edits:= [EditOf(ChangeOf(Dproj, NewDproj, EolOf(Dproj)))];
  if NewDproj <> Dproj then FPlan.Files:= FPlan.Files + [DprojFile];
end;

// The left-out kind of one member, '' when it fits an interface; pDecl its interface text (a property's declaration),
// pAccessors a property's accessor methods. The checks in the documented order; --own-unit adds names-source-type.
function TIfacePlanner.Shape(const pM: TMemberRow; out pReason, pDecl: string; out pAccessors: TArray<TMemberRow>): string;
begin
  Result:= '';
  pReason:= '';
  pDecl:= '';
  pAccessors:= nil;
  if pM.Kind = 'field' then
  begin
    Result:= 'field';
    pReason:= 'an interface has no fields';
  end
  else if not MatchText(pM.Kind, ['method', 'property', 'function', 'procedure', 'constructor', 'destructor']) then
  begin
    Result:= 'class-scope-name';
    pReason:= 'a nested type or constant cannot join an interface';
  end
  else if not IsPublicMember(pM) then
  begin
    Result:= 'not-public';
    pReason:= 'it would widen the member''s visibility';
  end
  else if pM.IsClassMethod or TRegEx.IsMatch(Slice(pM), NamePattern('^(class|constructor|destructor|operator)\b'), [roIgnoreCase]) then
  begin
    Result:= 'class-member';
    pReason:= 'class methods, constructors and destructors do not go in an interface';
  end
  else if pM.GenericParams <> '' then
  begin
    Result:= 'generic-method';
    pReason:= 'an interface method cannot have type parameters';
  end
  else if NamesClassScope(pM) then
  begin
    Result:= 'class-scope-name';
    pReason:= 'the declaration names something declared inside the class, out of scope in front of it';
  end
  else if pM.Kind = 'property' then
  begin
    var Kind: string;
    if not PropertyFits(pM, Kind, pReason, pAccessors, pDecl) then Result:= Kind;
  end
  else pDecl:= MethodText(pM);
  if (Result <> '') or (FOpts.OwnUnit = '') then Exit;
  var Texts: TArray<string>:= [pDecl];
  for var Acc in pAccessors do Texts:= Texts + [MethodText(Acc)];
  for var T in Texts do
  begin
    var Name: string;
    if NamesSourceType(T, Name) then
    begin
      Result:= 'names-source-type';
      pReason:= Format('the declaration names %s, declared in %s: the new unit cannot use that unit back', [Name, FSourceNames[LowerCase(Leaf(Name))]]);
      Exit;
    end;
  end;
end;

// Several classes: the members every class declares publicly with the same declaration; the text is the first class's.
procedure TIfacePlanner.ChooseCommon;  // dl:ok cyclomatic-complexity@636b -- one pass over the names, one branch per left-out kind in the documented order
begin
  var NoUse:= Default(TUseCount);
  var Asked: TArray<string>:= nil;
  if FOpts.Members <> '' then
    for var P in FOpts.Members.Split([',']) do
      if Trim(P) <> '' then Asked:= Asked + [Trim(P)];
  { every name some class declares, the first class's order first }
  var Names: TArray<string>:= nil;
  for var I:= 0 to High(FClasses) do
    for var M in FMembersOf[I] do
      if not MatchText(M.Name, Names) then Names:= Names + [M.Name];
  for var P in Asked do
    if not MatchText(P, Names) then LeaveOut(P, 'no-such-member', 'no class of the list declares a member of that name', NoUse);
  var InGoes: TArray<TMemberRow>:= nil;
  var Props: TArray<string>:= nil;
  var AddMethod:= procedure(const pM: TMemberRow)
    begin
      for var G in InGoes do
        if G.Id = pM.Id then Exit;
      InGoes:= InGoes + [pM];
    end;
  for var N in Names do
  begin
    if (Length(Asked) > 0) and not MatchText(N, Asked) then Continue;
    { a name not asked for is reported only when some class declares it publicly }
    var Lacking:= '';
    var Public_:= False;
    for var I:= 0 to High(FClasses) do
    begin
      var Has:= False;
      for var M in FMembersOf[I] do
        if SameText(M.Name, N) then
        begin
          Has:= True;
          Public_:= Public_ or IsPublicMember(M);
        end;
      if not Has and (Lacking = '') then Lacking:= FClasses[I].Name;
    end;
    if (Length(Asked) = 0) and not Public_ then Continue;
    if Lacking <> '' then
    begin
      LeaveOut(N, 'not-common', Format('%s declares no member of that name', [Lacking]), NoUse);
      Continue;
    end;
    { each class's declarations of the name, an overload set or a property with its accessors, as one sorted key }
    var Bad:= False;
    var Keys: TArray<string>:= nil;
    for var I:= 0 to High(FClasses) do
    begin
      UseClass(I);
      var Parts: TArray<string>:= nil;
      for var M in FMembers do
        if SameText(M.Name, N) and not Bad then
        begin
          var Reason, Decl: string;
          var Accessors: TArray<TMemberRow>;
          var Kind:= Shape(M, Reason, Decl, Accessors);
          if Kind <> '' then
          begin
            LeaveOut(N, Kind, FClass.Name + ': ' + Reason, NoUse);
            Bad:= True;
          end
          else
          begin
            Parts:= Parts + [DeclKey(Decl)];
            for var Acc in Accessors do Parts:= Parts + [DeclKey(MethodText(Acc))];
          end;
        end;
      if Bad then Break;
      TArray.Sort<string>(Parts);
      Keys:= Keys + [String.Join('|', Parts)];
    end;
    if Bad then Continue;
    var Differs:= '';
    for var I:= 1 to High(Keys) do  // dl:ok index-possibly-out-of-range@47f2 -- Keys holds one key per class of FClasses, in its order
      if (Differs = '') and (Keys[I] <> Keys[0]) then Differs:= FClasses[I].Name;
    if Differs <> '' then
    begin
      LeaveOut(N, 'signature-mismatch', Format('%s and %s declare it differently', [FClasses[0].Name, Differs]), NoUse);
      Continue;
    end;
    UseClass(0);
    var PM:= Default(TPlannedMember);
    PM.Name:= N;
    for var M in FMembers do
      if SameText(M.Name, N) then
      begin
        if PM.Kind = '' then PM.Kind:= M.Kind;
        var Reason, Decl: string;
        var Accessors: TArray<TMemberRow>;
        Shape(M, Reason, Decl, Accessors);
        if M.Kind = 'property' then
        begin
          for var Acc in Accessors do AddMethod(Acc);
          Props:= Props + [Decl];
        end
        else AddMethod(M);
      end;
    FPlan.Members:= FPlan.Members + [PM];
  end;
  UseClass(0);
  if Length(InGoes) + Length(Props) = 0 then
  begin
    Refuse('no-common-members', if Length(Asked) = 0 then 'the classes declare no public member alike' else 'every member asked for was left out');
    Exit;
  end;
  Build(InGoes, Props);
end;

// --own-unit refusals: own-unit-exists, own-unit-package, own-unit-project-shape. True when refused.
function TIfacePlanner.RefuseOwnUnit: Boolean;
begin
  Result:= True;
  var Path:= TPath.Combine(ExtractFilePath(FClasses[0].Path), FOpts.OwnUnit + '.pas');
  var Taken:= TFile.Exists(Path);
  if not Taken then
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= FConn;
      Q.SQL.Text:= 'SELECT 1 FROM symbols WHERE kind = ''unit'' AND name = :n COLLATE NOCASE LIMIT 1';
      Q.ParamByName('n').AsWideString:= FOpts.OwnUnit;
      Q.Open;
      Taken:= not Q.Eof;
    finally
      Q.Free;
    end;
  end;
  if Taken then
  begin
    Refuse('own-unit-exists', Format('%s exists (the file %s or a unit of that name in the index): pick another name', [FOpts.OwnUnit, Path]));
    Exit;
  end;
  if FOpts.Project = '' then Exit(False);
  var Main:= MainSourceOf(ExpandFileName(FOpts.Project));
  if SameText(ExtractFileExt(Main), '.dpk') then
  begin
    Refuse('own-unit-package', 'a package lists its units under contains, not uses: --own-unit does not edit packages');
    Exit;
  end;
  if (Main = '') or not TFile.Exists(Main) then
  begin
    Refuse('own-unit-project-shape', 'the project names no main source (.dpr) to register the new unit in');
    Exit;
  end;
  for var C in FClasses do
    if SameText(ExpandFileName(C.Path), Main) then
    begin
      Refuse('own-unit-project-shape', Format('%s is declared in the program file itself: move it to a unit first', [C.QName]));
      Exit;
    end;
  Result:= False;
end;

// --own-unit: the unit-level types, constants and enum values of every source unit (a declaration naming one is left out).
procedure TIfacePlanner.LoadSourceNames;
begin
  FSourceNames.Clear;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT s.name FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.file_id = :f AND ' +
      '((s.kind IN (' + CNamedKinds + ') AND p.kind IN (''unit'', ''program'')) OR s.kind = ''enum_value'')';
    var FileParam:= Q.ParamByName('f');
    var Done: TArray<Int64>:= nil;
    for var C in FClasses do
    begin
      var Seen:= False;
      for var D in Done do Seen:= Seen or (D = C.FileId);
      if Seen then Continue;
      Done:= Done + [C.FileId];
      var UnitName:= ChangeFileExt(ExtractFileName(C.Path), '');
      Q.Close;
      FileParam.AsLargeInt:= C.FileId;
      Q.Open;  // dl:ok query-in-loop@225d -- one query per distinct source unit, one or a few
      while not Q.Eof do
      begin
        FSourceNames.AddOrSetValue(LowerCase(Q.Fields[0].AsString), UnitName);
        Q.Next;
      end;
    end;
  finally
    Q.Free;
  end;
end;

// True, pName the name, when declaration text names a type or constant of a source unit in a type position.
function TIfacePlanner.NamesSourceType(const pText: string; out pName: string): Boolean;
begin
  Result:= False;
  pName:= '';
  var Src:= TMaskedSource.CreateFromText(pText);
  try
    for var N in TypePositionNames(Src.Masked) do
    begin
      var Dot:= LastDelimiter('.', N);
      var Qual:= if Dot > 0 then Copy(N, 1, Dot - 1) else '';
      var UnitName: string;
      if FSourceNames.TryGetValue(LowerCase(Leaf(N)), UnitName) and ((Qual = '') or SameText(Qual, UnitName)) then
      begin
        pName:= N;
        Exit(True);
      end;
    end;
  finally
    Src.Free;
  end;
end;

// The units that declare a unit-level type or constant of that name, in the project index and the library indexes.
function TIfacePlanner.UnitsDeclaring(const pName: string): TArray<string>;
begin
  Result:= nil;
  for var C in [FConn] + FLibs do
  begin
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.SQL.Text:= 'SELECT DISTINCT p.name FROM symbols s JOIN symbols p ON p.id = s.parent_id ' +
        'WHERE s.name = :n COLLATE NOCASE AND p.kind = ''unit'' AND s.kind IN (' + CNamedKinds + ')';
      Q.ParamByName('n').AsWideString:= pName;
      Q.Open;
      while not Q.Eof do
      begin
        if not MatchText(Q.Fields[0].AsString, Result) then Result:= Result + [Q.Fields[0].AsString];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  end;
end;

// The new unit's uses: per type-position name of the interface, the unit the indexes name for it that a source unit
// uses (System: none). One name no index resolves copies the source units' interface uses whole; pCopiedFor names it.
function TIfacePlanner.OwnUnitUses(const pBody: string; out pCopiedFor: string): TArray<string>;
begin
  Result:= nil;
  pCopiedFor:= '';
  var SourceUnits: TArray<string>:= nil;
  var AllUses: TArray<string>:= nil;
  for var C in FClasses do SourceUnits:= SourceUnits + [ChangeFileExt(ExtractFileName(C.Path), '')];
  for var S in FSrcOf do
    for var U in AllUsesUnits(S.Masked) do
      if not MatchText(U, AllUses) then AllUses:= AllUses + [U];
  for var N in TypePositionNames(pBody) do
  begin
    var Dot:= LastDelimiter('.', N);
    if Dot > 0 then
    begin
      var Qual:= Copy(N, 1, Dot - 1);
      if not SameText(Qual, 'System') and not MatchText(Qual, Result) then Result:= Result + [Qual];
      Continue;
    end;
    if MatchText(N, CSystemNames) or SameText(N, FPlan.IfaceName) then Continue;
    var Hit:= '';
    for var U in UnitsDeclaring(N) do  // dl:ok query-in-loop@4129 -- one lookup per type name of the interface's signatures, a handful
      if SameText(U, 'System') then Hit:= 'System'
      else if (Hit = '') and MatchText(U, AllUses) then Hit:= U;
    if Hit = '' then
    begin
      pCopiedFor:= N;
      Result:= nil;
      for var S in FSrcOf do
        for var U in InterfaceUsesUnits(S.Masked) do
          if not MatchText(U, Result) and not MatchText(U, SourceUnits) then Result:= Result + [U];
      Exit;
    end;
    if not SameText(Hit, 'System') and not MatchText(Hit, Result) then Result:= Result + [Hit];
  end;
end;

// The project's main source: a .dproj's <MainSource>, or the .dpr / .dpk given as the project; '' when there is none.
class function TIfacePlanner.MainSourceOf(const pProject: string): string;
begin
  Result:= '';
  if not TFile.Exists(pProject) then Exit;
  if not SameText(ExtractFileExt(pProject), '.dproj') then Exit(pProject);
  var M:= TRegEx.Match(TSourceFile.ReadAllText(pProject), NamePattern('<MainSource>\s*([^<]*?\.\w+)\s*</MainSource>'), [roIgnoreCase]);
  if M.Success then Result:= ExpandFileName(TPath.Combine(ExtractFilePath(pProject), M.Groups[1].Value));
end;

// False, pKind / pReason the left-out kind and its words, when the property cannot join an interface.
function TIfacePlanner.PropertyFits(const pM: TMemberRow; out pKind, pReason: string; out pAccessors: TArray<TMemberRow>; out pDecl: string): Boolean;
begin
  Result:= False;
  pKind:= '';
  pReason:= '';
  pAccessors:= nil;
  pDecl:= '';
  var A:= FSource.OffsetOf(pM.StartLine, pM.StartCol);
  var B:= FSource.OffsetOf(pM.EndLine, pM.EndCol);
  var H:= HeaderEnd(A, B);
  var Masked:= Copy(FSource.Masked, A, B - A);
  if TRegEx.IsMatch(Masked, NamePattern('\b(index|stored|nodefault|implements|dispid|readonly|writeonly)\b'), [roIgnoreCase]) or
     TRegEx.IsMatch(Copy(FSource.Masked, A, H - A), NamePattern('\bdefault\b'), [roIgnoreCase]) then
  begin
    pKind:= 'property-specifier';
    pReason:= 'an interface property takes only read and write';
    Exit;
  end;
  var Bad:= not TRegEx.IsMatch(Masked, NamePattern('\b(read|write)\b'), [roIgnoreCase]);
  for var Am in TRegEx.Matches(Masked, NamePattern('\b(read|write)\s+([\w.]+)'), [roIgnoreCase]) do
  begin
    var Found:= False;
    for var Acc in FMembers do
      if SameText(Acc.Name, Am.Groups[2].Value) and (Acc.Kind <> 'field') and (Acc.Kind <> 'property') then
      begin
        Bad:= Bad or NamesClassScope(Acc) or Acc.IsClassMethod;
        pAccessors:= pAccessors + [Acc];
        Found:= True;
      end;
    Bad:= Bad or not Found;
  end;
  if Bad then
  begin
    pKind:= 'field-backed-property';
    pReason:= 'an interface property needs method accessors declared by this class';
    Exit;
  end;
  pDecl:= Copy(FSource.Text, A, H - A + 1);
  if TRegEx.IsMatch(Copy(FSource.Masked, H + 1, B - H - 1), NamePattern('\bdefault\b'), [roIgnoreCase]) then pDecl:= pDecl + ' default;';
  Result:= True;
end;

procedure TIfacePlanner.Choose(const pUsed: TDictionary<string, TUseCount>);
begin
  var Asked: TArray<string>:= nil;
  var NoUse:= Default(TUseCount);
  if FOpts.Members <> '' then
  begin
    for var P in FOpts.Members.Split([',']) do
      if Trim(P) <> '' then Asked:= Asked + [Trim(P)];
    for var P in Asked do
    begin
      var Known:= False;
      for var M in FMembers do Known:= Known or SameText(M.Name, P);
      if not Known then LeaveOut(P, 'no-such-member', 'the class declares no member of that name', NoUse);
    end;
  end
  else
    for var M in FMembers do
      if pUsed.ContainsKey(LowerCase(M.Name)) and not MatchText(M.Name, Asked) then Asked:= Asked + [M.Name];
  var InGoes: TArray<TMemberRow>:= nil;
  var Props: TArray<string>:= nil;
  var Added:= TDictionary<Int64, Boolean>.Create;
  try
    var AddMethod:= procedure(const pM: TMemberRow)
      begin
        if Added.ContainsKey(pM.Id) then Exit;
        Added.Add(pM.Id, True);
        InGoes:= InGoes + [pM];
      end;
    var Done:= TDictionary<string, Boolean>.Create;
    try
      for var M in FMembers do
      begin
        if not MatchText(M.Name, Asked) then Continue;
        var Use:= Default(TUseCount);
        pUsed.TryGetValue(LowerCase(M.Name), Use);
        var PM:= Default(TPlannedMember);
        PM.Name:= M.Name;
        PM.Kind:= M.Kind;
        PM.Uses_:= Use.Count;
        PM.FirstUse:= Use.First;
        var Reason, Decl: string;
        var Accessors: TArray<TMemberRow>;
        var Kind:= Shape(M, Reason, Decl, Accessors);
        if Kind <> '' then LeaveOut(M.Name, Kind, Reason, Use)
        else if M.Kind = 'property' then
        begin
          for var Acc in Accessors do AddMethod(Acc);
          Props:= Props + [Decl];
          FPlan.Members:= FPlan.Members + [PM];
        end
        else
        begin
          AddMethod(M);
          if not Done.ContainsKey(LowerCase(M.Name)) then FPlan.Members:= FPlan.Members + [PM];
          Done.AddOrSetValue(LowerCase(M.Name), True);
        end;
      end;
    finally
      Done.Free;
    end;
  finally
    Added.Free;
  end;
  if Length(InGoes) + Length(Props) = 0 then
  begin
    Refuse('no-used-members', if Length(Asked) = 0 then 'no reference from outside the class reaches a member; --members names them' else 'every member asked for was left out');
    Exit;
  end;
  Build(InGoes, Props);
end;

// The offset of the first `;` outside parentheses and brackets of pMasked in [pFrom, pTo); 0 when there is none.
function MaskedHeaderEnd(const pMasked: string; pFrom, pTo: Integer): Integer;
begin
  Result:= 0;
  var Depth:= 0;
  for var I:= pFrom to pTo - 1 do
    case pMasked[I] of
      '(', '[': Inc(Depth);
      ')', ']': Dec(Depth);
      ';': if Depth = 0 then Exit(I);
    end;
end;

// How often `pParam: <pType>` (the type optionally unit-qualified) stands in pMasked[pFrom, pTo); pAt / pLen span the
// type text of the last one.
function ParamTypeSpan(const pMasked: string; pFrom, pTo: Integer; const pParam, pType: string; out pAt, pLen: Integer): Integer;
begin
  Result:= 0;
  pAt:= 0;
  pLen:= 0;
  if pTo <= pFrom then Exit;
  for var M in TNameRegEx.Matches(Copy(pMasked, pFrom, pTo - pFrom),
    NamePattern('\b' + TRegEx.Escape(pParam) + '\s*:\s*((?:\w+\s*\.\s*)*' + TRegEx.Escape(pType) + ')\b'), [roIgnoreCase]) do
  begin
    Inc(Result);
    pAt:= pFrom + M.Groups[1].Index - 1;
    pLen:= M.Groups[1].Length;
  end;
end;

// The class of that name in the project index, else in a library index; pConn is the index it came from.
function TIfacePlanner.ResolveClass(const pName: string; out pRow: TClassRow; out pConn: TFDConnection): Boolean;
begin
  pRow:= Default(TClassRow);
  pConn:= nil;
  for var C in [FConn] + FLibs do
  begin
    var Found:= Rows(C, 's.name = :n COLLATE NOCASE', pName);
    if Length(Found) > 0 then
    begin
      pRow:= Found[0];
      pConn:= C;
      Exit(True);
    end;
  end;
  Result:= False;
end;

// pDeclares: the class declares _AddRef itself. True when that _AddRef's body is `Result:= -1` and nothing else.
class function TIfacePlanner.QuietAddRef(pConn: TFDConnection; const pRow: TClassRow; out pDeclares: Boolean): Boolean;
begin
  Result:= False;
  pDeclares:= False;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT COALESCE(s.impl_start_line, 0) AS a, COALESCE(s.impl_end_line, 0) AS b, f.path FROM symbols s ' +
      'JOIN files f ON f.id = s.file_id WHERE s.parent_id = :p AND s.name = ''_AddRef'' COLLATE NOCASE';
    Q.ParamByName('p').AsLargeInt:= pRow.Id;
    Q.Open;
    if Q.Eof then Exit;
    pDeclares:= True;
    var A:= Q.FieldByName('a').AsInteger;
    var B:= Q.FieldByName('b').AsInteger;
    var Path:= Q.FieldByName('path').AsString;
    if (A = 0) or (B < A) or not TFile.Exists(Path) then Exit;
    var Src:= TMaskedSource.Create(Path);
    try
      var From:= Src.OffsetOf(A, 1);
      var Upto:= Src.LineEnd(B);
      var H:= MaskedHeaderEnd(Src.Masked, From, Upto);
      if H > 0 then
        Result:= TNameRegEx.IsMatch(Copy(Src.Masked, H + 1, Upto - H - 1),
          NamePattern('^\s*(\w+\s*;\s*)*begin\s+Result\s*:=\s*-1\s*;?\s*end\s*;\s*$'), [roIgnoreCase]);
    finally
      Src.Free;
    end;
  finally
    Q.Free;
  end;
end;

// '' when the class's IInterface never counts references (pWhy says why); else the refusal's kind, pWhy its reason.
function TIfacePlanner.LifetimeVerdict(out pWhy: string): string;  // dl:ok too-many-exit-points@e894 -- REVIEWED 2026-11-14: one exit per verdict, met in chain order: the exits are the contract
begin
  var Row:= FClass;
  var Conn:= FConn;
  for var Depth:= 0 to CMaxChain do
  begin
    var Declares: Boolean;
    var Quiet:= QuietAddRef(Conn, Row, Declares);
    if Declares then
    begin
      if Quiet then
      begin
        pWhy:= Row.Name + '._AddRef returns -1: no interface reference frees the instance';
        Exit('');
      end;
      pWhy:= Row.Name + ' declares an _AddRef whose body is not `Result:= -1`: nothing proves an interface temporary leaves the instance alive';
      Exit('lifetime-unknown');
    end;
    var Entries:= HeritageList(Row.Heritage);
    if (Length(Entries) = 0) or SameText(Entries[0], 'TObject') then
    begin
      pWhy:= 'no class of the chain implements IInterface: extract the interface first (--reparent-interfaced=norefcount), re-index';
      Exit('no-iinterface');
    end;
    if MatchText(Entries[0], CNoRefCount) then
    begin
      pWhy:= Entries[0] + ' does not count references' + (if SameText(Entries[0], 'TComponent') then ' (while the component has no VCLComObject)' else '');
      Exit('');
    end;
    if MatchText(Entries[0], CRefCounted) then
    begin
      pWhy:= Entries[0] + ' counts references: the interface temporary made from a caller''s object reference would free that ' +
        'caller''s instance at count 0, and no build shows it; reparent to TSingletonImplementation or TNoRefCountObject first';
      Exit('lifetime-refcounted');
    end;
    if not ResolveClass(Entries[0], Row, Conn) then
    begin
      pWhy:= Entries[0] + ' is in no index given: --library-db / --platform name the platform library';
      Exit('unresolved-ancestor');
    end;
  end;
  pWhy:= Format('the chain is deeper than %d classes', [CMaxChain]);
  Result:= 'unresolved-ancestor';
end;

// The interface to retype to: --name, else the default name, else the one project interface the chain lists.
function TIfacePlanner.PickInterface(out pIfaceId: Int64; out pKind, pReason: string): string;
begin
  Result:= '';
  pIfaceId:= 0;
  pKind:= '';
  pReason:= '';
  var Names: TArray<string>:= nil;
  var Ids: TArray<Int64>:= nil;
  var Row:= FClass;
  var Conn:= FConn;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT id FROM symbols WHERE kind = ''interface'' AND name = :n COLLATE NOCASE';
    for var Depth:= 0 to CMaxChain do
    begin
      var Entries:= HeritageList(Row.Heritage);
      for var E in Entries do
      begin
        if MatchText(E, ['IInterface', 'IUnknown']) or MatchText(E, Names) then Continue;
        Q.Close;
        Q.ParamByName('n').AsWideString:= E;
        Q.Open;
        if not Q.Eof then
        begin
          Names:= Names + [E];
          Ids:= Ids + [Q.Fields[0].AsLargeInt];
        end;
      end;
      if (Length(Entries) = 0) or not ResolveClass(Entries[0], Row, Conn) then Break;
    end;
  finally
    Q.Free;
  end;
  var Want:= FOpts.IfaceName;
  if Want = '' then Want:= 'I' + (if StartsText('T', FClass.Name) then Copy(FClass.Name, 2, MaxInt) else FClass.Name);
  for var I:= 0 to High(Names) do
    if SameText(Names[I], Want) then
    begin
      pIfaceId:= Ids[I];
      Exit(Names[I]);
    end;
  if FOpts.IfaceName <> '' then
  begin
    pKind:= 'not-implemented';
    pReason:= Format('neither %s nor an ancestor lists %s', [FClass.Name, FOpts.IfaceName]);
  end
  else if Length(Names) = 1 then
  begin
    pIfaceId:= Ids[0];
    Result:= Names[0];
  end
  else if Length(Names) = 0 then
  begin
    pKind:= 'not-implemented';
    pReason:= Format('%s lists no interface declared in the project: run extract-interface on it first, then re-index', [FClass.Name]);
  end
  else
  begin
    pKind:= 'interface-ambiguous';
    pReason:= Format('the chain lists %s: pass --name', [String.Join(', ', Names)]);
  end;
end;

// The member names of an interface and of the interfaces it extends.
function TIfacePlanner.InterfaceMembers(pIfaceId: Int64): TArray<string>;
begin
  Result:= nil;
  var Id:= pIfaceId;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    for var Depth:= 0 to CMaxChain do
    begin
      Q.SQL.Text:= 'SELECT name FROM symbols WHERE parent_id = :p';
      Q.ParamByName('p').AsLargeInt:= Id;
      Q.Open;
      while not Q.Eof do
      begin
        Result:= Result + [Q.Fields[0].AsString];
        Q.Next;
      end;
      Q.Close;
      Q.SQL.Text:= 'SELECT COALESCE(heritage, '''') FROM symbols WHERE id = :p';
      Q.ParamByName('p').AsLargeInt:= Id;
      Q.Open;
      var Parents:= HeritageList(Q.Fields[0].AsString);
      Q.Close;
      if Length(Parents) = 0 then Break;
      Q.SQL.Text:= 'SELECT id FROM symbols WHERE kind = ''interface'' AND name = :n COLLATE NOCASE';
      Q.ParamByName('n').AsWideString:= Parents[0];
      Q.Open;
      if Q.Eof then Break;
      Id:= Q.Fields[0].AsLargeInt;
      Q.Close;
    end;
  finally
    Q.Free;
  end;
end;

// The class of the project chain that maps a method of the interface to another name (`procedure IFoo.Bar = Baz;`); ''.
function TIfacePlanner.MapsInterface(const pIface: string): string;
begin
  Result:= '';
  var Row:= FClass;
  var Conn:= FConn;
  for var Depth:= 0 to CMaxChain do
  begin
    if (Conn = FConn) and TFile.Exists(Row.Path) then
    begin
      var Src:= TMaskedSource.Create(Row.Path);
      try
        var A:= Src.OffsetOf(Row.StartLine, Row.StartCol);
        var B:= Src.OffsetOf(Row.EndLine, Row.EndCol);
        if TRegEx.IsMatch(Copy(Src.Masked, A, B - A), NamePattern('\b(procedure|function)\s+' + TRegEx.Escape(pIface) + '\s*\.\s*\w+\s*='), [roIgnoreCase]) then
          Exit(Row.Name);
      finally
        Src.Free;
      end;
    end;
    var Entries:= HeritageList(Row.Heritage);
    if (Length(Entries) = 0) or not ResolveClass(Entries[0], Row, Conn) then Break;
  end;
end;

// A descendant of the class that lists the interface again (its own methods then implement it); ''.
function TIfacePlanner.ReimplementedBy(const pIface: string): string;
begin
  Result:= '';
  var Kids:= Descendants;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT name, COALESCE(heritage, '''') AS h FROM symbols WHERE id = :p';
    for var Id in Kids.Keys do
    begin
      Q.Close;
      Q.ParamByName('p').AsLargeInt:= Id;
      Q.Open;
      if not Q.Eof and MatchText(pIface, HeritageList(Q.FieldByName('h').AsString)) then Exit(Q.FieldByName('name').AsString);
    end;
  finally
    Q.Free;
    Kids.Free;
  end;
end;

// 0 when every occurrence of the parameter in pSrc.Masked[pFrom, pTo) is `p.Member` with Member in pMembers, a nil test or
// Assigned(p); else the offset of the first one that is not.
class function TIfacePlanner.ForeignUse(pSrc: TMaskedSource; pFrom, pTo: Integer; const pParam: string; const pMembers: TArray<string>): Integer;
begin
  Result:= 0;
  var Body:= Copy(pSrc.Masked, pFrom, pTo - pFrom);
  for var M in TRegEx.Matches(Body, NamePattern('\b' + TRegEx.Escape(pParam) + '\b'), [roIgnoreCase]) do
  begin
    var Before:= TrimRight(Copy(Body, 1, M.Index - 1));
    var After:= Copy(Body, M.Index + M.Length, MaxInt);
    if EndsStr('.', Before) then Continue; { X.p: a member of something else }
    var Member:= TRegEx.Match(After, NamePattern('^\s*\.\s*(\w+)'));
    if Member.Success then
    begin
      if MatchText(Member.Groups[1].Value, pMembers) then Continue;
    end
    else if TRegEx.IsMatch(After, NamePattern('^\s*(=|<>)\s*nil\b'), [roIgnoreCase]) or TRegEx.IsMatch(Before, NamePattern('\bnil\s*(=|<>)$'), [roIgnoreCase]) or
      (TRegEx.IsMatch(Before, NamePattern('\bAssigned\s*\($'), [roIgnoreCase]) and TRegEx.IsMatch(After, '^\s*\)')) then Continue;  // dl:ok regex-created-in-loop@1120 -- REVIEWED 2026-12-27 TAILS300: one pass per use of one parameter in one routine
    Exit(pFrom + M.Index - 1);
  end;
end;

procedure TIfacePlanner.PlanRetype(out pError: string);  // dl:ok too-many-exit-points@a56b, cyclomatic-complexity@26b7 -- REVIEWED 2026-11-14: one guard per named refusal, in the documented order: the exits are the contract
begin
  pError:= '';
  FPlan.Retype:= True;
  var Spec:= Trim(FOpts.RetypeConsumer);
  var Dot:= LastDelimiter('.', Spec);
  if (Dot <= 1) or (Dot = Length(Spec)) then
  begin
    pError:= CVerb + ' --retype-consumer takes <Routine>.<param>, e.g. TFoo.Bar.pItem';
    Exit;
  end;
  var RoutineRef:= Copy(Spec, 1, Dot - 1);
  FPlan.Consumer:= RoutineRef;
  FPlan.Param:= Copy(Spec, Dot + 1, MaxInt);
  { the routine: by its qualified name or a dotted tail of it }
  var QNames: TArray<string>:= nil;
  var RId: Int64:= 0;
  var RDir:= '';
  var RVirt:= False;
  var RPath:= '';
  var RStartLine:= 0;
  var RStartCol:= 0;
  var REndLine:= 0;
  var REndCol:= 0;
  var RImplStart:= 0;
  var RImplEnd:= 0;
  var RSiblingOverload:= False;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT s.id, s.qualified_name, COALESCE(s.directives, '''') AS d, COALESCE(s.is_virtual, 0) AS v, s.start_line, ' +
      's.start_col, s.end_line, s.end_col, COALESCE(s.impl_start_line, 0) AS isl, COALESCE(s.impl_end_line, 0) AS iel, f.path ' +
      'FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind IN (' + CRoutineKinds + ') AND s.name = :n COLLATE NOCASE ' +
      'ORDER BY s.id';
    Q.ParamByName('n').AsWideString:= Leaf(RoutineRef);
    Q.Open;
    var QNameField:= Q.FieldByName('qualified_name');
    var DirField:= Q.FieldByName('d');
    var RIdField:= Q.FieldByName('id');
    var RVirtField:= Q.FieldByName('v');
    var RStartLineField:= Q.FieldByName('start_line');
    var RStartColField:= Q.FieldByName('start_col');
    var REndLineField:= Q.FieldByName('end_line');
    var REndColField:= Q.FieldByName('end_col');
    var RImplStartField:= Q.FieldByName('isl');
    var RImplEndField:= Q.FieldByName('iel');
    var RPathField:= Q.FieldByName('path');
    while not Q.Eof do
    begin
      var QN:= QNameField.AsString;
      if SameText(QN, RoutineRef) or EndsText('.' + RoutineRef, QN) then
      begin
        QNames:= QNames + [QN];
        if Length(QNames) = 1 then
        begin
          { the first match; with more than one the run refuses (overloaded) or fails (ambiguous) below }
          RId:= RIdField.AsLargeInt;
          RDir:= DirField.AsString;
          RVirt:= RVirtField.AsInteger <> 0;
          RStartLine:= RStartLineField.AsInteger;
          RStartCol:= RStartColField.AsInteger;
          REndLine:= REndLineField.AsInteger;
          REndCol:= REndColField.AsInteger;
          RImplStart:= RImplStartField.AsInteger;
          RImplEnd:= RImplEndField.AsInteger;
          RPath:= RPathField.AsString;
        end
        else if ContainsText(DirField.AsString, 'overload') then RSiblingOverload:= True;
      end;
      Q.Next;
    end;
    if RSiblingOverload then RDir:= RDir + ' overload';
    if Length(QNames) = 0 then
    begin
      pError:= Format('%s: the index has no routine %s', [CVerb, RoutineRef]);
      Exit;
    end;
    for var N in QNames do
      if not SameText(N, QNames[0]) then
      begin
        pError:= Format('%s: %s names more than one routine, qualify it: %s, %s', [CVerb, RoutineRef, QNames[0], N]);
        Exit;
      end;
    FPlan.Consumer:= QNames[0];
    Q.Close;
    Q.SQL.Text:= 'SELECT COALESCE(signature, '''') FROM symbols WHERE parent_id = :r AND kind = ''param'' AND name = :n COLLATE NOCASE';
    Q.ParamByName('r').AsLargeInt:= RId;
    Q.ParamByName('n').AsWideString:= FPlan.Param;
    Q.Open;
    if Q.Eof then
    begin
      pError:= Format('%s: %s has no parameter %s', [CVerb, FPlan.Consumer, FPlan.Param]);
      Exit;
    end;
    FPlan.HeritageBefore:= Q.Fields[0].AsString; { the parameter's declared type }
  finally
    Q.Free;
  end;
  FPlan.FilePath:= RPath;
  FPlan.Line:= RStartLine;
  if not SameText(Leaf(FPlan.HeritageBefore), FClass.Name) then
  begin
    Refuse('param-not-class', Format('%s is typed %s, not %s', [FPlan.Param, FPlan.HeritageBefore, FClass.Name]));
    Exit;
  end;
  if not MatchText(ExtractFileExt(RPath), ['.pas', '.dpr', '.dpk']) then
  begin
    Refuse('include-file', 'an include file compiles in every unit that includes it');
    Exit;
  end;
  if not TFile.Exists(RPath) or not IsFileCurrent(FStore, RPath) then
  begin
    Refuse('stale-file', 'the file changed since it was indexed; re-index');
    Exit;
  end;
  if (FOpts.Project <> '') and not FOwn.IsOurs(RPath) then
  begin
    Refuse('outside-roots', 'the file lies outside the project''s own roots');
    Exit;
  end;
  var Src:= TMaskedSource.Create(RPath);
  try
    var DeclFrom:= Src.OffsetOf(RStartLine, RStartCol);
    var DeclTo:= Src.OffsetOf(REndLine, REndCol);
    var DeclHead:= MaskedHeaderEnd(Src.Masked, DeclFrom, DeclTo);
    if DeclHead = 0 then DeclHead:= DeclTo;
    var Head:= Copy(Src.Masked, DeclFrom, DeclHead - DeclFrom);
    var PEsc:= TNameRegEx.Escape(FPlan.Param);
    if TRegEx.IsMatch(Head, NamePattern('\b(var|out)\s+(\w+\s*,\s*)*' + PEsc + '\b'), [roIgnoreCase]) then
    begin
      Refuse('var-param', 'a var or out parameter needs each caller''s variable to be of the interface type');
      Exit;
    end;
    if TRegEx.IsMatch(Head, NamePattern('(,\s*' + PEsc + '\s*[:,])|(\b' + PEsc + '\s*,)'), [roIgnoreCase]) then
    begin
      Refuse('param-group', Format('%s shares its type with another parameter; give it a declaration of its own first', [FPlan.Param]));
      Exit;
    end;
    if RVirt or TRegEx.IsMatch(RDir, NamePattern('\b(virtual|dynamic|override|abstract|message)\b'), [roIgnoreCase]) then
    begin
      Refuse('virtual-method', 'an override and its base keep one signature: retype them together by hand');
      Exit;
    end;
    if (Length(QNames) > 1) or ContainsText(RDir, 'overload') then
    begin
      Refuse('overloaded', 'the retype could change which overload a caller''s call resolves to');
      Exit;
    end;
    if (RImplStart = 0) or (RImplEnd < RImplStart) then
    begin
      Refuse('no-body', 'the index has no body for the routine (external or forward only): nothing proves its uses');
      Exit;
    end;
    var Why: string;
    var Life:= LifetimeVerdict(Why);
    FPlan.Lifetime:= Why;
    if Life <> '' then
    begin
      Refuse(Life, Why);
      Exit;
    end;
    var IfaceId: Int64;
    var Kind, Reason: string;
    var Iface:= PickInterface(IfaceId, Kind, Reason);
    if Iface = '' then
    begin
      Refuse(Kind, Reason);
      Exit;
    end;
    FPlan.IfaceName:= Iface;
    var Mapper:= MapsInterface(Iface);
    if Mapper <> '' then
    begin
      Refuse('method-resolution', Format('%s maps a method of %s to another name: a call through the interface would reach another method', [Mapper, Iface]));
      Exit;
    end;
    var Again:= ReimplementedBy(Iface);
    if Again <> '' then
    begin
      Refuse('reimplemented', Format('the descendant %s lists %s again: for its instances a call through the interface reaches its own methods, a call on the class does not', [Again, Iface]));
      Exit;
    end;
    var ImplFrom:= Src.OffsetOf(RImplStart, 1);
    var ImplTo:= Src.LineEnd(RImplEnd);
    var ImplHead:= MaskedHeaderEnd(Src.Masked, ImplFrom, ImplTo);
    if ImplHead = 0 then
    begin
      Refuse('header-shape', 'the implementation''s header has no end');
      Exit;
    end;
    var Taken: Integer:= FirstIncludeIn(Copy(Src.Text, ImplFrom, ImplTo - ImplFrom));
    if Taken > 0 then
    begin
      Refuse('use-not-interface', Format('line %d takes in an include file: its uses of %s are not proved', [RImplStart + Taken - 1, FPlan.Param]));
      Exit;
    end;
    var Bad:= ForeignUse(Src, ImplHead + 1, ImplTo, FPlan.Param, InterfaceMembers(IfaceId));
    if Bad > 0 then
    begin
      var L:= Src.LineOf(Bad);
      var LineText:= Trim(Copy(Src.Text, Src.OffsetOf(L, 1), Src.LineEnd(L) - Src.OffsetOf(L, 1)));
      Refuse('use-not-interface', Format('line %d: %s -- only %s.<member of %s>, a nil test and Assigned(%s) are proved', [L, LineText, FPlan.Param, Iface, FPlan.Param]));
      Exit;
    end;
    { the edits: the declaration's header, and the implementation's when it repeats the parameter list }
    var At1, Len1, At2, Len2: Integer;
    if ParamTypeSpan(Src.Masked, DeclFrom, DeclHead, FPlan.Param, FClass.Name, At1, Len1) <> 1 then
    begin
      Refuse('header-shape', Format('the declaration does not read `%s: %s` exactly once', [FPlan.Param, FClass.Name]));
      Exit;
    end;
    var Spans: TArray<TPoint>:= [TPoint.Create(At1, Len1)];
    var Again2:= ParamTypeSpan(Src.Masked, ImplFrom, ImplHead, FPlan.Param, FClass.Name, At2, Len2);
    if Again2 > 1 then
    begin
      Refuse('header-shape', Format('the implementation''s header reads `%s: %s` more than once', [FPlan.Param, FClass.Name]));
      Exit;
    end;
    if (Again2 = 1) and (At2 > At1) then Spans:= Spans + [TPoint.Create(At2, Len2)]
    else if (Again2 = 1) and (At2 < At1) then Spans:= [TPoint.Create(At2, Len2)] + Spans;
    var NewText:= Src.Text;
    for var I:= High(Spans) downto 0 do
      NewText:= Copy(NewText, 1, Spans[I].X - 1) + Iface + Copy(NewText, Spans[I].X + Spans[I].Y, MaxInt);
    for var S in Spans do
    begin
      var E:= Default(TRetypeEdit);
      E.Line:= Src.LineOf(S.X);
      var LineFrom:= Src.OffsetOf(E.Line, 1);
      E.Before:= Copy(Src.Text, LineFrom, Src.LineEnd(E.Line) - LineFrom);
      E.After:= Copy(Src.Text, LineFrom, S.X - LineFrom) + Iface + Copy(Src.Text, S.X + S.Y, Src.LineEnd(E.Line) - S.X - S.Y);
      FPlan.Edits:= FPlan.Edits + [E];
    end;
    FPlan.HeritageAfter:= Iface;
    FPlan.NewText:= NewText;
    FPlan.Enc:= Src.Enc;
  finally
    Src.Free;
  end;
end;

function TIfacePlanner.Run(out pError: string): TIfacePlan;  // dl:ok too-many-exit-points@5638 -- one exit per exit-2 error and per whole refusal, in the documented order: the exits are the contract
begin
  pError:= '';
  FPlan:= Default(TIfacePlan);
  FClasses:= nil;
  for var Ref in FOpts.ClassRef.Split([',']) do
  begin
    var Name:= Trim(Ref);
    if Name = '' then Continue;
    var Found:= Rows(FConn, '(s.qualified_name = :n COLLATE NOCASE OR s.name = :n COLLATE NOCASE)', Name);  // dl:ok query-in-loop@27c8 -- one lookup per --class entry, each answer checked on its own
    if Length(Found) = 0 then
    begin
      pError:= Format('%s: the index has no class %s', [CVerb, Name]);
      Exit(FPlan);
    end;
    if Length(Found) > 1 then
    begin
      pError:= Format('%s: %s names %d classes, qualify it: %s', [CVerb, Name, Length(Found), Found[0].QName]);
      Exit(FPlan);
    end;
    for var C in FClasses do
      if C.Id = Found[0].Id then
      begin
        pError:= Format('%s: --class names %s twice', [CVerb, C.QName]);
        Exit(FPlan);
      end;
    FClasses:= FClasses + [Found[0]];
    FPlan.Classes:= FPlan.Classes + [Found[0].QName];
  end;
  if Length(FClasses) = 0 then
  begin
    pError:= CVerb + ' needs --class <name>';
    Exit(FPlan);
  end;
  FClass:= FClasses[0];
  FPlan.ClassQName:= String.Join(', ', FPlan.Classes);
  FPlan.FilePath  := FClass.Path;
  FPlan.Line      := FClass.StartLine;
  if FOpts.RetypeConsumer <> '' then
  begin
    PlanRetype(pError);
    Exit(FPlan);
  end;
  if Multi and (FOpts.OwnUnit = '') then
    for var C in FClasses do
      if not SameText(C.Path, FClass.Path) then
      begin
        Refuse('classes-in-different-units', Format('%s and %s are declared in different units: one would have to use the other; ' +
          '--own-unit puts the interface in a new unit both use', [FClass.QName, C.QName]));
        Exit(FPlan);
      end;
  SetLength(FSrcOf, Length(FClasses));
  SetLength(FMembersOf, Length(FClasses));
  for var I:= 0 to High(FClasses) do
  begin
    FClass:= FClasses[I];
    if RefuseClass then
    begin
      if Multi then FPlan.RefusalReason:= FClass.QName + ': ' + FPlan.RefusalReason;
      Exit(FPlan);
    end;
    FSrcOf[I]:= FSource;
    FMembersOf[I]:= ReadMembers;
  end;
  UseClass(0);
  if FOpts.OwnUnit <> '' then
  begin
    if RefuseOwnUnit then Exit(FPlan);
    LoadSourceNames;
  end;
  if Multi then ChooseCommon
  else
  begin
    var Used:= ComputeUses;
    try
      Choose(Used);
    finally
      Used.Free;
    end;
  end;
  Result:= FPlan;
end;

function MemberJson(const pM: TPlannedMember): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name', pM.Name);
  if pM.Kind <> '' then Result.AddPair('kind', pM.Kind);
  Result.AddPair('uses', TJSONNumber.Create(pM.Uses_));
  if pM.FirstUse <> '' then Result.AddPair('first_use', pM.FirstUse);
  if pM.LeftKind <> '' then
  begin
    Result.AddPair('left_kind', pM.LeftKind);
    Result.AddPair('reason', pM.Reason);
  end;
end;

procedure PrintJson(const pPlan: TIfacePlan; pRan: Boolean; const pGate: TGateOutcome);
begin
  var J:= TJSONObject.Create;
  try
    J.AddPair('schema', CSchema);
    J.AddPair('applied', TJSONBool.Create(pRan and pGate.Applied));
    J.AddPair('class', pPlan.ClassQName);
    var Cs:= TJSONArray.Create;
    J.AddPair('classes', Cs);
    for var C in pPlan.Classes do Cs.Add(C);
    J.AddPair('file', pPlan.FilePath);
    J.AddPair('line', TJSONNumber.Create(pPlan.Line));
    J.AddPair('interface', pPlan.IfaceName);
    if pPlan.Retype then
    begin
      J.AddPair('mode', 'retype-consumer');
      J.AddPair('consumer', pPlan.Consumer);
      J.AddPair('param', pPlan.Param);
      J.AddPair('param_type', pPlan.HeritageBefore);
      J.AddPair('lifetime', pPlan.Lifetime);
      var Es:= TJSONArray.Create;
      J.AddPair('edits', Es);
      for var E in pPlan.Edits do
      begin
        var O:= TJSONObject.Create;
        O.AddPair('line', TJSONNumber.Create(E.Line));
        O.AddPair('before', E.Before);
        O.AddPair('after', E.After);
        Es.AddElement(O);
      end;
    end;
    if pPlan.RefusalKind <> '' then
    begin
      var R:= TJSONObject.Create;
      R.AddPair('kind', pPlan.RefusalKind);
      R.AddPair('reason', pPlan.RefusalReason);
      J.AddPair('refusal', R);
    end
    else if not pPlan.Retype then
    begin
      J.AddPair('guid', pPlan.Guid);
      J.AddPair('text', pPlan.Text);
      J.AddPair('heritage_before', pPlan.HeritageBefore);
      J.AddPair('heritage_after', pPlan.HeritageAfter);
      J.AddPair('adds_forward', TJSONBool.Create(pPlan.NeedsForward));
      var Hs:= TJSONArray.Create;
      J.AddPair('heritage', Hs);
      for var H in pPlan.Heritages do
      begin
        var O:= TJSONObject.Create;
        O.AddPair('class', H.ClassQName);
        O.AddPair('file', H.Path);
        O.AddPair('before', H.Before);
        O.AddPair('after', H.After);
        Hs.AddElement(O);
      end;
      if pPlan.OwnUnit <> '' then
      begin
        var U:= TJSONObject.Create;
        J.AddPair('own_unit', U);
        U.AddPair('name', pPlan.OwnUnit);
        U.AddPair('path', pPlan.OwnUnitPath);
        U.AddPair('text', pPlan.OwnUnitText);
        var Us:= TJSONArray.Create;
        U.AddPair('uses', Us);
        for var N in pPlan.OwnUnitUses do Us.Add(N);
        U.AddPair('uses_copied_for', pPlan.UsesCopiedFor);
        U.AddPair('project_note', pPlan.ProjectNote);
      end;
      if Length(pPlan.Files) > 0 then
      begin
        var Fs:= TJSONArray.Create;
        J.AddPair('files', Fs);
        for var F in pPlan.Files do
        begin
          var O:= TJSONObject.Create;
          O.AddPair('path', F.Path);
          O.AddPair('change', F.What);
          var Es:= TJSONArray.Create;
          O.AddPair('edits', Es);
          for var E in F.Edits do
          begin
            var EO:= TJSONObject.Create;
            EO.AddPair('line', TJSONNumber.Create(E.Line));
            EO.AddPair('before', E.Before);
            EO.AddPair('after', E.After);
            Es.AddElement(EO);
          end;
          Fs.AddElement(O);
        end;
      end;
    end;
    var Ms:= TJSONArray.Create;
    J.AddPair('members', Ms);
    for var M in pPlan.Members do Ms.AddElement(MemberJson(M));
    var Ls:= TJSONArray.Create;
    J.AddPair('left_out', Ls);
    for var M in pPlan.LeftOut do Ls.AddElement(MemberJson(M));
    if pRan then
    begin
      var G:= TJSONObject.Create;
      G.AddPair('refusal', pGate.Refusal);
      G.AddPair('detail', pGate.Detail);
      G.AddPair('rolled_back', TJSONBool.Create(pGate.RolledBack));
      G.AddPair('rollback_failed', TJSONBool.Create(pGate.RollbackFailed));
      J.AddPair('gate', G);
    end;
    Writeln(JsonDocText(J));
  finally
    J.Free;
  end;
end;

// Each line of a multi-line text with a prefix.
procedure WritePrefixed(const pPrefix, pText: string);
begin
  if pText = '' then Exit;
  for var L in pText.Split([#13#10, #10]) do Writeln(pPrefix + L);
end;

procedure PrintText(const pPlan: TIfacePlan; pApply, pRan: Boolean; const pGate: TGateOutcome);
begin
  if pPlan.Retype then
  begin
    if pPlan.RefusalKind <> '' then
      Writeln(Format('extract-interface: retype %s.%s refused: %s -- %s', [pPlan.Consumer, pPlan.Param, pPlan.RefusalKind, pPlan.RefusalReason]))
    else
    begin
      Writeln(Format('extract-interface: retype %s.%s: %s -> %s; lifetime: %s%s', [pPlan.Consumer, pPlan.Param, pPlan.HeritageBefore,
        pPlan.IfaceName, pPlan.Lifetime, if pApply then '' else ' (plan; add --apply --project <X.dproj> to write)']));
      for var E in pPlan.Edits do
      begin
        Writeln(Format('%s:%d', [pPlan.FilePath, E.Line]));
        Writeln('- ' + E.Before);
        Writeln('+ ' + E.After);
      end;
    end;
  end
  else if pPlan.RefusalKind <> '' then
    Writeln(Format('extract-interface: %s refused: %s -- %s', [pPlan.ClassQName, pPlan.RefusalKind, pPlan.RefusalReason]))
  else
    Writeln(Format('extract-interface: %s -> %s: %d member(s), %d left out%s', [pPlan.ClassQName, pPlan.IfaceName, Length(pPlan.Members), Length(pPlan.LeftOut),
      if pApply then '' else ' (plan; add --apply --project <X.dproj> to write)']));
  for var M in pPlan.Members do Writeln(Format('member   %-24s %-9s uses=%d %s', [M.Name, M.Kind, M.Uses_, M.FirstUse]));
  for var M in pPlan.LeftOut do Writeln(Format('left out %-24s %s -- %s', [M.Name, M.LeftKind, M.Reason]));
  if (pPlan.RefusalKind = '') and not pPlan.Retype then
    if pPlan.OwnUnit = '' then
    begin
      Writeln(Format('%s:%d', [pPlan.FilePath, pPlan.Line]));
      Write(pPlan.Text);
      for var H in pPlan.Heritages do
      begin
        Writeln('- ' + H.Before);
        Writeln('+ ' + H.After);
      end;
    end
    else
    begin
      Writeln(pPlan.OwnUnitPath + ' (new unit)');
      Write(pPlan.OwnUnitText);
      if pPlan.UsesCopiedFor <> '' then
        Writeln(Format('note: no index resolves %s: the uses are the source units'' interface uses, copied whole', [pPlan.UsesCopiedFor]));
      for var F in pPlan.Files do
        if not F.IsNew then
          for var E in F.Edits do
          begin
            Writeln(Format('%s:%d', [F.Path, E.Line]));
            WritePrefixed('- ', E.Before);
            WritePrefixed('+ ', E.After);
          end;
      if pPlan.ProjectNote <> '' then Writeln('note: ' + pPlan.ProjectNote);
    end;
  if pRan then
    if pGate.Applied then Writeln('applied and built; re-index the project')
    else Writeln(Format('refused [%s]: %s', [pGate.Refusal, pGate.Detail]));
end;

function RunExtractInterface(const pStore: ISymbolStore; const pLibraries: TArray<ISymbolStore>;  // dl:ok too-many-exit-points@a18b, cyclomatic-complexity@f888 -- REVIEWED 2026-12-21 v210 INTLINT: guard-clause style dispatch; each Exit is a distinct early refusal or finished branch, merging them would nest the routine deeper
  const pOpts: TExtractInterfaceOptions): Integer;

  function Fail(const pMessage: string): Integer;
  begin
    Result:= ReportVerbError(pOpts.Json, CSchema, pMessage);
  end;

begin
  if pOpts.ClassRef = '' then Exit(Fail(CVerb + ' needs --class <name>'));
  var Several:= pOpts.ClassRef.Contains(',');
  if Several and (pOpts.IfaceName = '') then Exit(Fail(CVerb + ' --class with several classes needs --name <IName>: they have no common default name'));
  if (pOpts.OwnUnit <> '') and not IsUnitName(pOpts.OwnUnit) then
    Exit(Fail(Format('%s --own-unit %s is not a unit name (an identifier, or dotted identifiers)', [CVerb, pOpts.OwnUnit])));
  if pOpts.Apply and pOpts.NoCompile then Exit(Fail(CVerb + ' --apply cannot take --no-compile: every applied rewrite is built'));
  if pOpts.Apply and (pOpts.Project = '') then Exit(Fail(CVerb + ' --apply needs --project <X.dproj>: the gates build it'));
  if pOpts.PreviewJson and (pOpts.Project = '') then Exit(EmitNoProjectPreview(CVerb, pOpts.ClassRef)); { 2.1 F01B }
  if (pOpts.RetypeConsumer <> '') and ((pOpts.Members <> '') or pOpts.Reparent) then
    Exit(Fail(CVerb + ' --retype-consumer is a step of its own: extract (and reparent) first, re-index, then retype'));
  if (pOpts.RetypeConsumer <> '') and (Several or (pOpts.OwnUnit <> '')) then
    Exit(Fail(CVerb + ' --retype-consumer retypes one parameter to one class''s interface: it takes neither several classes nor --own-unit'));
  if pStore is not TSQLiteSymbolStore then Exit(Fail(CVerb + ' needs a SQLite index'));
  Result:= CExitOk;
  var Plan: TIfacePlan;
  var Error: string;
  var Planner:= TIfacePlanner.Create(pStore, pLibraries, pOpts);
  try
    Plan:= Planner.Run(Error);
  finally
    Planner.Free;
  end;
  if Error <> '' then Exit(Fail(Error));
  { 2.1 F01: the preview of the very bytes ApplyOneFileThroughScratch would get, or the plan's refusal }
  if pOpts.PreviewJson then
  begin
    var P: TRefactorPreview:= TRefactorPreview.Make(CVerb, pOpts.ClassRef, PreviewApplyCmdOfProcess);
    if Plan.RefusalKind <> '' then P.Refuse(Plan.RefusalKind, Plan.RefusalReason)
    { 2.2 D07: a several-file plan (several classes / --own-unit) previews EVERY file the apply writes, the new unit as
      a created file -- the same bytes ApplyFilesThroughScratch gets }
    else if Length(Plan.Files) > 0 then
    begin
      for var F in Plan.Files do
        if F.IsNew then PreviewAddCreate(P, F.Path, EncodeSource(F.Text, F.Enc, F.Path))
        else PreviewAddRewrite(P, F.Path, EncodeSource(F.Text, F.Enc, F.Path));
    end
    else PreviewAddRewrite(P, Plan.FilePath, EncodeSource(Plan.NewText, Plan.Enc, Plan.FilePath));
    Exit(EmitPreview(P));
  end;
  var Gate:= Default(TGateOutcome);
  var Ran:= False;
  if pOpts.Apply then
    if Plan.RefusalKind <> '' then Result:= CExitRefused
    else
    begin
      var Args:= Default(TOneFileApplyArgs);
      Args.Verb:= CVerb;
      Args.HeaderTail:= if Plan.Retype then Format('retype %s.%s to %s', [Plan.Consumer, Plan.Param, Plan.IfaceName])
        else Format('%s on %s', [Plan.IfaceName, Plan.ClassQName]);
      Args.Project:= pOpts.Project;
      Args.Platform:= pOpts.Platform;
      Args.RsVars:= pOpts.RsVars;
      Args.BuildTimeout:= pOpts.BuildTimeout;
      Args.NoBackup:= pOpts.NoBackup;
      Args.FilePath:= Plan.FilePath;
      var Conn:= (pStore as TSQLiteSymbolStore).GetConnection;
      if Length(Plan.Files) > 0 then
      begin
        var Files, NewFiles: TArray<TGateFile>;
        for var F in Plan.Files do
        begin
          var G: TGateFile;
          G.Path := F.Path;
          G.Bytes:= EncodeSource(F.Text, F.Enc, F.Path);
          if F.IsNew then NewFiles:= NewFiles + [G] else Files:= Files + [G];
        end;
        Gate:= ApplyFilesThroughScratch(Conn, Args, Files, NewFiles);
      end
      else Gate:= ApplyOneFileThroughScratch(Conn, Args, EncodeSource(Plan.NewText, Plan.Enc, Plan.FilePath));
      Ran:= True;
      { P14: what the builds said, on stderr so a --format json document stays clean }
      for var Line in GateMessageReport(Gate) do Writeln(ErrOutput, Line);
      if not Gate.Applied then Result:= if Gate.RollbackFailed then CExitError else CExitRefused;
    end;
  if pOpts.Json then PrintJson(Plan, Ran, Gate) else PrintText(Plan, pOpts.Apply, Ran, Gate);
end;

end.
