unit DRagLint.FieldRepo.LookupFacts;

{ drag-lint 1.62 -- the index facts lookup source resolution needs (contract 2026-12-01-contracts-162.md section 2.4).
  Owned by lane LOOKUP-RES; lane LOOKUP-SPEC wrote this scaffold (commit 1). TIndexLookupFacts is the ONLY unit that
  reads the index for the resolver; the tests use a fake ILookupFacts. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.Analysis.V163Facts,  // dl:ok uses-global-census@9c1f -- the 1.63 fact-kind const travels with the V163Facts readers it is read through
  DRagLint.FieldRepo.LookupTier;

type
  /// <summary>One place in the code that names a lookup holder (a field, a component, a module).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupFacts.pas) ?, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.FieldWrites (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HandlerMentions (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.MemberMentions (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.UnresolvedMentions (DRagLint.FieldRepo.LookupFacts.pas) (+8 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.LookupFacts, DRagLint.FieldRepo.LookupSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
    /// <summary>1.63 X6-1: how the code uses Member -- 'read', 'write', 'readwrite', 'var', 'addr', '?'; '' = not
    /// recorded (no member, or an index without the 1.63 facts).</summary>
    Access: string;
    /// <summary>1.63 X6-3: the folded string the mention's statement assigns to `&lt;mention&gt;.SQL.Text`; valid
    /// only when CodeSqlKnown.</summary>
    CodeSql: string;
    /// <summary>1.63 X6-3: True when the index folded the whole right side of a `.SQL.Text :=` on this mention's
    /// line (member_string_writes.complete = 1).</summary>
    CodeSqlKnown: Boolean;
  end;

  /// <summary>One DFM root of the project: data module, frame or form.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupFacts.pas) ?, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Modules (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.Modules (DRagLint.FieldRepo.LookupFacts.pas) ?, DRagLint.FieldRepo.LookupLocal.FindModule (DRagLint.FieldRepo.LookupLocal.pas) ?, DRagLint.Lint.LookupSourceFiltered.CollectLookupSourceFiltered (DRagLint.Lint.LookupSourceFiltered.pas) ? (+2 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.LookupFacts, DRagLint.FieldRepo.LookupLocal, DRagLint.FieldRepo.LookupSource, DRagLint.Lint.LookupSourceFiltered</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupFacts.pas) ?, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets (DRagLint.FieldRepo.LookupFacts.pas) ?, DRagLint.FieldRepo.LookupSource.CodeCandidates (DRagLint.FieldRepo.LookupSource.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.LookupFacts, DRagLint.FieldRepo.LookupSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
    /// <summary>The loader routine's bare name (the callee of the call); passing the field to it is the load.</summary>
    Loader: string;
  end;

  /// <summary>The index facts the lookup resolver reads (spec 7.1).</summary>
  /// <remarks>
  /// Implementations read only; never write. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupFacts.pas), declaration (DRagLint.FieldRepo.LookupLocal.pas), DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.FieldRepo.LookupLocal.ChooseTarget (DRagLint.FieldRepo.LookupLocal.pas), DRagLint.FieldRepo.LookupLocal.FindModule (DRagLint.FieldRepo.LookupLocal.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupFacts, DRagLint.FieldRepo.LookupLocal, DRagLint.FieldRepo.LookupSource</para>
  /// <para>Implemented by: TIndexLookupFacts, TNoLookupFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ILookupFacts = interface
    ['{AEB7F38C-67AD-4328-8E66-4611167B323C}']
    /// <summary>True when a project index is open.</summary>
    /// <returns>False for TNoLookupFacts.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.FieldRepo.LookupSource.CodeCandidates (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.CodeProof (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.HoldersOfTable (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.ModuleCandidates (DRagLint.FieldRepo.LookupSource.pas) (+1 more)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasIndex: Boolean;
    /// <summary>'' or 'index: none -- ...' / 'index is older than &lt;file&gt;'.</summary>
    /// <returns>The note printed under the lookups.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.FieldRepo.LookupSource.ResolveLookupSource (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexNote: string;
    /// <summary>Every DFM root of the project.</summary>
    /// <returns>One entry per DFM.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupLocal.FindModule (DRagLint.FieldRepo.LookupLocal.pas), DRagLint.FieldRepo.LookupSource.ModuleCandidates (DRagLint.FieldRepo.LookupSource.pas), DRagLint.Lint.LookupSourceFiltered.CollectLookupSourceFiltered (DRagLint.Lint.LookupSourceFiltered.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Modules: TArray<TLookupModule>;
    /// <summary>Does a unit use another one?</summary>
    /// <param name="pUnitFile">The using unit's file.</param>
    /// <param name="pUnitName">The used unit's name.</param>
    /// <returns>True when pUnitFile names pUnitName in a uses clause.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupLocal.PlanOf (DRagLint.FieldRepo.LookupLocal.pas), DRagLint.FieldRepo.LookupSource.ModuleCandidates (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitUses(const pUnitFile, pUnitName: string): Boolean;
    /// <summary>The Pascal field of a DFM component.</summary>
    /// <param name="pDfmFile">The DFM file.</param>
    /// <param name="pComponent">The component name.</param>
    /// <returns>The field's qualified name; '' = none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.CodeProof (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.ReviewOf (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldOfComponent(const pDfmFile, pComponent: string): string;
    /// <summary>Every reference to a field, project-wide.</summary>
    /// <param name="pFieldQName">The field's qualified name.</param>
    /// <returns>The mentions.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.CodeProof (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Mentions(const pFieldQName: string): TArray<TLookupMention>;
    /// <summary>Unresolved mentions of a component name (S-NAME, S-FIND).</summary>
    /// <param name="pComponent">The component name.</param>
    /// <returns>The mentions.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.CodeProof (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
    /// <summary>The event handlers a DFM assigns to a component.</summary>
    /// <param name="pDfmFile">The DFM file.</param>
    /// <param name="pComponent">The component name.</param>
    /// <returns>Routine qualified names.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.CodeProof (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
    /// <summary>What a handler does through its dataset parameter.</summary>
    /// <param name="pRoutine">The handler's qualified name.</param>
    /// <returns>The mentions.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.CodeProof (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
    /// <summary>Code-held datasets loaded with a table (O6 / S1).</summary>
    /// <param name="pTable">The table name.</param>
    /// <returns>The load calls.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.CodeCandidates (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
    /// <summary>Writes to a field (assignments, constructor writes).</summary>
    /// <param name="pFieldQName">The field's qualified name.</param>
    /// <returns>The mentions.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.CodeCandidates (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
    /// <summary>Where a field is declared.</summary>
    /// <param name="pFieldQName">The field's qualified name.</param>
    /// <param name="pUnitFile">The declaring unit's file.</param>
    /// <param name="pLine">The 1-based declaration line.</param>
    /// <returns>False when the index has no declaration.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.ReviewOf (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldDeclaration(const pFieldQName: string; out pUnitFile: string; out pLine: Integer): Boolean;
    /// <summary>Is a dl:ok marker for a rule on a line?</summary>
    /// <param name="pUnitFile">The unit file.</param>
    /// <param name="pLine">The 1-based line.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>True when the marker is there.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.ReviewOf (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
    /// <summary>Is the index older than a file?</summary>
    /// <param name="pFile">The file.</param>
    /// <returns>True when the file changed after it was indexed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupSource.CodeProof (DRagLint.FieldRepo.LookupSource.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsStale(const pFile: string): Boolean;
  end;

  /// <summary>ILookupFacts over a project index + the platform library, opened read-only.</summary>
  /// <remarks>
  /// Reads the FIRST database of pDbs (the project index); the platform library is not needed by any fact
  /// (a data module / frame is recognised by its direct project ancestor chain). Facts the 1.61 index holds (T0 of
  /// lane LOOKUP-RES): refs + ref_receivers (members), data_flows (assignments, Assigned, CreateForm order, loader
  /// arguments), call_literal_args (literal arguments incl. the empty string, FindComponent), dfm_objects /
  /// dfm_properties (roots, events), type_ancestors, unit_uses, files.mtime_unix. 1.63 (LK-PROOF K6), only when
  /// TV163FactReader.HasV163Facts says the index carries them: refs.access_mode of the member (X6-1, Access),
  /// member_string_writes on a `.SQL.Text :=` line (X6-3, CodeSql), call_arg_counts of an Open (X6-5; without a row,
  /// and on an older index, the source line tells), string_exprs (X6-2: the TABLE= / WHERE= roles of an
  /// auto-detected loader). Loaders: the ones NAMED in fieldrepo.lookup.loaders, plus every routine that references
  /// a fieldrepo.lookup.load_commands value and calls LoadFromStream on exactly one of its parameters (auto-detected:
  /// roles proved by X6-2, else guessed -- RolesGuessed). The connection opens on first use and stays open until the
  /// object is freed. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.Lint.LookupSourceFiltered.CollectLookupSourceFiltered (DRagLint.Lint.LookupSourceFiltered.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.Lint.LookupSourceFiltered</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndexLookupFacts = class(TInterfacedObject, ILookupFacts)  // dl:ok high-response@52f2 -- the class IS the index-facts surface of the lookup resolver (holders, code proof, reachability); its response set is the SQL and the per-fact readers
  strict private
    FDbs: TArray<string>;
    FSettings: TLookupSettings;
    FConn: TFDConnection;
    FModules: TArray<TLookupModule>;
    FModulesRead: Boolean;
    FMinExtractor: string;
    FV163: TV163FactReader;
    /// <returns><!-- drag-lint:auto -->TFDConnection -- Observed: FConn.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasFacts (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>Calls: DRagLint.Storage.FileMembership.ConnectReadOnly</para>
    /// <para>Reads: FConn, FDbs   Writes: FConn</para>
    /// <para>Owns returned: borrowed</para>
    /// <seealso cref="DRagLint.Storage.FileMembership.ConnectReadOnly"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Destroy"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Conn: TFDConnection;
    /// <summary><!-- drag-lint:auto sum -->The 1.63 facts are read only from an index
    /// whose extractor wrote them (R1 c): an older index answers as 1.62.</summary>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; FV163.HasV163Facts.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.LoaderSettings (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.MemberMentions (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>Calls: DRagLint.Analysis.V163Facts.TV163FactReader.Create, DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex</para>
    /// <para>Reads: FV163, FMinExtractor   Writes: FV163</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Create"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasFacts: Boolean;
    /// <summary><!-- drag-lint:auto sum -->The loaders named in the settings (roles
    /// given) and the auto-detected ones (spec 2.4): a routine that references a load
    /// command and calls LoadFromStream on exactly one of its parameters. Their TABLE= /
    /// WHERE= roles are proved by X6-2 when the index holds string_exprs, else guessed
    /// (the first other string parameter; the parameter whose name contains 'Where').
    /// pGuessed[i] = the roles of Result[i] are guessed.</summary>
    /// <param name="pGuessed"><!-- drag-lint:auto type -->out TArray&lt;Boolean&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLookupLoaderSetting&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>Calls: ContainsText, Default, DRagLint.Analysis.V163Facts.TV163FactReader.ParamAfterMarker, DRagLint.FieldRepo.LookupFacts.BareRoutine, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasFacts, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarStr, SameText, StrToInt, UpperCase</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 72 lines (full implementation)</para>
    /// <para>Reads: FSettings, FV163</para>
    /// <para>SQL: reads REFS, SYMBOLS</para>
    /// <para>Mutates: pGuessed (out)</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.ParamAfterMarker"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.BareRoutine"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasFacts"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LoaderSettings(out pGuessed: TArray<Boolean>): TArray<TLookupLoaderSetting>;
    /// <param name="pSql"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pArgs"><!-- drag-lint:auto type -->const array of Variant</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TArray&lt;Variant&gt;&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.EventHandlers (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.FieldDeclaration (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.FieldOfComponent (DRagLint.FieldRepo.LookupFacts.pas) (+9 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Destroy"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Rows(const pSql: string; const pArgs: array of Variant): TArray<TArray<Variant>>;
    /// <summary><!-- drag-lint:auto sum -->Mention rows: path, line, member, routine, ref
    /// id, bare context.</summary>
    /// <param name="pWhere"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pArgs"><!-- drag-lint:auto type -->const array of Variant</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLookupMention&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HandlerMentions (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Mentions (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.UnresolvedMentions (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>Calls: Default, DRagLint.FieldRepo.LookupFacts.OpenArgCount, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasFacts, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarInt, DRagLint.FieldRepo.LookupFacts.VarStr, SameText</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 51 lines (full implementation)</para>
    /// <para>SQL: reads CALL_ARG_COUNTS, DATA_FLOWS, MEMBER_STRING_WRITES</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.OpenArgCount"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasFacts"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarInt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberMentions(const pWhere: string; const pArgs: array of Variant): TArray<TLookupMention>;
    /// <summary><!-- drag-lint:auto sum -->The kind of a root class: its project ancestor
    /// chain ends in TDataModule / TFrame / anything else.</summary>
    /// <param name="pClass"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: KIND_DATAMODULE; KIND_FRAME;
    /// KIND_FORM.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Modules (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarStr, SameText</para>
    /// <para>SQL: reads SYMBOLS, TYPE_ANCESTORS</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ModuleKind(const pClass: string): string;
    /// <param name="pDfmFile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: if Length(VRows) &gt; 0 then
    /// VarStr(VRows[0][0]).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.EventHandlers (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.FieldOfComponent (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarStr, ExpandFileName</para>
    /// <para>SQL: reads DFM_OBJECTS, FILES</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DfmRootClass(const pDfmFile: string): string;
  public
    /// <summary>Binds the index files; they are opened read-only on first use.</summary>
    /// <param name="pDbs">Project DB + platform library, as IndexedBdeClasses in DRagLint.CLI.RepoDfmWrite resolves
    /// them; only the first is read.</param>
    /// <param name="pSettings">The project's lookup settings (loaders, load commands).</param>
    /// <param name="pMinExtractor">The oldest extractor version whose index carries the 1.63 facts (X6-1 .. X6-5);
    /// '' = V163_FACTS_MIN_EXTRACTOR. An older index answers as 1.62 did (tests pass a lane build's own version).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.Lint.LookupSourceFiltered.CollectLookupSourceFiltered (DRagLint.Lint.LookupSourceFiltered.pas)</para>
    /// <para>constructor</para>
    /// <para>Writes: FDbs, FSettings, FMinExtractor</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Destroy"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.EventHandlers"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pDbs: TArray<string>; const pSettings: TLookupSettings; const pMinExtractor: string = '');
    /// <summary>Closes the index.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FV163, FConn</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.EventHandlers"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary><inheritdoc/></summary>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (Length(FDbs) &gt; 0) and
    /// FileExists(FDbs[0]).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.EventHandlers (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.FieldDeclaration (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.FieldOfComponent (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.FieldWrites (DRagLint.FieldRepo.LookupFacts.pas) (+8 more)</para>
    /// <para>Calls: FileExists</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.HasIndex</para>
    /// <para>Reads: FDbs</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Destroy"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasIndex: Boolean;
    /// <summary><inheritdoc/></summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: if HasIndex then ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.IndexNote</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexNote: string;
    /// <summary><inheritdoc/></summary>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLookupModule&gt; -- Observed: FModules.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: ChangeFileExt, Default, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.ModuleKind, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarStr, SameText</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.Modules</para>
    /// <para>Reads: FModulesRead, FModules   Writes: FModulesRead, FModules</para>
    /// <para>Owns returned: borrowed</para>
    /// <para>SQL: reads DATA_FLOWS, DFM_OBJECTS, FILES, REFS, SYMBOLS</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.ModuleKind"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Modules: TArray<TLookupModule>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pUnitFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pUnitName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, ExpandFileName</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.UnitUses</para>
    /// <para>SQL: reads FILES, UNIT_USES</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitUses(const pUnitFile, pUnitName: string): Boolean;
    /// <summary><inheritdoc/></summary>
    /// <param name="pDfmFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pComponent"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; VarStr(VRows[0][0]).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarStr</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent</para>
    /// <para>SQL: reads SYMBOLS</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldOfComponent(const pDfmFile, pComponent: string): string;
    /// <summary><inheritdoc/></summary>
    /// <param name="pFieldQName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLookupMention&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.MemberMentions</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.Mentions</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.MemberMentions"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Mentions(const pFieldQName: string): TArray<TLookupMention>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pComponent"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLookupMention&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: Default, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.MemberMentions, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarInt, DRagLint.FieldRepo.LookupFacts.VarStr</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.UnresolvedMentions</para>
    /// <para>SQL: reads CALL_LITERAL_ARGS, FILES</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.MemberMentions"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarInt"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pDfmFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pComponent"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarStr, ExpandFileName</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers</para>
    /// <para>SQL: reads DFM_OBJECTS, DFM_PROPERTIES, FILES</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pRoutine"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLookupMention&gt; -- Observed: nil;
    /// [VMention]; MemberMentions('r.symbol_id = :s', [VRows[0][0]]).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: Default, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.MemberMentions, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.HandlerMentions</para>
    /// <para>SQL: reads SYMBOLS</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.MemberMentions"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pTable"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLookupLoadCall&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: Default, DRagLint.FieldRepo.LookupFacts.BareRoutine, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.LoaderSettings, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarInt, DRagLint.FieldRepo.LookupFacts.VarStr, SameText</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets</para>
    /// <para>SQL: reads CALL_LITERAL_ARGS, DATA_FLOWS, FILES, SYMBOLS</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.BareRoutine"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.LoaderSettings"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarInt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pFieldQName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLookupMention&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: Default, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarInt, DRagLint.FieldRepo.LookupFacts.VarStr</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites</para>
    /// <para>SQL: reads FILES, REFS</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarInt"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pFieldQName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pUnitFile"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pLine"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; Length(VRows) = 1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, DRagLint.FieldRepo.LookupFacts.VarInt, DRagLint.FieldRepo.LookupFacts.VarStr</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration</para>
    /// <para>SQL: reads FILES, SYMBOLS</para>
    /// <para>Mutates: pUnitFile (out), pLine (out)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarInt"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.VarStr"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldDeclaration(const pFieldQName: string; out pUnitFile: string; out pLine: Integer): Boolean;
    /// <summary><inheritdoc/></summary>
    /// <param name="pUnitFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pLine"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pRule"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.HasReviewMarker</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Destroy"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.DfmRootClass"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
    /// <summary><inheritdoc/></summary>
    /// <param name="pFile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; (Length(VRows) = 0).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DateTimeToUnix, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows, ExpandFileName, FileExists, Int64</para>
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.IsStale</para>
    /// <para>SQL: reads FILES</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasIndex"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Rows"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Conn"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsStale(const pFile: string): Boolean;
  end;

  /// <summary>ILookupFacts when there is no index: HasIndex = False, every query empty.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.FieldRepo.LookupSource.ResolveLookupSource (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.TableOfRef (DRagLint.FieldRepo.LookupSource.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNoLookupFacts = class(TInterfacedObject, ILookupFacts)
  public
    /// <summary><inheritdoc/></summary>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.HasIndex</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasIndex: Boolean;
    /// <summary><inheritdoc/></summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: NO_INDEX_NOTE.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.IndexNote</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexNote: string;
    /// <summary><inheritdoc/></summary>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLookupModule&gt; -- Observed: nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.Modules</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Modules: TArray<TLookupModule>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pUnitFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pUnitName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.UnitUses</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitUses(const pUnitFile, pUnitName: string): Boolean;
    /// <summary><inheritdoc/></summary>
    /// <param name="pDfmFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pComponent"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldOfComponent</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldOfComponent(const pDfmFile, pComponent: string): string;
    /// <summary><inheritdoc/></summary>
    /// <param name="pFieldQName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLookupMention&gt; -- Observed: nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.Mentions</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Mentions(const pFieldQName: string): TArray<TLookupMention>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pComponent"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLookupMention&gt; -- Observed: nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.UnresolvedMentions</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pDfmFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pComponent"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.EventHandlers</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pRoutine"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLookupMention&gt; -- Observed: nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.HandlerMentions</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pTable"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLookupLoadCall&gt; -- Observed: nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.CodeDatasets</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pFieldQName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLookupMention&gt; -- Observed: nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldWrites</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
    /// <summary><inheritdoc/></summary>
    /// <param name="pFieldQName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pUnitFile"><!-- drag-lint:auto type -->out string</param>
    /// <param name="pLine"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.FieldDeclaration</para>
    /// <para>Mutates: pUnitFile (out), pLine (out)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.HandlerMentions"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FieldDeclaration(const pFieldQName: string; out pUnitFile: string; out pLine: Integer): Boolean;
    /// <summary><inheritdoc/></summary>
    /// <param name="pUnitFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pLine"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pRule"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.HasReviewMarker</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
    /// <summary><inheritdoc/></summary>
    /// <param name="pFile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Implements: DRagLint.FieldRepo.LookupFacts.ILookupFacts.IsStale</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.CodeDatasets"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.EventHandlers"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldDeclaration"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldOfComponent"/>
    /// <seealso cref="DRagLint.FieldRepo.LookupFacts.TNoLookupFacts.FieldWrites"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsStale(const pFile: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Variants,
  Data.DB,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.Phys,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DRagLint.Storage.FileMembership;

const
  NO_INDEX_NOTE = 'index: none -- the holders are proved from the DFM files only';
  KIND_DATAMODULE = 'datamodule';
  KIND_FRAME = 'frame';
  KIND_FORM = 'form';
  MAX_CHAIN = 16;
  UNKNOWN = -1;
  { a loader whose LoadFromStream reaches two parameters: not auto-detected }
  AMBIGUOUS = -2;
  PAS_EXT = '.pas';
  DPR_EXT = '.dpr';
  STALE_SLACK_SECONDS = 2;
  { the members a mention row may carry: the member-access refs chained to it }
  MEMBER_SQL = '(SELECT m.name_text FROM ref_receivers rr JOIN refs m ON m.id = rr.ref_id ' +
    'WHERE rr.receiver_ref_id = r.id AND m.kind = ''member-access'' ORDER BY m.start_col LIMIT 1)';
  { 1.63 X6-1: the access mode of that member (only selected when the column exists) }
  MEMBER_ACCESS_SQL = '(SELECT m.access_mode FROM ref_receivers rr JOIN refs m ON m.id = rr.ref_id ' +
    'WHERE rr.receiver_ref_id = r.id AND m.kind = ''member-access'' ORDER BY m.start_col LIMIT 1)';
  { the column of that member: the position of its call ref (call_arg_counts) }
  MEMBER_COL_SQL = '(SELECT m.start_col FROM ref_receivers rr JOIN refs m ON m.id = rr.ref_id ' +
    'WHERE rr.receiver_ref_id = r.id AND m.kind = ''member-access'' ORDER BY m.start_col LIMIT 1)';
  SQL_TEXT_TAIL = '.SQL.Text';
  { X6-2: the payload keys of the generic table-load route (spec 5.4) }
  TABLE_MARKER = 'TABLE=';
  WHERE_MARKER = 'WHERE=';

function VarStr(const pValue: Variant): string;
begin
  Result := if VarIsNull(pValue) then '' else VarToStr(pValue);
end;

function VarInt(const pValue: Variant): Integer;
begin
  Result := if VarIsNull(pValue) then 0 else Integer(pValue);
end;

{ TIndexLookupFacts }

constructor TIndexLookupFacts.Create(const pDbs: TArray<string>; const pSettings: TLookupSettings;
  const pMinExtractor: string);
begin
  inherited Create;
  FDbs := pDbs;
  FSettings := pSettings;
  FMinExtractor := pMinExtractor;
end;

destructor TIndexLookupFacts.Destroy;
begin
  FV163.Free;
  FConn.Free;
  inherited;
end;

{ The 1.63 facts are read only from an index whose extractor wrote them (R1 c): an older index answers as 1.62. }
function TIndexLookupFacts.HasFacts: Boolean;
begin
  if not HasIndex then
    Exit(False);
  if FV163 = nil then
    FV163 := TV163FactReader.Create(Conn, if FMinExtractor <> '' then FMinExtractor else V163_FACTS_MIN_EXTRACTOR);
  Result := FV163.HasV163Facts;
end;

function TIndexLookupFacts.Conn: TFDConnection;
begin
  if FConn = nil then
  begin
    FConn := TFDConnection.Create(nil);
    ConnectReadOnly(FConn, FDbs[0]);
  end;
  Result := FConn;
end;

function TIndexLookupFacts.Rows(const pSql: string; const pArgs: array of Variant): TArray<TArray<Variant>>;
var
  VQuery: TFDQuery;
  VRow: TArray<Variant>;
  VI: Integer;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := Conn;
    VQuery.SQL.Text := pSql;
    for VI := 0 to High(pArgs) do
      VQuery.Params[VI].Value := pArgs[VI];
    VQuery.Open;
    while not VQuery.Eof do
    begin
      SetLength(VRow, VQuery.FieldCount);
      for VI := 0 to VQuery.FieldCount - 1 do
        VRow[VI] := VQuery.Fields[VI].Value;
      Result := Result + [VRow];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function TIndexLookupFacts.HasIndex: Boolean;
begin
  Result := (Length(FDbs) > 0) and FileExists(FDbs[0]);
end;

function TIndexLookupFacts.IndexNote: string;
begin
  Result := if HasIndex then '' else NO_INDEX_NOTE;
end;

{ The kind of a root class: its project ancestor chain ends in TDataModule / TFrame / anything else. }
function TIndexLookupFacts.ModuleKind(const pClass: string): string;
var
  VName: string;
  VRows: TArray<TArray<Variant>>;
  VDepth: Integer;
begin
  VName := pClass;
  for VDepth := 1 to MAX_CHAIN do
  begin
    if SameText(VName, 'TDataModule') then
      Exit(KIND_DATAMODULE);
    if SameText(VName, 'TFrame') then
      Exit(KIND_FRAME);
    VRows := Rows('SELECT ta.ancestor_name FROM type_ancestors ta JOIN symbols s ON s.id = ta.symbol_id ' +
      'WHERE s.kind = ''class'' AND s.name = :n COLLATE NOCASE ORDER BY ta.ordinal LIMIT 1', [VName]);
    if Length(VRows) = 0 then
      Break;
    VName := VarStr(VRows[0][0]).Substring(VarStr(VRows[0][0]).LastIndexOf('.') + 1);
  end;
  Result := KIND_FORM;
end;

function TIndexLookupFacts.Modules: TArray<TLookupModule>;
var
  VRow, VVar: TArray<Variant>;
  VModule: TLookupModule;
  VOrder: TArray<TArray<Variant>>;
  VI: Integer;
begin
  if FModulesRead or not HasIndex then
    Exit(FModules);
  FModulesRead := True;
  FModules := nil;
  VOrder := Rows('SELECT d.src_name FROM data_flows d WHERE d.dst_kind = ''arg'' AND d.dst_name = ''CreateForm'' ' +
    'AND d.dst_index = 0 ORDER BY d.dst_line', []);
  for VRow in Rows('SELECT f.path, o.name, o.class_name FROM dfm_objects o JOIN files f ON f.id = o.file_id ' +
    'WHERE o.depth = 0 ORDER BY f.path', []) do
  begin
    VModule := Default(TLookupModule);
    VModule.DfmFile := VarStr(VRow[0]);
    VModule.RootName := VarStr(VRow[1]);
    VModule.RootClass := VarStr(VRow[2]);
    VModule.UnitName := TPath.GetFileNameWithoutExtension(VModule.DfmFile);
    VModule.Kind := ModuleKind(VModule.RootClass);
    VModule.GlobalVar := '';
    for VVar in Rows('SELECT s.name FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''var'' ' +
      'AND s.name = :n COLLATE NOCASE AND f.path = :p COLLATE NOCASE', [VModule.RootName,
      ChangeFileExt(VModule.DfmFile, PAS_EXT)]) do
      VModule.GlobalVar := VarStr(VVar[0]);
    VModule.CreateSites := Length(Rows('SELECT r.id FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''call'' ' +
      'AND r.name_text = ''Create'' AND r.receiver_text = :c COLLATE NOCASE AND f.path NOT LIKE ''%' + DPR_EXT + '''',
      [VModule.RootClass]));
    VModule.DprOrdinal := UNKNOWN;
    for VI := 0 to High(VOrder) do
      if SameText(VarStr(VOrder[VI][0]), VModule.RootClass) then
        VModule.DprOrdinal := VI;
    FModules := FModules + [VModule];
  end;
  Result := FModules;
end;

function TIndexLookupFacts.UnitUses(const pUnitFile, pUnitName: string): Boolean;
begin
  Result := HasIndex and (Length(Rows('SELECT u.id FROM unit_uses u JOIN files f ON f.id = u.file_id ' +
    'WHERE f.path = :p COLLATE NOCASE AND u.unit_name = :u COLLATE NOCASE LIMIT 1',
    [ExpandFileName(pUnitFile), pUnitName])) > 0);
end;

function TIndexLookupFacts.DfmRootClass(const pDfmFile: string): string;
var
  VRows: TArray<TArray<Variant>>;
begin
  VRows := Rows('SELECT o.class_name FROM dfm_objects o JOIN files f ON f.id = o.file_id WHERE o.depth = 0 ' +
    'AND f.path = :p COLLATE NOCASE', [ExpandFileName(pDfmFile)]);
  Result := if Length(VRows) > 0 then VarStr(VRows[0][0]) else '';
end;

function TIndexLookupFacts.FieldOfComponent(const pDfmFile, pComponent: string): string;
var
  VClass: string;
  VRows: TArray<TArray<Variant>>;
begin
  Result := '';
  if not HasIndex then
    Exit;
  VClass := DfmRootClass(pDfmFile);
  if VClass = '' then
    Exit;
  VRows := Rows('SELECT s.qualified_name FROM symbols s JOIN symbols c ON c.id = s.parent_id ' +
    'WHERE s.kind = ''field'' AND s.name = :n COLLATE NOCASE AND c.kind = ''class'' AND c.name = :c COLLATE NOCASE',
    [pComponent, VClass]);
  if Length(VRows) = 1 then
    Result := VarStr(VRows[0][0]);
end;

{ An Open whose argument is no literal: call_literal_args has no row, so the source line tells (X6-5). }
function OpenArgCount(const pFile: string; pLine: Integer): Integer;
var
  VLines: TArray<string>;
begin
  Result := UNKNOWN;
  if not FileExists(pFile) then
    Exit;
  VLines := TFile.ReadAllLines(pFile);
  if (pLine < 1) or (pLine > Length(VLines)) then
    Exit;
  { an argument on the next line (`Open(` + line break) is an argument too }
  Result := if TRegEx.IsMatch(VLines[pLine - 1], '\bOpen\s*\(\s*([^)\s]|$)', [roIgnoreCase]) then 1 else 0;
end;

{ Mention rows: path, line, member, routine, ref id, bare context. }
function TIndexLookupFacts.MemberMentions(const pWhere: string; const pArgs: array of Variant): TArray<TLookupMention>;
var
  VRow, VFlow: TArray<Variant>;
  VCount, VSql: TArray<TArray<Variant>>;
  VMention: TLookupMention;
  VFacts: Boolean;
begin
  Result := nil;
  if not HasIndex then
    Exit;
  VFacts := HasFacts;
  for VRow in Rows('SELECT f.path, r.start_line, ' + MEMBER_SQL + ', es.qualified_name, r.name_text, r.symbol_id, r.file_id, ' +
    'r.kind, ' + (if VFacts then MEMBER_ACCESS_SQL else 'NULL') + ', ' + MEMBER_COL_SQL + ' FROM refs r JOIN files f ON ' +
    'f.id = r.file_id LEFT JOIN symbols es ON es.id = r.enclosing_symbol_id WHERE ' + pWhere +
    ' AND r.kind IN (''read'', ''member-access'', ''write'') ORDER BY f.path, r.start_line, r.start_col', pArgs) do
  begin
    VMention := Default(TLookupMention);
    VMention.FileName := VarStr(VRow[0]);
    VMention.Line := VarInt(VRow[1]);
    VMention.Member := VarStr(VRow[2]);
    VMention.Routine := VarStr(VRow[3]);
    VMention.ArgCount := UNKNOWN;
    VMention.Access := VarStr(VRow[8]);
    if SameText(VMention.Member, 'Open') then
    begin
      VCount := nil;
      if VFacts then
        VCount := Rows('SELECT a.arg_count FROM call_arg_counts a WHERE a.file_id = :f AND a.call_line = :l ' +
          'AND a.call_col = :c', [VRow[6], VMention.Line, VRow[9]]);
      { X6-5: the index tells; without its row (or on an older index) the source line does }
      VMention.ArgCount := if Length(VCount) = 1 then VarInt(VCount[0][0]) else OpenArgCount(VMention.FileName, VMention.Line);
    end
    else if VFacts and SameText(VMention.Member, 'SQL') then
    begin
      { X6-3: `<mention>.SQL.Text := <folded string>` on this line }
      VSql := Rows('SELECT w.value, w.complete FROM member_string_writes w WHERE w.file_id = :f AND w.line = :l ' +
        'AND w.name_text = ''Text'' COLLATE NOCASE AND (w.target_text = :t COLLATE NOCASE OR w.target_text LIKE :e)',
        [VRow[6], VMention.Line, VarStr(VRow[4]) + SQL_TEXT_TAIL, '%.' + VarStr(VRow[4]) + SQL_TEXT_TAIL]);
      VMention.CodeSqlKnown := (Length(VSql) = 1) and (VarInt(VSql[0][1]) = 1);
      if VMention.CodeSqlKnown then
        VMention.CodeSql := VarStr(VSql[0][0]);
    end;
    if VMention.Member = '' then
    begin
      VMention.Context := if SameText(VarStr(VRow[7]), 'write') then 'assign:' else 'other';
      for VFlow in Rows('SELECT d.dst_kind, d.dst_name FROM data_flows d WHERE d.file_id = :f AND (d.src_line = :l OR (d.src_line = 0 AND d.dst_line = :l)) ' +
        'AND d.src_name = :n COLLATE NOCASE AND d.dst_kind IN (''write'', ''arg'')', [VRow[6], VMention.Line, VRow[4]]) do
        VMention.Context := (if SameText(VarStr(VFlow[0]), 'write') then 'assign:' else 'arg:') + VarStr(VFlow[1]);
    end;
    Result := Result + [VMention];
  end;
end;

function TIndexLookupFacts.Mentions(const pFieldQName: string): TArray<TLookupMention>;
begin
  Result := MemberMentions('r.symbol_id IN (SELECT id FROM symbols WHERE kind = ''field'' AND qualified_name = :q COLLATE NOCASE)',
    [pFieldQName]);
end;

function TIndexLookupFacts.UnresolvedMentions(const pComponent: string): TArray<TLookupMention>;
var
  VRow: TArray<Variant>;
  VMention: TLookupMention;
begin
  Result := MemberMentions('r.symbol_id IS NULL AND r.name_text = :n COLLATE NOCASE AND f.path NOT LIKE ''%.dfm''',
    [pComponent]);
  if not HasIndex then
    Exit;
  for VRow in Rows('SELECT f.path, a.call_line FROM call_literal_args a JOIN files f ON f.id = a.file_id ' +
    'WHERE a.callee_name = ''FindComponent'' AND a.lit_kind = ''string'' AND a.value = :n COLLATE NOCASE', [pComponent]) do
  begin
    VMention := Default(TLookupMention);
    VMention.FileName := VarStr(VRow[0]);
    VMention.Line := VarInt(VRow[1]);
    VMention.Context := 'arg:FindComponent';
    VMention.ArgCount := UNKNOWN;
    Result := Result + [VMention];
  end;
end;

function TIndexLookupFacts.EventHandlers(const pDfmFile, pComponent: string): TArray<string>;
var
  VRow: TArray<Variant>;
  VClass: string;
begin
  Result := nil;
  if not HasIndex then
    Exit;
  VClass := DfmRootClass(pDfmFile);
  for VRow in Rows('SELECT p.value_text FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id ' +
    'AND o.ordinal = p.object_ordinal JOIN files f ON f.id = p.file_id WHERE f.path = :p COLLATE NOCASE ' +
    'AND o.name = :n COLLATE NOCASE AND (p.name LIKE ''On%'' OR p.name LIKE ''Before%'' OR p.name LIKE ''After%'')',
    [ExpandFileName(pDfmFile), pComponent]) do
    Result := Result + [TPath.GetFileNameWithoutExtension(pDfmFile) + '.' + VClass + '.' + VarStr(VRow[0])];
end;

function TIndexLookupFacts.HandlerMentions(const pRoutine: string): TArray<TLookupMention>;
var
  VRows: TArray<TArray<Variant>>;
  VMention: TLookupMention;
begin
  Result := nil;
  if not HasIndex then
    Exit;
  VRows := Rows('SELECT p.id FROM symbols p JOIN symbols m ON m.id = p.parent_id WHERE p.kind = ''param'' ' +
    'AND m.qualified_name = :q COLLATE NOCASE ORDER BY p.start_line, p.start_col', [pRoutine]);
  if Length(VRows) = 0 then
  begin
    { a handler the index does not hold is a doubt, never a pass }
    VMention := Default(TLookupMention);
    VMention.Context := 'handler not in the index';
    VMention.ArgCount := UNKNOWN;
    Result := [VMention];
    Exit;
  end;
  { TDataSetNotifyEvent / TFilterRecordEvent: the dataset is the first parameter }
  Result := MemberMentions('r.symbol_id = :s', [VRows[0][0]]);
end;

{ The bare name of a loader routine as the settings write it. }
function BareRoutine(const pRoutine: string): string;
begin
  Result := pRoutine.Substring(pRoutine.LastIndexOf('.') + 1);
end;

{ The loaders named in the settings (roles given) and the auto-detected ones (spec 2.4): a routine that references a
  load command and calls LoadFromStream on exactly one of its parameters. Their TABLE= / WHERE= roles are proved by
  X6-2 when the index holds string_exprs, else guessed (the first other string parameter; the parameter whose name
  contains 'Where'). pGuessed[i] = the roles of Result[i] are guessed. }
function TIndexLookupFacts.LoaderSettings(out pGuessed: TArray<Boolean>): TArray<TLookupLoaderSetting>;
var
  VLoader: TLookupLoaderSetting;
  VCommand, VName: string;
  VRoutine, VParam, VRecv: TArray<Variant>;
  VParams: TArray<TArray<Variant>>;
  VTable, VWhere: TV163Answer;
  VI, VDataset: Integer;
  VNamed: TArray<string>;
  VFacts: Boolean;
begin
  Result := nil;
  pGuessed := nil;
  VNamed := nil;
  for VLoader in FSettings.Loaders do
  begin
    Result := Result + [VLoader];
    pGuessed := pGuessed + [False];
    VNamed := VNamed + [UpperCase(BareRoutine(VLoader.Routine))];
  end;
  for VCommand in FSettings.LoadCommands do
    for VRoutine in Rows('SELECT DISTINCT s.id, s.name FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
      'WHERE r.name_text = :c COLLATE NOCASE ORDER BY s.name', [VCommand]) do
    begin
      VName := VarStr(VRoutine[1]);
      if (VName = '') or (TArray.IndexOf<string>(VNamed, UpperCase(VName)) >= 0) then
        Continue;
      VNamed := VNamed + [UpperCase(VName)];
      VParams := Rows('SELECT p.name, p.signature FROM symbols p WHERE p.parent_id = :r AND p.kind = ''param'' ' +
        'ORDER BY p.start_line, p.start_col', [VRoutine[0]]);
      VDataset := UNKNOWN;
      for VRecv in Rows('SELECT DISTINCT r.receiver_text FROM refs r WHERE r.enclosing_symbol_id = :r ' +
        'AND r.kind = ''member-access'' AND r.name_text = ''LoadFromStream''', [VRoutine[0]]) do
        for VI := 0 to High(VParams) do
          if SameText(VarStr(VParams[VI][0]), VarStr(VRecv[0])) then
            VDataset := if VDataset = UNKNOWN then VI else AMBIGUOUS;
      if (VDataset = UNKNOWN) or (VDataset = AMBIGUOUS) then
        Continue;
      VLoader := Default(TLookupLoaderSetting);
      VLoader.Routine := VName;
      VLoader.DatasetArg := VDataset;
      VFacts := HasFacts;
      VTable := Default(TV163Answer);
      VTable.Verdict := v163Doubt;
      VWhere := VTable;
      if VFacts then
      begin
        VTable := FV163.ParamAfterMarker(VName, TABLE_MARKER);  // dl:ok query-in-loop@c12d -- one query per auto-detected loader routine (routines that reference a load command: a handful per project), not per row
        VWhere := FV163.ParamAfterMarker(VName, WHERE_MARKER);  // dl:ok query-in-loop@2a0c -- one query per auto-detected loader routine (routines that reference a load command: a handful per project), not per row
      end;
      if VFacts and (VTable.Verdict = v163Proved) and (VWhere.Verdict = v163Proved) then
      begin
        VLoader.TableArg := StrToInt(VTable.Value);
        VLoader.WhereArg := StrToInt(VWhere.Value);
        pGuessed := pGuessed + [False];
      end
      else
      begin
        VLoader.TableArg := UNKNOWN;
        VLoader.WhereArg := UNKNOWN;
        for VI := 0 to High(VParams) do
        begin
          VParam := VParams[VI];
          if (VI <> VDataset) and (VLoader.TableArg = UNKNOWN) and SameText(VarStr(VParam[1]), 'string') then
            VLoader.TableArg := VI
          else if (VI <> VDataset) and ContainsText(VarStr(VParam[0]), 'Where') then
            VLoader.WhereArg := VI;
        end;
        pGuessed := pGuessed + [True];
      end;
      Result := Result + [VLoader];
    end;
end;

function TIndexLookupFacts.CodeDatasets(const pTable: string): TArray<TLookupLoadCall>;
var
  VLoader: TLookupLoaderSetting;
  VLoaders: TArray<TLookupLoaderSetting>;
  VGuessed: TArray<Boolean>;
  VRow, VWhere, VField: TArray<Variant>;
  VLoad: TLookupLoadCall;
  VRoutine: string;
  VL: Integer;
begin
  Result := nil;
  if not HasIndex then
    Exit;
  VLoaders := LoaderSettings(VGuessed);
  for VL := 0 to High(VLoaders) do
  begin
    VLoader := VLoaders[VL];
    if (VLoader.TableArg < 0) or (VLoader.DatasetArg < 0) then
      Continue;
    VRoutine := BareRoutine(VLoader.Routine);
    for VRow in Rows('SELECT a.file_id, f.path, a.call_line, a.call_col, a.symbol_id FROM call_literal_args a ' +
      'JOIN files f ON f.id = a.file_id WHERE a.callee_name = :r COLLATE NOCASE AND a.arg_index = :i ' +
      'AND a.lit_kind = ''string'' AND a.value = :t COLLATE NOCASE', [VRoutine, VLoader.TableArg, pTable]) do
    begin
      VLoad := Default(TLookupLoadCall);
      VLoad.Table := pTable;
      VLoad.FileName := VarStr(VRow[1]);
      VLoad.Line := VarInt(VRow[2]);
      VLoad.Loader := VRoutine;
      VLoad.RolesGuessed := (VL > High(VGuessed)) or VGuessed[VL];
      VLoad.WhereKnown := VLoader.WhereArg < 0;
      VLoad.WhereIsEmptyLiteral := VLoader.WhereArg < 0;
      if VLoader.WhereArg >= 0 then
        for VWhere in Rows('SELECT a.value, a.lit_kind FROM call_literal_args a WHERE a.file_id = :f AND a.call_line = :l ' +
          'AND a.call_col = :c AND a.arg_index = :i', [VRow[0], VRow[2], VRow[3], VLoader.WhereArg]) do
        begin
          VLoad.WhereKnown := SameText(VarStr(VWhere[1]), 'string');
          VLoad.WhereIsEmptyLiteral := VLoad.WhereKnown and (VarStr(VWhere[0]) = '');
        end;
      for VField in Rows('SELECT fs.qualified_name FROM data_flows d JOIN symbols rs ON rs.id = d.symbol_id ' +
        'JOIN symbols fs ON fs.parent_id = rs.parent_id AND fs.kind = ''field'' AND fs.name = d.src_name COLLATE NOCASE ' +
        'WHERE d.file_id = :f AND d.dst_kind = ''arg'' AND d.dst_name = :r COLLATE NOCASE AND d.dst_index = :i ' +
        'AND d.src_kind = ''field'' AND d.symbol_id = :s', [VRow[0], VRoutine, VLoader.DatasetArg, VRow[4]]) do
        VLoad.FieldQName := VarStr(VField[0]);
      if VLoad.FieldQName <> '' then
        Result := Result + [VLoad];
    end;
  end;
end;

function TIndexLookupFacts.FieldWrites(const pFieldQName: string): TArray<TLookupMention>;
var
  VRow: TArray<Variant>;
  VMention: TLookupMention;
begin
  Result := nil;
  if not HasIndex then
    Exit;
  for VRow in Rows('SELECT f.path, r.start_line FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''write'' ' +
    'AND r.symbol_id IN (SELECT id FROM symbols WHERE kind = ''field'' AND qualified_name = :q COLLATE NOCASE)',
    [pFieldQName]) do
  begin
    VMention := Default(TLookupMention);
    VMention.FileName := VarStr(VRow[0]);
    VMention.Line := VarInt(VRow[1]);
    VMention.Context := 'assign:';
    VMention.ArgCount := UNKNOWN;
    Result := Result + [VMention];
  end;
end;

function TIndexLookupFacts.FieldDeclaration(const pFieldQName: string; out pUnitFile: string;
  out pLine: Integer): Boolean;
var
  VRows: TArray<TArray<Variant>>;
begin
  pUnitFile := '';
  pLine := 0;
  Result := False;
  if not HasIndex then
    Exit;
  VRows := Rows('SELECT f.path, s.start_line FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''field'' ' +
    'AND s.qualified_name = :q COLLATE NOCASE', [pFieldQName]);
  Result := Length(VRows) = 1;
  if Result then
  begin
    pUnitFile := VarStr(VRows[0][0]);
    pLine := VarInt(VRows[0][1]);
  end;
end;

function TIndexLookupFacts.HasReviewMarker(const pUnitFile: string; pLine: Integer; const pRule: string): Boolean;
begin
  { the resolver reads the marker from the declaration line itself (spec 4.1: "else the line text") }
  Result := False;
end;

function TIndexLookupFacts.IsStale(const pFile: string): Boolean;
var
  VRows: TArray<TArray<Variant>>;
begin
  Result := False;
  if (not HasIndex) or not FileExists(pFile) then
    Exit;
  VRows := Rows('SELECT mtime_unix FROM files WHERE path = :p COLLATE NOCASE', [ExpandFileName(pFile)]);
  Result := (Length(VRows) = 0)
    or (DateTimeToUnix(TFile.GetLastWriteTimeUtc(pFile)) > Int64(VRows[0][0]) + STALE_SLACK_SECONDS);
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
