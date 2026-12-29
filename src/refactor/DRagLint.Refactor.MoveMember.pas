unit DRagLint.Refactor.MoveMember;

// ---------------------------------------------------------------------------
// move-member, slice 1 (2.1 wave, refactoring track): the PLAN only. Nothing here writes a file; the verb, the
// compile gate and --apply come in the next slice (F21), class members in slice 2 (F23).
//
// One unit-level routine, const or type moves from its unit to another unit of the same project. Its declaration goes
// to the target's interface, a routine body to the end of the target's implementation; every unit that names it gains
// the target in its uses (interface or implementation section, as its references need), and the target gains the units
// the moved text needs. No uses entry is removed. Anything the index cannot prove is REFUSED with a named reason
// (TMoveMemberRefusal); the planner never guesses.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Refactor.TextEdit;

type
  /// <summary>Why a move was refused; mmrNone = planned.</summary>
  /// <remarks>
  /// Each value has a stable code (MoveMemberRefusalCode) that a verb prints and a test asserts.
  /// mmrBadRequest: no symbol or no target unit given, or the target is the source unit. mmrNoTarget /
  /// mmrAmbiguousTarget: no unit-level symbol of that name, or several (overloads). mmrNoTargetUnit: the target unit
  /// is not a unit of the index. mmrNotUnitLevel: a class member, parameter, field or local (slice 2 moves class
  /// members). mmrImplementationOnly: declared in the implementation section only (declare it in the interface first).
  /// mmrTypeWithMethods: a type whose methods have bodies. mmrNameClash: the target unit already declares a unit-level
  /// symbol of that name. mmrNotVisible: the moved text names a symbol private to an implementation section, which
  /// the target cannot see. mmrUsesCycle: a uses entry the plan adds closes a cycle of interface uses (E2047).
  /// mmrDfmReference: a .dfm names the symbol. mmrAmbiguousReference: an unresolved reference carries its name.
  /// mmrCallerOutsideIndex: an edit would land outside the request's Roots or in a file not on disk.
  /// mmrStaleFile: a file the plan edits changed since it was indexed. mmrUnparsedSite: a unit whose layout the
  /// planner cannot read with certainty (no implementation line, no final end., a uses entry in the wrong section,
  /// uses in an include, a unit-qualified reference Source.Name).
  /// Class members (slice 2, DRagLint.Refactor.MoveClassMember): mmrNotClassMember: the symbol is not a field, method
  /// or property of a class. mmrNoTargetClass: no class of the target name, or several. mmrNotRelated: the target is
  /// neither an ancestor of the member's class nor the type of one of its fields. mmrCrossUnit: the target class lives
  /// in another file the member's unit cannot reach (the implementation section of its unit, or a file that is not a
  /// unit). mmrVirtualChain: the member is virtual, dynamic, abstract, an override, a
  /// message handler or reintroduced, or its body calls inherited. mmrPublished: the member is published, or has
  /// default visibility in a form unit (the form reader binds it by name). mmrGenericClass: the member's class or the
  /// target has type parameters. mmrSelfUse: the moved text uses a member that would not be visible in the target
  /// (a member that stays, or Self in a delegated body). mmrVisibility: the member's visibility cannot be kept (default
  /// visibility, strict private and used by a member that stays, or -- moved to another unit -- private or protected
  /// and used where the target unit's member would not be visible; --widen-visibility declares it public instead).
  /// mmrUnsupportedMember: a constructor, destructor,
  /// class method, or a field or property sent to a class that is not an ancestor. mmrAmbiguousVia: several fields of
  /// the class have the target type (name one with --via), or the --via field is not one of them.
  /// </remarks>
  TMoveMemberRefusal = (mmrNone, mmrBadRequest, mmrNoTarget, mmrAmbiguousTarget, mmrNoTargetUnit, mmrNotUnitLevel,
    mmrImplementationOnly, mmrTypeWithMethods, mmrNameClash, mmrNotVisible, mmrUsesCycle, mmrDfmReference,
    mmrAmbiguousReference, mmrCallerOutsideIndex, mmrStaleFile, mmrUnparsedSite,
    mmrNotClassMember, mmrNoTargetClass, mmrNotRelated, mmrCrossUnit, mmrVirtualChain, mmrPublished, mmrGenericClass,
    mmrSelfUse, mmrVisibility, mmrUnsupportedMember, mmrAmbiguousVia);

  /// <summary>One move-member request.</summary>
  /// <remarks>Default(TMoveMemberRequest) plus Symbol and TargetUnit is a complete request.</remarks>
  TMoveMemberRequest = record
    /// <summary>The symbol's qualified name: unit.Name (a unit-level routine, const or type).</summary>
    Symbol: string;
    /// <summary>The unit it moves to, by name (no path, no extension); must be a unit of the same index.</summary>
    TargetUnit: string;
    /// <summary>Folders the plan may edit; empty = no bound. An edit outside them refuses the plan.</summary>
    Roots: TArray<string>;
  end;

  /// <summary>One uses entry the plan adds.</summary>
  TMoveMemberUsesAdd = record
    /// <summary>The unit file that gains the entry.</summary>
    FilePath: string;
    /// <summary>'interface', 'implementation' or 'program'.</summary>
    Section: string;
    /// <summary>The unit name added.</summary>
    UnitName: string;
  end;

  /// <summary>One uses entry a move needs (input of PlanMoveMemberUses): the unit file FileId must see UnitName from
  /// Section.</summary>
  TMoveMemberNeed = record
    /// <summary>The files.id of the unit that needs the entry.</summary>
    FileId: Int64;
    /// <summary>The unit it needs, by name.</summary>
    UnitName: string;
    /// <summary>The needed unit's files.id; 0 = not a project unit (no cycle check).</summary>
    UnitFileId: Int64;
    /// <summary>'interface' or 'implementation'.</summary>
    Section: string;
  end;

  /// <summary>The result of PlanMoveMember: the edits, or the refusal.</summary>
  /// <remarks>When Refusal is not mmrNone, Edits and UsesAdded are empty and Reason names the blocker. Every edit
  /// carries the same AtomGroup ('move-member:' + Symbol), so an applier writes all of them or none; every delete and
  /// line insert is anchored (ExpectLine / ExpectText).</remarks>
  TMoveMemberPlan = record
    /// <summary>The request's Symbol, as given.</summary>
    Symbol: string;
    /// <summary>The request's TargetUnit, as given; '' for a class-member move.</summary>
    TargetUnit: string;
    /// <summary>A class-member move (slice 2): the target class as given; '' for a unit-level move.</summary>
    TargetClass: string;
    /// <summary>A class-member move: 'pull-up' (the target is an ancestor) or 'delegate' (the target is the type of a
    /// field, which the member's class keeps calling through); '' when refused before it was known.</summary>
    Mode: string;
    /// <summary>A class-member move whose visibility was widened (--widen-visibility), e.g. 'private -> public'; ''
    /// when the member keeps its visibility.</summary>
    Visibility: string;
    /// <summary>The symbol's kind as indexed ('function', 'const', 'enum', ...); '' when refused early.</summary>
    Kind: string;
    /// <summary>mmrNone = planned.</summary>
    Refusal: TMoveMemberRefusal;
    /// <summary>Why it was refused; '' when planned.</summary>
    Reason: string;
    /// <summary>The uses entries the plan adds, sorted by file.</summary>
    UsesAdded: TArray<TMoveMemberUsesAdd>;
    /// <summary>The edits, sorted by file and line.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>True when the plan was refused.</summary>
    /// <returns>Refusal &lt;&gt; mmrNone.</returns>
    function Refused: Boolean;
  end;

