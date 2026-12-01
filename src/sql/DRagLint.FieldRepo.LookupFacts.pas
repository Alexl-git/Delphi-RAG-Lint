unit DRagLint.FieldRepo.LookupFacts;

{ drag-lint 1.62 -- the index facts lookup source resolution needs (contract 2026-12-01-contracts-162.md section 2.4).
  Owned by lane LOOKUP-RES; lane LOOKUP-SPEC wrote this scaffold (commit 1). TIndexLookupFacts is the ONLY unit that
  reads the index for the resolver; the tests use a fake ILookupFacts. }

interface

uses
  DRagLint.FieldRepo.LookupTier;

type
  /// <summary>One place in the code that names a lookup holder (a field, a component, a module).</summary>
  TLookupMention = record
    /// <summary>The source file.</summary>
    FileName: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>The member reached through the mention; '' = a bare mention.</summary>
    Member: string;
    /// <summary>A bare mention: 'assign:<member>', 'arg:<callee>', 'with', 'other'.</summary>
    Context: string;
    /// <summary>Qualified name of the enclosing routine.</summary>
    Routine: string;
    /// <summary>Calls: the argument count; -1 = not known.</summary>
    ArgCount: Integer;
  end;

  /// <summary>One DFM root of the project: data module, frame or form.</summary>
  TLookupModule = record
    /// <summary>The DFM file.</summary>
    DfmFile: string;
    /// <summary>The unit that declares the root class.</summary>
    UnitName: string;
    /// <summary>The root component name.</summary>
    RootName: string;
    /// <summary>The root class.</summary>
    RootClass: string;
    /// <summary>'datamodule', 'frame' or 'form'.</summary>
    Kind: string;
    /// <summary>The global variable named like the root; '' = none.</summary>
    GlobalVar: string;
    /// <summary>Constructions outside the .dpr; -1 = not known.</summary>
    CreateSites: Integer;
    /// <summary>CreateForm order in the .dpr; -1 = not known / not auto-created.</summary>
    DprOrdinal: Integer;
  end;

  /// <summary>A call that loads a table into a code-held dataset (spec O6 / S1).</summary>
  TLookupLoadCall = record
    /// <summary>The dataset field the call fills.</summary>
    FieldQName: string;
    /// <summary>The table literal; '' = not a literal.</summary>
    Table: string;
    /// <summary>True when the WHERE argument is the empty literal.</summary>
    WhereIsEmptyLiteral: Boolean;
    /// <summary>False = the index cannot tell (X6-6).</summary>
    WhereKnown: Boolean;
    /// <summary>True when the loader was auto-detected, not named in the settings.</summary>
    RolesGuessed: Boolean;
    /// <summary>The source file of the call.</summary>
    FileName: string;
    /// <summary>1-based line of the call.</summary>
    Line: Integer;
  end;

  /// <summary>The index facts the lookup resolver reads (spec 7.1).</summary>
  /// <remarks>Implementations read only; never write. Not thread-safe.</remarks>
  ILookupFacts = interface
    ['{AEB7F38C-67AD-4328-8E66-4611167B323C}']
    /// <summary>True when a project index is open.</summary>
    /// <returns>False for TNoLookupFacts.</returns>
    function HasIndex: Boolean;
    /// <summary>'' or 'index: none -- ...' / 'index is older than &lt;file&gt;'.</summary>
    /// <returns>The note printed under the lookups.</returns>
    function IndexNote: string;
    /// <summary>Every DFM root of the project.</summary>
    /// <returns>One entry per DFM.</returns>
    function Modules: TArray<TLookupModule>;
    /// <summary>Does a unit use another one?</summary>
    /// <param name="pUnitFile">The using unit's file.</param>
    /// <param name="pUnitName">The used unit's name.</param>
    /// <returns>True when pUnitFile names pUnitName in a uses clause.</returns>
    function UnitUses(const pUnitFile, pUnitName: string): Boolean;
    /// <summary>The Pascal field of a DFM component.</summary>
    /// <param name="pDfmFile">The DFM file.</param>
    /// <param name="pComponent">The component name.</param>
    /// <returns>The field's qualified name; '' = none.</returns>
    function FieldOfComponent(const pDfmFile, pComponent: string): string;
    /// <summary>Every reference to a field, project-wide.</summary>
    /// <param name="pFieldQName">The field's qualified name.</param>
    /// <returns>The mentions.</returns>
    function Mentions(const pFieldQName: string): TArray<TLookupMention>;
    /// <summary>Unresolved mentions of a component name (S-NAME, S-FIND).</summary>
    /// <param name="pComponent">The component name.</param>
    /// <returns>The mentions.</returns>
    function UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
    /// <summary>The event handlers a DFM assigns to a component.</summary>
    /// <param name="pDfmFile">The DFM file.</param>
    /// <param name="pComponent">The component name.</param>
    /// <returns>Routine qualified names.</returns>
    function EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
    /// <summary>What a handler does through its dataset parameter.</summary>
    /// <param name="pRoutine">The handler's qualified name.</param>
    /// <returns>The mentions.</returns>
    function HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
    /// <summary>Code-held datasets loaded with a table (O6 / S1).</summary>
    /// <param name="pTable">The table name.</param>
    /// <returns>The load calls.</returns>
    function CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
    /// <summary>Writes to a field (assignments, constructor writes).</summary>
    /// <param name="pFieldQName">The field's qualified name.</param>
    /// <returns>The mentions.</returns>
    function FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
    /// <summary>Where a field is declared.</summary>
    /// <param name="pFieldQName">The field's qualified name.</param>
    /// <param name="pUnitFile">The declaring unit's file.</param>
    /// <param name="pLine">The 1-based declaration line.</param>
    /// <returns>False when the index has no declaration.</returns>
    function FieldDeclaration(const pFieldQName: string; out pUnitFile: string; out pLine: Integer): Boolean;
    /// <summary>Is a dl:ok marker for a rule on a line?</summary>
    /// <param name="pUnitFile">The unit file.</param>
    /// <param name="pLine">The 1-based line.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>True when the marker is there.</returns>
    function HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
    /// <summary>Is the index older than a file?</summary>
    /// <param name="pFile">The file.</param>
    /// <returns>True when the file changed after it was indexed.</returns>
    function IsStale(const pFile: string): Boolean;
  end;

  /// <summary>ILookupFacts over a project index + the platform library, opened read-only.</summary>
  /// <remarks>Scaffold: every query answers empty / False. LOOKUP-RES fills the bodies.</remarks>
  TIndexLookupFacts = class(TInterfacedObject, ILookupFacts)
  strict private
    FDbs: TArray<string>;
    FSettings: TLookupSettings;
  public
    /// <summary>Opens the index files read-only.</summary>
    /// <param name="pDbs">Project DB + platform library, as IndexedBdeClasses in DRagLint.CLI.RepoDfmWrite resolves
    /// them.</param>
    /// <param name="pSettings">The project's lookup settings (loaders, load commands).</param>
    constructor Create(const pDbs: TArray<string>; const pSettings: TLookupSettings);
    /// <inheritdoc/>
    function HasIndex: Boolean;
    /// <inheritdoc/>
    function IndexNote: string;
    /// <inheritdoc/>
    function Modules: TArray<TLookupModule>;
    /// <inheritdoc/>
    function UnitUses(const pUnitFile, pUnitName: string): Boolean;
    /// <inheritdoc/>
    function FieldOfComponent(const pDfmFile, pComponent: string): string;
    /// <inheritdoc/>
    function Mentions(const pFieldQName: string): TArray<TLookupMention>;
    /// <inheritdoc/>
    function UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
    /// <inheritdoc/>
    function EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
    /// <inheritdoc/>
    function HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
    /// <inheritdoc/>
    function CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
    /// <inheritdoc/>
    function FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
    /// <inheritdoc/>
    function FieldDeclaration(const pFieldQName: string; out pUnitFile: string; out pLine: Integer): Boolean;
    /// <inheritdoc/>
    function HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
    /// <inheritdoc/>
    function IsStale(const pFile: string): Boolean;
  end;

  /// <summary>ILookupFacts when there is no index: HasIndex = False, every query empty.</summary>
  TNoLookupFacts = class(TInterfacedObject, ILookupFacts)
  public
    /// <inheritdoc/>
    function HasIndex: Boolean;
    /// <inheritdoc/>
    function IndexNote: string;
    /// <inheritdoc/>
    function Modules: TArray<TLookupModule>;
    /// <inheritdoc/>
    function UnitUses(const pUnitFile, pUnitName: string): Boolean;
    /// <inheritdoc/>
    function FieldOfComponent(const pDfmFile, pComponent: string): string;
    /// <inheritdoc/>
    function Mentions(const pFieldQName: string): TArray<TLookupMention>;
    /// <inheritdoc/>
    function UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
    /// <inheritdoc/>
    function EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
    /// <inheritdoc/>
    function HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
    /// <inheritdoc/>
    function CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
    /// <inheritdoc/>
    function FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
    /// <inheritdoc/>
    function FieldDeclaration(const pFieldQName: string; out pUnitFile: string; out pLine: Integer): Boolean;
    /// <inheritdoc/>
    function HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
    /// <inheritdoc/>
    function IsStale(const pFile: string): Boolean;
  end;