/// <summary>Plans one move of a unit-level routine, const or type to another unit: reads the index and the source
/// files, writes nothing.</summary>
/// <param name="pStore">The project index; must be a SQLite store (anything else refuses with mmrNoTarget).</param>
/// <param name="pRequest">The request.</param>
/// <returns>The plan, or a refusal with its reason.</returns>
/// <remarks>The moved text is copied verbatim with the `///` lines directly above it. A type or const that was the
/// only declaration of its section takes the section keyword with it. The source unit gains the target when it still
/// names the symbol. No uses entry is removed, even one that becomes unused. Not thread-safe per store connection.
/// </remarks>
function PlanMoveMember(const pStore: ISymbolStore; const pRequest: TMoveMemberRequest): TMoveMemberPlan;

/// <summary>Turns the uses entries another move planner needs into anchored edits of pPlan, with the same rules as
/// PlanMoveMember (2.2 F23C: a class member moved to a class of another unit).</summary>
/// <param name="pStore">The project index; must be a SQLite store.</param>
/// <param name="pNeeds">What each unit must see; a need a uses clause already meets is dropped, an interface need
/// upgrades an implementation need of the same unit and name.</param>
/// <param name="pPlan">Gains UsesAdded and the uses edits (AtomGroup 'move-member:' + pPlan.Symbol); on a refusal its
/// Refusal and Reason are set and nothing is added.</param>
/// <remarks>Refuses mmrUsesCycle when a planned interface entry closes a cycle of interface uses (the chain is named),
/// and mmrUnparsedSite when a unit holds the needed unit in its implementation uses but the need is the interface, or
/// its uses clause comes from an include. Not thread-safe per store connection.</remarks>
procedure PlanMoveMemberUses(const pStore: ISymbolStore; const pNeeds: TArray<TMoveMemberNeed>;
  var pPlan: TMoveMemberPlan);

/// <summary>The stable code of a refusal, e.g. 'uses-cycle'.</summary>
/// <param name="pRefusal">The refusal.</param>
/// <returns>The code; 'none' for mmrNone.</returns>
function MoveMemberRefusalCode(pRefusal: TMoveMemberRefusal): string;

/// <summary>A deterministic text form of a plan, for golden tests and the plan print.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>CRLF-separated lines; files are named without their folder, so two runs on two copies compare
/// byte-equal.</returns>
function RenderMoveMemberPlan(const pPlan: TMoveMemberPlan): string;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.DelphiName, { SameLibraryUnit }
  DRagLint.Refactor.UnitDirectives, DRagLint.Refactor.ChangeSignature.Family,
  System.SysUtils, System.Classes, System.StrUtils, System.IOUtils, System.Generics.Collections,
  System.Generics.Defaults, System.Math,
  FireDAC.Comp.Client,
  DRagLint.Refactor.RedundantCast, DRagLint.Sql.WideBind,
  DRagLint.Storage.SQLite;  // dl:unit DRagLint.Storage.SQLite accepted -- the names of these constants belong to that unit

const
  CRoutineKinds: array[0..4] of string = ('function', 'procedure', 'method', 'constructor', 'destructor');
  CSectionKeywords: array[0..4] of string = ('type', 'const', 'resourcestring', 'var', 'threadvar');
  { first words that end a declaration section: what may follow a lone declaration whose keyword moves with it }
  CSectionEnders: array[0..15] of string = ('implementation', 'type', 'const', 'var', 'resourcestring', 'threadvar',
    'procedure', 'function', 'constructor', 'destructor', 'class', 'end.', 'initialization', 'finalization', 'uses',
    'exports');
  CIntf    = 'interface';
  CImpl    = 'implementation';
  CProgram = 'program';
  CCrLf    = #13#10;
  CNewLine = '\n';

type
  /// <summary>One uses entry of a unit, as indexed.</summary>
  TUseRow = record
    UnitName: string;
    Section: string;
    Line: Integer;
    EndLine: Integer;
    EndCol: Integer;
    FromInclude: Boolean;
  end;

  /// <summary>One unit file the plan reads or edits: its lines, section lines and uses rows.</summary>
  TUnitText = class
  public
    Path: string;
    Name: string;
    Lines: TStringList;
    IntfLine: Integer;   // the 'interface' line; 0 = none (a program)
    ImplLine: Integer;   // the 'implementation' line; 0 = none
    BodyAnchor: Integer; // the line a moved body goes above: 'initialization' / 'finalization', else the final 'end.'
    UsesRows: TArray<TUseRow>;
    constructor Create(const pPath: string);
    destructor Destroy; override;
    function Trimmed(pLine: Integer): string;
    function IsBlank(pLine: Integer): Boolean;
    function SectionAt(pLine: Integer): string;
  end;

  /// <summary>One uses entry the plan needs: unit FileId must see UnitName from Section.</summary>
  TNeed = record
    FileId: Int64;
    UnitName: string;
    UnitFileId: Int64;   // the needed unit's file; 0 = not a project unit
    Section: string;
  end;

  /// <summary>A line range of the source that moves and the range deleted with it.</summary>
  TMovedPart = record
    TextLo: Integer;
    TextHi: Integer;
    DelLo: Integer;
    DelHi: Integer;
    Keyword: string;     // non-routine: the section keyword the target needs ('type', 'const', ...)
  end;

  /// <summary>Raised inside the planner to stop with a refusal; never leaves PlanMoveMember.</summary>
  EMmRefused = class(Exception)
  public
    Why: TMoveMemberRefusal;
    constructor Create(pWhy: TMoveMemberRefusal; const pReason: string);
  end;

  /// <summary>One planning run. Owns the unit texts; reads the index through one connection.</summary>
  TMovePlanner = class  // dl:ok god-class@0a70 -- REVIEWED 2026-12-21 v210 INTLINT: TMovePlanner is one plan object holding the whole move state (source, target, edits, refusals); its methods are the planner steps and split only by passing that state
  strict private
    FStore: ISymbolStore;
    FConn: TFDConnection;
    FReq: TMoveMemberRequest;
    FUnits: TObjectDictionary<Int64, TUnitText>;
    FUnitNames: TDictionary<Int64, string>;
    FNeeds: TList<TNeed>;
    FEdits: TList<TTextEdit>;
    FGroup: string;
    { the symbol }
    FId: Int64;
    FName: string;
    FQName: string;
    FKind: string;
    FFileId: Int64;
    FStart: Integer;
    FEnd: Integer;
    FImplStart: Integer;
    FImplEnd: Integer;
    FIsRoutine: Boolean;
    FUnresolvedHeader: Boolean;
    FUnresolvedBody: Boolean;
    { the target }
    FTargetId: Int64;
    function Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
    function UnitText(pFileId: Int64): TUnitText;
    function UnitName(pFileId: Int64): string;
    function InMovedText(pLine: Integer): Boolean;
    procedure FindSymbol;
    procedure FindTargetUnit;
    procedure CheckShape;
    procedure CheckClash;
    procedure AddNeed(pFileId: Int64; const pUnitName: string; pUnitFileId: Int64; const pSection: string);
    procedure CollectDependencies;
    procedure CollectUsers;
    procedure CheckUnresolvedAndDfm;
    procedure CheckUnreadUses;
    procedure CheckUnreadParts;
    function MovedPart(pLo, pHi: Integer; pNonRoutine: Boolean): TMovedPart;
    procedure AddLineEdit(pKind: TTextEditKind; pFileId: Int64; pLine, pEndLine: Integer; const pText, pExpect: string;
      pExpectLine: Integer);
    procedure AddInLineInsert(pFileId: Int64; pLine, pCol: Integer; const pText: string);
    procedure PlanMove;
    procedure PlanUses(var pPlan: TMoveMemberPlan);
    procedure CheckCycles;
    procedure CheckRootsAndFresh;
  public
    constructor Create(const pStore: ISymbolStore; const pReq: TMoveMemberRequest);
    destructor Destroy; override;
    procedure Run(var pPlan: TMoveMemberPlan);
    procedure PlanNeeds(const pNeeds: TArray<TMoveMemberNeed>; var pPlan: TMoveMemberPlan);
  end;

constructor EMmRefused.Create(pWhy: TMoveMemberRefusal; const pReason: string);
begin
  inherited Create(pReason);
  Why:= pWhy;
end;

{ Stops the plan with a refusal. }
procedure Refuse(pWhy: TMoveMemberRefusal; const pFmt: string; const pArgs: array of const); noreturn;
begin
  raise EMmRefused.Create(pWhy, Format(pFmt, pArgs));
end;

function TMoveMemberPlan.Refused: Boolean;
begin
  Result:= Refusal <> mmrNone;
end;

function MoveMemberRefusalCode(pRefusal: TMoveMemberRefusal): string;
const
  CCodes: array[TMoveMemberRefusal] of string = ('none', 'bad-request', 'no-target', 'ambiguous-target',
    'no-target-unit', 'not-unit-level', 'implementation-only', 'type-with-methods', 'name-clash', 'not-visible',
    'uses-cycle', 'dfm-reference', 'ambiguous-reference', 'caller-outside-index', 'stale-file', 'unparsed-site',
    'not-class-member', 'no-target-class', 'not-related', 'cross-unit', 'virtual-chain', 'published', 'generic-class',
    'self-use', 'visibility', 'unsupported-member', 'ambiguous-via');
begin
  Result:= CCodes[pRefusal];
end;

{ The first word of a trimmed, lowercased line ('end.' keeps its dot). }
function FirstWord(const pText: string): string;
begin
  var I:= 1;
  while (I <= Length(pText)) and (IsNameChar(pText[I]) or (pText[I] = '.')) do Inc(I);
  Result:= Copy(pText, 1, I - 1);
end;

function IsCommentLine(const pTrimmed: string): Boolean;
begin
  Result:= StartsStr('//', pTrimmed) or (StartsStr('{', pTrimmed) and not StartsStr('{$', pTrimmed)) or
    StartsStr('(*', pTrimmed);
end;

{ TUnitText }

constructor TUnitText.Create(const pPath: string);
begin
  inherited Create;
  Path:= pPath;
  Name:= ChangeFileExt(ExtractFileName(pPath), '');
  Lines:= TStringList.Create;
  Lines.Text:= TSourceFile.ReadAllText(pPath);
  for var L:= 1 to Lines.Count do
  begin
    var W:= FirstWord(Trimmed(L));
    if (W = CIntf) and (IntfLine = 0) then IntfLine:= L
    else if (W = CImpl) and (ImplLine = 0) then ImplLine:= L
    else if ((W = 'initialization') or (W = 'finalization')) and (ImplLine > 0) and (BodyAnchor = 0) then BodyAnchor:= L;
  end;
  if BodyAnchor = 0 then
    for var L:= Lines.Count downto 1 do
      if StartsStr('end.', Trimmed(L)) then
      begin
        BodyAnchor:= L;
        Break;
      end;
end;

destructor TUnitText.Destroy;
begin
  Lines.Free;
  inherited Destroy;
end;

function TUnitText.Trimmed(pLine: Integer): string;
begin
  if (pLine < 1) or (pLine > Lines.Count) then Exit('');
  Result:= LowerCase(Trim(Lines[pLine - 1]));
end;

function TUnitText.IsBlank(pLine: Integer): Boolean;
begin
  Result:= InRange(pLine, 1, Lines.Count) and (Trim(Lines[pLine - 1]) = '');
end;

{ The uses section a reference on this line needs. }
function TUnitText.SectionAt(pLine: Integer): string;
begin
  if IntfLine = 0 then Exit(CProgram);
  Result:= if (ImplLine = 0) or (pLine < ImplLine) then CIntf else CImpl;
end;

{ TMovePlanner }

constructor TMovePlanner.Create(const pStore: ISymbolStore; const pReq: TMoveMemberRequest);
begin
  inherited Create;
  FStore:= pStore;
  FConn:= (pStore as TSQLiteSymbolStore).GetConnection;
  FReq:= pReq;
  FGroup:= 'move-member:' + pReq.Symbol;
  FUnits:= TObjectDictionary<Int64, TUnitText>.Create([doOwnsValues]);
  FUnitNames:= TDictionary<Int64, string>.Create;
  FNeeds:= TList<TNeed>.Create;
  FEdits:= TList<TTextEdit>.Create;
end;

destructor TMovePlanner.Destroy;
begin
  FEdits.Free;
  FNeeds.Free;
  FUnitNames.Free;
  FUnits.Free;
  inherited Destroy;
end;

{ An open query; params are :a, :b, ... in order. The caller frees it. }
function TMovePlanner.Query(const pSql: string; const pArgs: array of Variant): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= FConn;
    Result.SQL.Text:= pSql;
    for var I:= 0 to High(pArgs) do
      BindParam(Result.ParamByName(Chr(Ord('a') + I)), pArgs[I]);
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function TMovePlanner.UnitName(pFileId: Int64): string;
begin
  if FUnitNames.TryGetValue(pFileId, Result) then Exit;
  Result:= '';
  var Q:= Query('SELECT path FROM files WHERE id = :a', [pFileId]);
  try
    if not Q.Eof then Result:= ChangeFileExt(ExtractFileName(Q.Fields[0].AsString), '');
  finally
    Q.Free;
  end;
  FUnitNames.Add(pFileId, Result);