implementation

const
  NO_INDEX_NOTE = 'index: none -- the holders are proved from the DFM files only';
  SCAFFOLD_NOTE = 'index: lookup facts are not built yet';

{ TIndexLookupFacts }

constructor TIndexLookupFacts.Create(const pDbs: TArray<string>; const pSettings: TLookupSettings);
begin
  inherited Create;
  FDbs:= pDbs;
  FSettings:= pSettings;
end;

function TIndexLookupFacts.HasIndex: Boolean;
begin
  Result:= Length(FDbs) > 0;
end;

function TIndexLookupFacts.IndexNote: string;
begin
  Result:= SCAFFOLD_NOTE;
end;

function TIndexLookupFacts.Modules: TArray<TLookupModule>;
begin
  Result:= nil;
end;

function TIndexLookupFacts.UnitUses(const pUnitFile, pUnitName: string): Boolean;
begin
  Result:= False;
end;

function TIndexLookupFacts.FieldOfComponent(const pDfmFile, pComponent: string): string;
begin
  Result:= '';
end;

function TIndexLookupFacts.Mentions(const pFieldQName: string): TArray<TLookupMention>;
begin
  Result:= nil;
end;

function TIndexLookupFacts.UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
begin
  Result:= nil;
end;

function TIndexLookupFacts.EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
begin
  Result:= nil;