end;

function TMovePlanner.UnitText(pFileId: Int64): TUnitText;
begin
  if FUnits.TryGetValue(pFileId, Result) then Exit;
  var Path:= '';
  var Q:= Query('SELECT path FROM files WHERE id = :a', [pFileId]);
  try
    if not Q.Eof then Path:= Q.Fields[0].AsString;
  finally
    Q.Free;
  end;
  if (Path = '') or not TFile.Exists(Path) then
    Refuse(mmrCallerOutsideIndex, '%s: the index names this file but it is not on disk', [ExtractFileName(Path)]);
  Result:= TUnitText.Create(Path);
  FUnits.Add(pFileId, Result);
  var Rows: TArray<TUseRow>:= nil;
  Q:= Query('SELECT unit_name, section, start_line, COALESCE(end_line, 0), COALESCE(end_col, 0), ' +
    'CASE WHEN origin_path IS NULL THEN 0 ELSE 1 END FROM unit_uses WHERE file_id = :a ORDER BY start_line, start_col',
    [pFileId]);
  try
    while not Q.Eof do
    begin
      var R: TUseRow;
      R.UnitName:= Q.Fields[0].AsString;
      R.Section:= LowerCase(Q.Fields[1].AsString);
      R.Line:= Q.Fields[2].AsInteger;
      R.EndLine:= Q.Fields[3].AsInteger;
      R.EndCol:= Q.Fields[4].AsInteger;
      R.FromInclude:= Q.Fields[5].AsInteger <> 0;
      Rows:= Rows + [R];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  Result.UsesRows:= Rows;
end;

function TMovePlanner.InMovedText(pLine: Integer): Boolean;
begin
  Result:= InRange(pLine, FStart, FEnd) or ((FImplStart > 0) and InRange(pLine, FImplStart, FImplEnd));
end;

procedure TMovePlanner.FindSymbol;
begin
  var Q:= Query('SELECT s.id, s.name, s.qualified_name, s.kind, s.file_id, COALESCE(s.section, ''''), s.start_line, ' +
    's.end_line, COALESCE(s.impl_start_line, 0), COALESCE(s.impl_end_line, 0), COALESCE(p.kind, '''') ' +
    'FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.qualified_name = :a COLLATE NOCASE ' +
    'ORDER BY s.file_id, s.start_line', [FReq.Symbol]);
  try
    var Rows:= 0;
    var Found:= 0;
    var Section:= '';
    var Where: TArray<string>:= nil;
    while not Q.Eof do
    begin
      Inc(Rows);
      if Q.Fields[10].AsString = 'unit' then
      begin
        Inc(Found);
        FId:= Q.Fields[0].AsLargeInt;
        FName:= Q.Fields[1].AsString;
        FQName:= Q.Fields[2].AsString;
        FKind:= Q.Fields[3].AsString;
        FFileId:= Q.Fields[4].AsLargeInt;
        Section:= Q.Fields[5].AsString;
        FStart:= Q.Fields[6].AsInteger;
        FEnd:= Q.Fields[7].AsInteger;
        FImplStart:= Q.Fields[8].AsInteger;
        FImplEnd:= Q.Fields[9].AsInteger;
        Where:= Where + [Format('line %d', [FStart])];
      end;
      Q.Next;
    end;
    if (Found = 0) and (Rows > 0) then
      Refuse(mmrNotUnitLevel, '%s: not a unit-level symbol (a class member moves to another class with --to-class)', [FReq.Symbol]);
    if Found = 0 then Refuse(mmrNoTarget, '%s: no symbol of that name in the index', [FReq.Symbol]);
    if Found > 1 then
      Refuse(mmrAmbiguousTarget, '%s: %d unit-level symbols carry that name (%s)', [FReq.Symbol, Found,
        string.Join(', ', Where)]);
    FIsRoutine:= MatchText(FKind, CRoutineKinds);
    if SameText(Section, CImpl) then
      Refuse(mmrImplementationOnly, '%s is declared in the implementation section only; declare it in the interface ' +
        'first', [FReq.Symbol]);
  finally
    Q.Free;
  end;
end;

procedure TMovePlanner.FindTargetUnit;
begin
  var Q:= Query('SELECT id, path FROM files WHERE path LIKE :a AND ' + SQL_FILE_MAY_BE_UNIT + ' ORDER BY id', ['%' + FReq.TargetUnit + '.pas']);
  try
    var Found:= 0;
    while not Q.Eof do
    begin
      if SameText(ChangeFileExt(ExtractFileName(Q.Fields[1].AsString), ''), FReq.TargetUnit) then
      begin
        Inc(Found);
        FTargetId:= Q.Fields[0].AsLargeInt;
      end;
      Q.Next;
    end;
    if Found = 0 then Refuse(mmrNoTargetUnit, '%s: no unit of that name in the index', [FReq.TargetUnit]);
    if Found > 1 then Refuse(mmrNoTargetUnit, '%s: %d files carry that unit name', [FReq.TargetUnit, Found]);
  finally
    Q.Free;
  end;
  if FTargetId = FFileId then Refuse(mmrBadRequest, '%s already lives in %s', [FReq.Symbol, FReq.TargetUnit]);
end;

procedure TMovePlanner.CheckShape;
begin
  if FIsRoutine then Exit;
  var Q:= Query('SELECT name, impl_start_line FROM symbols WHERE parent_id = :a AND COALESCE(impl_start_line, 0) > 0 ' +
    'ORDER BY impl_start_line LIMIT 1', [FId]);
  try
    if not Q.Eof then
      Refuse(mmrTypeWithMethods, '%s: its method %s has a body (line %d); types with methods move in a later slice',
        [FReq.Symbol, Q.Fields[0].AsString, Q.Fields[1].AsInteger]);
  finally
    Q.Free;
  end;
end;

procedure TMovePlanner.CheckClash;
begin
  var Q:= Query('SELECT s.start_line FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.file_id = :a ' +
    'AND p.kind = ''unit'' AND s.name = :b COLLATE NOCASE ORDER BY s.start_line LIMIT 1', [FTargetId, FName]);
  try
    if not Q.Eof then
      Refuse(mmrNameClash, '%s.pas:%d already declares %s', [UnitName(FTargetId), Q.Fields[0].AsInteger, FName]);
  finally
    Q.Free;
  end;
end;

{ Records that unit pFileId must see pUnitName from pSection; an interface need wins over an implementation one. }
procedure TMovePlanner.AddNeed(pFileId: Int64; const pUnitName: string; pUnitFileId: Int64; const pSection: string);
begin
  for var I:= 0 to FNeeds.Count - 1 do
    if (FNeeds[I].FileId = pFileId) and SameText(FNeeds[I].UnitName, pUnitName) then
    begin
      if pSection = CIntf then
      begin
        var N:= FNeeds[I];
        N.Section:= CIntf;
        FNeeds[I]:= N;
      end;
      Exit;
    end;
  var N: TNeed;
  N.FileId:= pFileId;
  N.UnitName:= pUnitName;
  N.UnitFileId:= pUnitFileId;
  N.Section:= pSection;
  FNeeds.Add(N);
end;

{ What the moved text names: private names refuse, other units become uses entries of the target. }
procedure TMovePlanner.CollectDependencies;
begin
  var Prefix:= LowerCase(FQName) + '.';
  var Q:= Query('SELECT r.name_text, COALESCE(r.symbol_id, 0), r.start_line, COALESCE(d.qualified_name, ''''), ' +
    'COALESCE(d.file_id, 0), COALESCE(d.section, ''''), COALESCE(d.start_line, 0) FROM refs r ' +
    'LEFT JOIN symbols d ON d.id = r.symbol_id WHERE r.file_id = :a AND ((r.start_line BETWEEN :b AND :c) OR ' +
    '(r.start_line BETWEEN :d AND :e)) ORDER BY r.start_line, r.start_col', [FFileId, FStart, FEnd, FImplStart, FImplEnd]);
  try
    while not Q.Eof do
    begin
      var Line:= Q.Fields[2].AsInteger;
      var InHeader:= InRange(Line, FStart, FEnd);
      var Sec:= if InHeader then CIntf else CImpl;
      var DQName:= Q.Fields[3].AsString;
      var DFile:= Q.Fields[4].AsLargeInt;
      if Q.Fields[1].AsLargeInt = 0 then
      begin
        if not SameText(Q.Fields[0].AsString, 'Result') then
          if InHeader then FUnresolvedHeader:= True else FUnresolvedBody:= True;
      end
      else if SameText(DQName, FQName) or StartsText(Prefix, DQName) or (DFile = FTargetId) then
        { its own parts, and what the target declares, need nothing }
      else if SameText(Q.Fields[5].AsString, CImpl) then
        Refuse(mmrNotVisible, '%s names %s (%s.pas:%d), declared in the implementation section of %s; the target ' +
          'cannot see it and it does not move', [FReq.Symbol, Q.Fields[0].AsString, UnitName(DFile),
          Q.Fields[6].AsInteger, UnitName(DFile)])
      else
        AddNeed(FTargetId, UnitName(DFile), DFile, Sec);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  { an unresolved name may come from any library unit the source uses there: the target gains the ones it lacks }
  if not (FUnresolvedHeader or FUnresolvedBody) then Exit;
  var Q2:= Query('SELECT unit_name, section FROM unit_uses WHERE file_id = :a AND target_file_id IS NULL ' +
    'ORDER BY start_line, start_col', [FFileId]);
  try
    while not Q2.Eof do
    begin
      var Sec:= LowerCase(Q2.Fields[1].AsString);
      if (Sec = CIntf) and FUnresolvedHeader then AddNeed(FTargetId, Q2.Fields[0].AsString, 0, CIntf)
      else if (Sec = CIntf) or ((Sec = CImpl) and FUnresolvedBody) then
        AddNeed(FTargetId, Q2.Fields[0].AsString, 0, CImpl);
      Q2.Next;
    end;
  finally
    Q2.Free;
  end;
end;

{ Is the reference at pLine:pCol written as <pUnitName>.Name? }
function IsUnitQualified(pUnit: TUnitText; pLine, pCol: Integer; const pUnitName: string): Boolean;
begin
  if (pLine < 1) or (pLine > pUnit.Lines.Count) then Exit(False);
  var Before:= TrimRight(Copy(pUnit.Lines[pLine - 1], 1, pCol - 1));
  Result:= EndsText('.', Before) and EndsText(LowerCase(pUnitName), LowerCase(TrimRight(Copy(Before, 1, Length(Before) - 1))));
end;