end;

function TIndexLookupFacts.HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
begin
  Result:= nil;
end;

function TIndexLookupFacts.CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
begin
  Result:= nil;
end;

function TIndexLookupFacts.FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
begin
  Result:= nil;
end;

function TIndexLookupFacts.FieldDeclaration(const pFieldQName: string; out pUnitFile: string;
  out pLine: Integer): Boolean;
begin
  pUnitFile:= '';
  pLine:= 0;
  Result:= False;
end;

function TIndexLookupFacts.HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
begin
  Result:= False;
end;

function TIndexLookupFacts.IsStale(const pFile: string): Boolean;
begin
  Result:= False;
end;

{ TNoLookupFacts }

function TNoLookupFacts.HasIndex: Boolean;
begin
  Result:= False;
end;

function TNoLookupFacts.IndexNote: string;
begin
  Result:= NO_INDEX_NOTE;
end;

function TNoLookupFacts.Modules: TArray<TLookupModule>;
begin
  Result:= nil;
end;

function TNoLookupFacts.UnitUses(const pUnitFile, pUnitName: string): Boolean;
begin
  Result:= False;
end;

function TNoLookupFacts.FieldOfComponent(const pDfmFile, pComponent: string): string;
begin
  Result:= '';
end;

function TNoLookupFacts.Mentions(const pFieldQName: string): TArray<TLookupMention>;
begin
  Result:= nil;
end;

function TNoLookupFacts.UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
begin
  Result:= nil;
end;

function TNoLookupFacts.EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
begin
  Result:= nil;
end;

function TNoLookupFacts.HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
begin
  Result:= nil;
end;

function TNoLookupFacts.CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
begin
  Result:= nil;
end;

function TNoLookupFacts.FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
begin
  Result:= nil;
end;

function TNoLookupFacts.FieldDeclaration(const pFieldQName: string; out pUnitFile: string;
  out pLine: Integer): Boolean;
begin
  pUnitFile:= '';
  pLine:= 0;
  Result:= False;
end;

function TNoLookupFacts.HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
begin
  Result:= False;
end;

function TNoLookupFacts.IsStale(const pFile: string): Boolean;
begin
  Result:= False;
end;

end.