{ Every unit that names the symbol (or a part of it, e.g. an enum value) gains the target. }
procedure TMovePlanner.CollectUsers;
begin
  var Target:= UnitName(FTargetId);
  var Q:= Query('SELECT r.file_id, r.start_line, COALESCE(e.confidence, ''''), f.path, r.start_col FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN call_edges e ON e.ref_id = r.id ' +
    'WHERE e.target_symbol_id = :a OR r.symbol_id IN (SELECT id FROM symbols WHERE id = :a OR (file_id = :b AND ' +
    'lower(substr(qualified_name, 1, :c)) = :d)) ORDER BY f.path, r.start_line, r.start_col',
    [FId, FFileId, Length(FQName) + 1, LowerCase(FQName) + '.']);
  try
    while not Q.Eof do
    begin
      var FileId:= Q.Fields[0].AsLargeInt;
      var Line:= Q.Fields[1].AsInteger;
      var Confidence:= Q.Fields[2].AsString;
      if (Confidence <> '') and (Confidence <> 'certain') then
        Refuse(mmrAmbiguousReference, '%s: the reference at %s:%d is %s, not certain', [FReq.Symbol,
          ExtractFileName(Q.Fields[3].AsString), Line, Confidence]);
      if (FileId <> FTargetId) and not ((FileId = FFileId) and InMovedText(Line)) then
      begin
        var U:= UnitText(FileId);
        if not SameText(ExtractFileExt(U.Path), '.pas') and not SameText(ExtractFileExt(U.Path), '.dpr') then
          Refuse(mmrUnparsedSite, '%s:%d names %s; only units and programs gain uses entries', [ExtractFileName(U.Path),
            Line, FName]);
        if IsUnitQualified(U, Line, Q.Fields[4].AsInteger, UnitName(FFileId)) then
          Refuse(mmrUnparsedSite, '%s:%d writes %s.%s; a unit-qualified reference would still name the source unit',
            [ExtractFileName(U.Path), Line, UnitName(FFileId), FName]);
        AddNeed(FileId, Target, FTargetId, U.SectionAt(Line));
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ 2.13: a use in a branch or an include file left out of this build: its unit would need the new unit too, and no build of this
  configuration tells. The values of an enumeration count as its own name. }
procedure TMovePlanner.CheckUnreadUses;
begin
  var Names: TArray<string>:= [FName];
  var Q:= Query('SELECT name FROM symbols WHERE parent_id = :a AND kind = ''enum_value''', [FId]);
  try
    while not Q.Eof do
    begin
      Names:= Names + [Q.Fields[0].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for var Name: string in Names do
    for var Place: TCsPlace in UnreadUses(FConn, Name) do
      if (Place.FileId <> FTargetId) and not ((Place.FileId = FFileId) and InMovedText(Place.Line)) then
        Refuse(mmrAmbiguousReference, '%s: %s at %s:%d %s', [FReq.Symbol, Name, ExtractFileName(Place.Path), Place.Line, Place.Why]);
end;

{ 2.13: what the moved text needs is read from the references; text without rows could need more. }
procedure TMovePlanner.CheckUnreadParts;
begin
  var Unread: string:= UnreadPartOf(FStore, FFileId, FStart, FEnd);
  if (Unread = '') and (FImplStart > 0) then Unread:= UnreadPartOf(FStore, FFileId, FImplStart, FImplEnd);
  if Unread <> '' then Refuse(mmrUnparsedSite, '%s cannot move: %s, and the index does not know what it needs', [FReq.Symbol, Unread]);
end;

procedure TMovePlanner.CheckUnresolvedAndDfm;
begin
  { An unresolved ref is harmless when a call ref with a call edge starts at the same position: a unit-qualified call (
    uMvB.Clash(1)) leaves such a duplicate beside the bound call (change-signature's IsBoundCallAt narrowing, F20 hand-off). }
  var Q:= Query('SELECT f.path, r.start_line FROM refs r JOIN files f ON f.id = r.file_id WHERE r.symbol_id IS NULL ' +
    'AND r.name_text = :a COLLATE NOCASE AND NOT EXISTS (SELECT 1 FROM call_edges e WHERE e.ref_id = r.id) ' +
    'AND NOT EXISTS (SELECT 1 FROM refs b JOIN call_edges be ON be.ref_id = b.id WHERE b.file_id = r.file_id ' +
    'AND b.kind = ''call'' AND b.start_line = r.start_line AND b.start_col = r.start_col) ' +
    'ORDER BY f.path, r.start_line LIMIT 1', [FName]);
  try
    if not Q.Eof then
      Refuse(mmrAmbiguousReference, '%s: an unresolved reference %s at %s:%d may name it', [FReq.Symbol, FName,
        ExtractFileName(Q.Fields[0].AsString), Q.Fields[1].AsInteger]);
  finally
    Q.Free;
  end;
  Q:= Query('SELECT f.path, p.start_line, p.name FROM dfm_properties p JOIN files f ON f.id = p.file_id ' +
    'WHERE p.value_text = :a COLLATE NOCASE ORDER BY f.path, p.start_line LIMIT 1', [FName]);
  try
    if not Q.Eof then
      Refuse(mmrDfmReference, '%s: %s:%d names it (%s = %s); a streamed name keeps its unit', [FReq.Symbol,
        ExtractFileName(Q.Fields[0].AsString), Q.Fields[1].AsInteger, Q.Fields[2].AsString, FName]);
  finally
    Q.Free;
  end;
end;

{ The moved range pLo..pHi of the source with its `///` lines, the range to delete, and (for a non-routine) the
  section keyword: deleted too when the declaration was the only one of its section. }
function TMovePlanner.MovedPart(pLo, pHi: Integer; pNonRoutine: Boolean): TMovedPart;
begin
  var Src:= UnitText(FFileId);
  Result:= Default(TMovedPart);
  Result.TextLo:= pLo;
  while StartsStr('///', Src.Trimmed(Result.TextLo - 1)) do Dec(Result.TextLo);
  Result.TextHi:= pHi;
  Result.DelLo:= Result.TextLo;
  Result.DelHi:= pHi;
  if pNonRoutine then
  begin
    var K:= Result.TextLo - 1;
    while (K >= 1) and not MatchText(FirstWord(Src.Trimmed(K)), CSectionKeywords) do Dec(K);
    if K < 1 then Refuse(mmrUnparsedSite, '%s:%d: no section keyword above %s', [ExtractFileName(Src.Path), pLo, FName]);
    Result.Keyword:= FirstWord(Src.Trimmed(K));
    if Src.Trimmed(K) <> Result.Keyword then
      Refuse(mmrUnparsedSite, '%s:%d: the section keyword shares its line with a declaration', [ExtractFileName(Src.Path), K]);
    var Next:= pHi + 1;
    while (Next <= Src.Lines.Count) and (Src.IsBlank(Next) or IsCommentLine(Src.Trimmed(Next))) do Inc(Next);
    if (K = Result.TextLo - 1) and ((Next > Src.Lines.Count) or MatchText(FirstWord(Src.Trimmed(Next)), CSectionEnders)) then
      Result.DelLo:= K;
  end;
  if Src.IsBlank(Result.DelLo - 1) and Src.IsBlank(Result.DelHi + 1) then Inc(Result.DelHi);
end;

{ One anchored line edit (delete or insert) of the plan's atomic group. }
procedure TMovePlanner.AddLineEdit(pKind: TTextEditKind; pFileId: Int64; pLine, pEndLine: Integer;
  const pText, pExpect: string; pExpectLine: Integer);
begin
  var E:= Default(TTextEdit);
  E.FilePath:= UnitText(pFileId).Path;
  E.Kind:= pKind;
  E.Line:= pLine;
  E.EndLine:= pEndLine;
  E.Text:= pText;
  E.ExpectText:= pExpect;
  E.ExpectLine:= pExpectLine;
  E.Owner:= FGroup;
  E.AtomGroup:= FGroup;
  FEdits.Add(E);
end;

{ One in-line insert (a uses entry appended after the last one) of the plan's atomic group. }
procedure TMovePlanner.AddInLineInsert(pFileId: Int64; pLine, pCol: Integer; const pText: string);
begin
  var E:= Default(TTextEdit);
  E.FilePath:= UnitText(pFileId).Path;
  E.Kind:= tekInsertInLine;
  E.Line:= pLine;
  E.Col:= pCol;
  E.Text:= pText;
  E.Owner:= FGroup;
  E.AtomGroup:= FGroup;
  FEdits.Add(E);
end;

{ The lines pLo..pHi of a unit, CRLF-joined. }function LinesOf(pUnit: TUnitText; pLo, pHi: Integer): string;
begin
  Result:= '';
  for var L:= pLo to pHi do
    Result:= Result + pUnit.Lines[L - 1] + (if L < pHi then CCrLf else '');
end;

{ The text inserted after line pAfter: a blank line first unless one is there, a blank line after. }
function Block(pUnit: TUnitText; pAfter: Integer; const pText: string): string;
begin
  Result:= (if pUnit.IsBlank(pAfter) then '' else CCrLf) + pText + CCrLf;
end;

procedure TMovePlanner.PlanMove;
begin
  var Src:= UnitText(FFileId);
  var Tgt:= UnitText(FTargetId);
  if (Tgt.ImplLine = 0) or (Tgt.BodyAnchor <= Tgt.ImplLine) then
    Refuse(mmrUnparsedSite, '%s: no implementation line or no final end.', [ExtractFileName(Tgt.Path)]);
  var Decl:= MovedPart(FStart, FEnd, not FIsRoutine);
  var Text:= LinesOf(Src, Decl.TextLo, Decl.TextHi);
  var Moved: string:= Text;
  if FIsRoutine and (FImplStart > 0) then Moved:= Moved + CCrLf + LinesOf(Src, FImplStart, FImplEnd);
  var Reason: string:= MoveChangesMeaning(Moved, Src.Lines.Text, Tgt.Lines.Text);
  if Reason <> '' then Refuse(mmrUnparsedSite, '%s cannot move: %s', [FReq.Symbol, Reason]);
  if not FIsRoutine then Text:= Decl.Keyword + CCrLf + Text;
  AddLineEdit(tekDeleteLines, FFileId, Decl.DelLo, Decl.DelHi, '', FName, FStart);
  AddLineEdit(tekInsertLines, FTargetId, Tgt.ImplLine - 1, 0, Block(Tgt, Tgt.ImplLine - 1, Text), CImpl, Tgt.ImplLine);
  if FIsRoutine and (FImplStart > 0) then
  begin
    var Body:= MovedPart(FImplStart, FImplEnd, False);
    AddLineEdit(tekDeleteLines, FFileId, Body.DelLo, Body.DelHi, '', FName, FImplStart);
    AddLineEdit(tekInsertLines, FTargetId, Tgt.BodyAnchor - 1, 0,
      Block(Tgt, Tgt.BodyAnchor - 1, LinesOf(Src, Body.TextLo, Body.TextHi)), FirstWord(Tgt.Trimmed(Tgt.BodyAnchor)),
      Tgt.BodyAnchor);
  end;
end;

{ Drops the needs a uses clause already meets; turns the rest into edits, one per unit and section. }
procedure TMovePlanner.PlanUses(var pPlan: TMoveMemberPlan);
begin
  var Kept:= TList<TNeed>.Create;
  try
    for var N in FNeeds do
    begin
      var U:= UnitText(N.FileId);
      var Have:= '';
      for var R in U.UsesRows do
        if (if N.UnitFileId = 0 then SameLibraryUnit(R.UnitName, N.UnitName) else SameText(R.UnitName, N.UnitName)) and
          ((Have = '') or (R.Section <> CImpl)) then Have:= R.Section;
      if Have = '' then Kept.Add(N)
      else if (N.Section = CIntf) and (Have = CImpl) then
        Refuse(mmrUnparsedSite, '%s uses %s in its implementation section; the move needs it in the interface',
          [ExtractFileName(U.Path), N.UnitName]);
    end;
    Kept.Sort(TComparer<TNeed>.Construct(
      function(const pA, pB: TNeed): Integer
      begin
        Result:= CompareText(ExtractFileName(UnitText(pA.FileId).Path), ExtractFileName(UnitText(pB.FileId).Path));
        if Result = 0 then Result:= CompareText(pA.Section, pB.Section);
        if Result = 0 then Result:= CompareText(pA.UnitName, pB.UnitName);
      end));
    FNeeds.Clear;
    FNeeds.AddRange(Kept);
  finally
    Kept.Free;
  end;
  var I:= 0;
  while I < FNeeds.Count do
  begin
    var First:= FNeeds[I];
    var Names: TArray<string>:= nil;
    while (I < FNeeds.Count) and (FNeeds[I].FileId = First.FileId) and (FNeeds[I].Section = First.Section) do
    begin
      Names:= Names + [FNeeds[I].UnitName];
      var A: TMoveMemberUsesAdd;
      A.FilePath:= UnitText(First.FileId).Path;
      A.Section:= First.Section;
      A.UnitName:= FNeeds[I].UnitName;
      pPlan.UsesAdded:= pPlan.UsesAdded + [A];
      Inc(I);
    end;
    var U:= UnitText(First.FileId);
    var Last:= Default(TUseRow);
    var HaveLast:= False;
    var Included:= False;
    for var R in U.UsesRows do
      if R.Section = First.Section then
        if R.FromInclude then Included:= True
        else if (not HaveLast) or (R.EndLine > Last.EndLine) or ((R.EndLine = Last.EndLine) and (R.EndCol > Last.EndCol)) then
        begin
          Last:= R;
          HaveLast:= True;
        end;
    var Joined:= string.Join(', ', Names);
    if HaveLast then
      AddInLineInsert(First.FileId, Last.EndLine, Last.EndCol, ', ' + Joined)
    else if Included or (First.Section = CProgram) then
      Refuse(mmrUnparsedSite, '%s: its %s uses clause is not in the unit text (include) or missing', [ExtractFileName(U.Path),
        First.Section])
    else
    begin
      var Anchor:= if First.Section = CIntf then U.IntfLine else U.ImplLine;
      if Anchor = 0 then
        Refuse(mmrUnparsedSite, '%s: no %s line for a new uses clause', [ExtractFileName(U.Path), First.Section]);
      AddLineEdit(tekInsertLines, First.FileId, Anchor, 0, CCrLf + 'uses ' + Joined + ';', First.Section, Anchor);
    end;
  end;
end;

{ Adds the edge pFrom -> pTo to a uses graph once. }
procedure AddGraphEdge(pGraph: TObjectDictionary<Int64, TList<Int64>>; pFrom, pTo: Int64);
begin
  var L: TList<Int64>;
  if not pGraph.TryGetValue(pFrom, L) then
  begin
    L:= TList<Int64>.Create;
    pGraph.Add(pFrom, L);
  end;
  if not L.Contains(pTo) then L.Add(pTo);
end;

{ A planned interface uses entry X -> Y closes a cycle when Y already reaches X through interface uses. }
procedure TMovePlanner.CheckCycles;
begin
  var Graph:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  try
    var Q:= Query('SELECT file_id, target_file_id FROM unit_uses WHERE section = ''interface'' AND ' +
      'target_file_id IS NOT NULL ORDER BY file_id, start_line', []);
    try
      while not Q.Eof do
      begin
        AddGraphEdge(Graph, Q.Fields[0].AsLargeInt, Q.Fields[1].AsLargeInt);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    for var N in FNeeds do
      if (N.Section = CIntf) and (N.UnitFileId > 0) then AddGraphEdge(Graph, N.FileId, N.UnitFileId);
    for var N in FNeeds do
    begin
      if (N.Section <> CIntf) or (N.UnitFileId = 0) then Continue;
      { breadth-first from the needed unit back to the one that needs it }
      var Parent:= TDictionary<Int64, Int64>.Create;
      var Queue:= TQueue<Int64>.Create;
      try
        Parent.Add(N.UnitFileId, 0);
        Queue.Enqueue(N.UnitFileId);
        while Queue.Count > 0 do
        begin
          var At:= Queue.Dequeue;
          var Next: TList<Int64>;
          if not Graph.TryGetValue(At, Next) then Continue;
          for var T in Next do
          begin
            if T = N.FileId then
            begin
              var Chain:= UnitName(N.FileId);
              var Back: TArray<string>:= [];
              var C:= At;
              while C <> 0 do
              begin
                Back:= [UnitName(C)] + Back;
                C:= Parent[C];
              end;
              Refuse(mmrUsesCycle, '%s would need %s in its interface uses: %s -> %s -> %s (E2047)',
                [UnitName(N.FileId), N.UnitName, Chain, string.Join(' -> ', Back), Chain]);
            end;
            if not Parent.ContainsKey(T) then
            begin
              Parent.Add(T, At);
              Queue.Enqueue(T);
            end;
          end;
        end;
      finally
        Queue.Free;
        Parent.Free;
      end;
    end;
  finally
    Graph.Free;
  end;
end;

procedure TMovePlanner.CheckRootsAndFresh;
begin
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var E in FEdits do
    begin
      var Key:= LowerCase(E.FilePath);
      if Seen.ContainsKey(Key) then Continue;
      Seen.Add(Key, True);
      if Length(FReq.Roots) > 0 then
      begin
        var Inside:= False;
        for var R in FReq.Roots do
          if StartsText(IncludeTrailingPathDelimiter(ExpandFileName(R)), ExpandFileName(E.FilePath)) then Inside:= True;
        if not Inside then
          Refuse(mmrCallerOutsideIndex, '%s lies outside the roots the plan may edit', [ExtractFileName(E.FilePath)]);
      end;
      if not IsFileCurrent(FStore, E.FilePath) then
        Refuse(mmrStaleFile, '%s changed since it was indexed; reindex, then plan again', [ExtractFileName(E.FilePath)]);
    end;
  finally
    Seen.Free;
  end;
end;

procedure TMovePlanner.Run(var pPlan: TMoveMemberPlan);
begin
  if (Trim(FReq.Symbol) = '') or (Trim(FReq.TargetUnit) = '') then
    Refuse(mmrBadRequest, 'a symbol and a target unit are both required', []);
  FindSymbol;
  pPlan.Kind:= FKind;
  FindTargetUnit;
  CheckShape;
  CheckClash;
  CollectDependencies;
  CollectUsers;
  CheckUnresolvedAndDfm;
  CheckUnreadUses;
  PlanMove;
  CheckUnreadParts;   { behind PlanMove, which names the directive when the meaning of the text changes }
  PlanUses(pPlan);
  CheckCycles;
  CheckRootsAndFresh;
  FEdits.Sort(TComparer<TTextEdit>.Construct(
    function(const pA, pB: TTextEdit): Integer
    begin
      Result:= CompareText(ExtractFileName(pA.FilePath), ExtractFileName(pB.FilePath));
      if Result = 0 then Result:= pA.Line - pB.Line;
      if Result = 0 then Result:= pA.Col - pB.Col;
    end));
  pPlan.Edits:= FEdits.ToArray;
end;

{ Another planner's needs through PlanUses and CheckCycles; the edits are appended to the plan's. }
procedure TMovePlanner.PlanNeeds(const pNeeds: TArray<TMoveMemberNeed>; var pPlan: TMoveMemberPlan);
begin
  for var N in pNeeds do
    AddNeed(N.FileId, N.UnitName, N.UnitFileId, N.Section);
  var Added: TMoveMemberPlan:= Default(TMoveMemberPlan);
  PlanUses(Added);
  CheckCycles;
  pPlan.UsesAdded:= pPlan.UsesAdded + Added.UsesAdded;
  pPlan.Edits:= pPlan.Edits + FEdits.ToArray;
end;

procedure PlanMoveMemberUses(const pStore: ISymbolStore; const pNeeds: TArray<TMoveMemberNeed>;
  var pPlan: TMoveMemberPlan);
begin
  if Length(pNeeds) = 0 then Exit;
  var Req:= Default(TMoveMemberRequest);
  Req.Symbol:= pPlan.Symbol;
  var Planner:= TMovePlanner.Create(pStore, Req);
  try
    try
      Planner.PlanNeeds(pNeeds, pPlan);
    except
      on E: EMmRefused do
      begin
        pPlan.Refusal:= E.Why;
        pPlan.Reason:= E.Message;
      end;
    end;
  finally
    Planner.Free;
  end;
end;

function PlanMoveMember(const pStore: ISymbolStore; const pRequest: TMoveMemberRequest): TMoveMemberPlan;
begin
  Result:= Default(TMoveMemberPlan);
  Result.Symbol:= pRequest.Symbol;
  Result.TargetUnit:= pRequest.TargetUnit;
  if (pStore = nil) or (pStore is not TSQLiteSymbolStore) then
  begin
    Result.Refusal:= mmrNoTarget;
    Result.Reason:= 'no SQLite index';
    Exit;
  end;
  var Planner:= TMovePlanner.Create(pStore, pRequest);
  try
    try
      Planner.Run(Result);
    except
      on E: EMmRefused do
      begin
        Result.Refusal:= E.Why;
        Result.Reason:= E.Message;
        Result.Edits:= nil;
        Result.UsesAdded:= nil;
      end;
    end;
  finally
    Planner.Free;
  end;
end;

function RenderMoveMemberPlan(const pPlan: TMoveMemberPlan): string;
begin
  var Lines: TArray<string>:= [if pPlan.TargetClass = '' then Format('move-member %s -> %s', [pPlan.Symbol, pPlan.TargetUnit])
    else Format('move-member %s -> class %s', [pPlan.Symbol, pPlan.TargetClass])];
  if pPlan.Refused then
    Lines:= Lines + [Format('refused: %s: %s', [MoveMemberRefusalCode(pPlan.Refusal), pPlan.Reason])]
  else
  begin
    Lines:= Lines + ['kind: ' + pPlan.Kind];
    if pPlan.Mode <> '' then Lines:= Lines + ['mode: ' + pPlan.Mode];
    if pPlan.Visibility <> '' then Lines:= Lines + ['visibility: ' + pPlan.Visibility];
    for var A in pPlan.UsesAdded do
      Lines:= Lines + [Format('uses: %s %s +%s', [ExtractFileName(A.FilePath), A.Section, A.UnitName])];
    for var E in pPlan.Edits do
      case E.Kind of
        tekDeleteLines: Lines:= Lines + [Format('delete %s:%d-%d', [ExtractFileName(E.FilePath), E.Line, E.EndLine])];
        tekInsertLines: Lines:= Lines + [Format('insert %s:after %d "%s"', [ExtractFileName(E.FilePath), E.Line,
          E.Text.Replace(CCrLf, CNewLine)])];
        tekReplaceLines: Lines:= Lines + [Format('replace %s:%d-%d "%s"', [ExtractFileName(E.FilePath), E.Line, E.EndLine,
          E.Text.Replace(CCrLf, CNewLine)])];
      else
        Lines:= Lines + [Format('insert %s:%d:%d "%s"', [ExtractFileName(E.FilePath), E.Line, E.Col, E.Text])];
      end;
  end;
  Result:= string.Join(CCrLf, Lines);
end;

end.
