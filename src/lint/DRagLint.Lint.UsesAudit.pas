unit DRagLint.Lint.UsesAudit;

{ The uses-audit CORE, extracted from DRagLint.CLI.DoUsesAudit (gap-rules wave, lane G8) so the
  `uses-audit` verb and the `uses-movable-to-implementation` lint rule (and later the uses-fix
  autofixes) share ONE verdict routine instead of two copies that could disagree.

  A verdict is an index-based PROPOSAL, never a proof: tree-sitter can miss a reference, which
  is why the uses-fix rewriter compiler-verifies each candidate before applying it. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>Verdict: no indexed project symbol of the unit is referenced from the file at all.</summary>
  USES_VERDICT_UNUSED = 'unused';
  /// <summary>Verdict: an INTERFACE uses entry that only the implementation section references.</summary>
  USES_VERDICT_MOVE = 'move-to-implementation';

type
  /// <summary>One uses-clause entry the audit has an opinion about.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.UsesAudit.pas) ?, DRagLint.Lint.ProjectRules.CollectUsesMovableToImplementation (DRagLint.Lint.ProjectRules.pas) ?, DRagLint.Lint.UsesAudit.TUsesAuditor.Audit (DRagLint.Lint.UsesAudit.pas)</para>
  /// <para>Used in units: DRagLint.Lint.ProjectRules, DRagLint.Lint.UsesAudit</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesAuditRow = record
    /// <summary>The unit name verbatim, with dots ('uB').</summary>
    UnitName : string;
    /// <summary>USES_VERDICT_UNUSED or USES_VERDICT_MOVE.</summary>
    Verdict  : string;
    /// <summary>The section the entry sits in (uusInterface / uusImplementation).</summary>
    Section  : TUnitUseSection;
    /// <summary>1-based position of the entry's unit name in the source file; for an
    /// entry written inside an include file, the include directive's line (column 1).</summary>
    StartLine: Integer;
    StartCol : Integer;
    EndLine  : Integer;
    EndCol   : Integer;
    /// <summary>N-06: ' (in include Name.inc, line N)' naming where an include-origin entry
    /// really is (TUnitUse.IncludeSuffix); '' for an inline entry.</summary>
    IncludeSuffix: string;
  end;

  /// <summary>Computes uses-audit verdicts for the files of one open store.</summary>
  /// <remarks>
  /// Reusable across many files of the same store: the stem-to-file map and the
  /// symbol-name-to-defining-units cache are built once and shared. Only project units that
  /// are in the index are audited (never RTL / library uses). A reference credits a unit only through
  /// a symbol the unit EXPORTS (top-level interface name, enum value), the same notion the rule
  /// unused-unit-in-uses uses; a same-named class member elsewhere credits nothing. Not thread-safe; the store must
  /// outlive the auditor, which does not own it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.UsesVerbs.DoUsesAudit (DRagLint.CLI.UsesVerbs.pas), DRagLint.Lint.ProjectRules.CollectUsesMovableToImplementation (DRagLint.Lint.ProjectRules.pas)</para>
  /// <para>Used in units: DRagLint.CLI.UsesVerbs, DRagLint.Lint.ProjectRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesAuditor = class
  strict private
    FStore       : ISymbolStore;
    FIndexedUnits: TDictionary<string, Int64>;
    FNameCache   : TDictionary<string, TArray<string>>;
    FCredited    : TDictionary<Int64, TArray<string>>; { bound symbol id -> what UnitsCredited answers; the store reads were per REFERENCE }
    FSyms        : TDictionary<Int64, TSymbol>; { 1.68 LINTPERF3: symbol rows read a FILE at a time (SymbolById) }
    FSymFiles    : TDictionary<Int64, Boolean>; { file ids whose rows FSyms holds }
    /// <summary>1.68 LINTPERF3: GetSymbolById through a per-file block cache. The first id of a file
    /// reads every row of that file (FindSymbolsByFile: the same SELECT * and row mapper), so a
    /// project audit opens one query per file instead of one per distinct bound symbol (ORM3 SERVER
    /// uses-movable-to-implementation + unused-unit-in-uses: one TFDQuery open per symbol).</summary>
    /// <param name="AId">symbols.id.</param>
    /// <returns>Id, FileId, ParentId, Kind, Section and IsHelper of the row (KeptPart), the other fields may be empty; Id 0 when no row has that id.</returns>
    function SymbolById(AId: Int64): TSymbol;
    /// <summary><!-- drag-lint:auto sum -->v1511 PROJ R5: the unit stems a reference
    /// credits. A reference the resolver bound to a symbol credits ONLY that symbol's
    /// unit (a local / parameter credits none). An unbound reference falls back to the
    /// name match -- never through a local / parameter of another unit, which only shares
    /// the name.</summary>
    /// <param name="ARef"><!-- drag-lint:auto type -->const TReference</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: nil;
    /// TArray&lt;string&gt;.Create(StemOf(FStore.GetFilePath(Sm.FileId)));
    /// UnitsDefining(ARef.NameText).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsCredited (DRagLint.Lint.UsesAudit.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Lint.UsesAudit.TUsesAuditor.CreditsItsUnit, DRagLint.Lint.UsesAudit.TUsesAuditor.StemOf, DRagLint.Lint.UsesAudit.TUsesAuditor.SymbolById, DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsDefining, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FCredited, FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.CreditsItsUnit"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.StemOf"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.SymbolById"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsDefining"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitsOfRef(const ARef: TReference): TArray<string>;
    /// <summary>UnitsOfRef plus, for an attribute `[TestFixture]`, every unit that exports TestFixtureAttribute (the
    /// compiler tries Name + 'Attribute' first). Also for a BOUND ref: through a type alias
    /// (`TestFixtureAttribute = DUnitX.Attributes.TestFixtureAttribute`) it binds to the class behind the alias, and
    /// the unit with the alias is the one the source uses.</summary>
    /// <param name="ARef">The reference to credit.</param>
    /// <returns>Lower-case unit stems, no duplicate; empty when nothing is credited.</returns>
    /// <remarks>Attribute refs only: a plain `Default` must not credit System.Classes through DefaultAttribute.</remarks>
    function UnitsCredited(const ARef: TReference): TArray<string>;
    /// <summary><!-- drag-lint:auto sum -->distinct indexed-unit stems that EXPORT a
    /// symbol named AName (cached)</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: Us.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.UsesAudit.TUsesAuditor.Audit (DRagLint.Lint.UsesAudit.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsCredited (DRagLint.Lint.UsesAudit.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsOfRef (DRagLint.Lint.UsesAudit.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Lint.UsesAudit.TUsesAuditor.IsExportOfItsUnit, DRagLint.Lint.UsesAudit.TUsesAuditor.StemOf, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Reads: FNameCache, FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.IsExportOfItsUnit"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.StemOf"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitsDefining(const AName: string): TArray<string>;
    /// <summary><!-- drag-lint:auto sum -->1.52 USESAUD: does a unit EXPORT this symbol?
    /// Same notion as the rule unused-unit-in-uses: a top-level interface declaration (or
    /// a top-level declaration of an include, which has no parent), or an enum value of
    /// one. A class / record MEMBER, a local, a parameter and an implementation-section
    /// helper are not exports -- a unit that merely declares a field `Format` must not
    /// stay alive for every unbound `Format(...)` call
    /// (docs\INBOX-uses-audit-undercount.md: 5 unused reported where the rule reports
    /// 186).</summary>
    /// <param name="ASym"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (Par.ParentId &lt;= 0) or
    /// ((Gra.Id = Par.ParentId) and (Gra.Kind = skUnit) and SameText(Par.Section,
    /// 'interface')); False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.UsesAudit.TUsesAuditor.CreditsItsUnit (DRagLint.Lint.UsesAudit.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsDefining (DRagLint.Lint.UsesAudit.pas)</para>
    /// <para>Calls: DRagLint.Lint.UsesAudit.TUsesAuditor.SymbolById, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 16 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.SymbolById"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Audit"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Create"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.CreditsItsUnit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsExportOfItsUnit(const ASym: TSymbol): Boolean;
    /// <summary>1.65 FP165: does a reference BOUND to ASym need ASym's unit in the uses clause?
    /// True for an export (IsExportOfItsUnit) and for a member of a class / record helper; False
    /// for a plain class / record member, a local and a parameter.</summary>
    /// <param name="ASym">The symbol the resolver bound the reference to.</param>
    /// <returns>True when the reference credits ASym's unit.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsOfRef (DRagLint.Lint.UsesAudit.pas)</para>
    /// <para>Calls: DRagLint.Lint.UsesAudit.TUsesAuditor.IsExportOfItsUnit, DRagLint.Lint.UsesAudit.TUsesAuditor.SymbolById</para>
    /// <para>Returns: (Par.Id = ASym.ParentId) and Par.IsHelper</para>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.IsExportOfItsUnit"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.SymbolById"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Audit"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Create"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CreditsItsUnit(const ASym: TSymbol): Boolean;
    function EditedSinceIndexed(AFileId: Int64; const ASourcePath: string): Boolean;
  public
    /// <summary>Builds the stem-to-file map from the store.</summary>
    /// <param name="AStore">An open store; must not be nil.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.UsesVerbs.DoUsesAudit (DRagLint.CLI.UsesVerbs.pas), DRagLint.Lint.ProjectRules.CollectUsesMovableToImplementation (DRagLint.Lint.ProjectRules.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetUnitFileIds, DRagLint.Lint.UsesAudit.TUsesAuditor.StemOf, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Reads: FStore, FIndexedUnits   Writes: FStore, FIndexedUnits, FNameCache, FCredited, FSyms, FSymFiles</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitFileIds"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.StemOf"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore: ISymbolStore);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FSymFiles, FSyms, FCredited, FNameCache, FIndexedUnits</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Audit"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Create"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.CreditsItsUnit"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.EditedSinceIndexed"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.IsExportOfItsUnit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Lower-cased unit stem of a path: 'C:\x\UnitB.pas' gives 'unitb'.</summary>
    /// <param name="APath">Any path; '/' and '\' both separate.</param>
    /// <returns>The stem, '' for an empty path.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.UsesAudit.TUsesAuditor.Audit (DRagLint.Lint.UsesAudit.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.Create (DRagLint.Lint.UsesAudit.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.TryFindFile (DRagLint.Lint.UsesAudit.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsDefining (DRagLint.Lint.UsesAudit.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.UnitsOfRef (DRagLint.Lint.UsesAudit.pas)</para>
    /// <para>Calls: System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileName, System.SysUtils.LowerCase/1, System.SysUtils.StringReplace</para>
    /// <para>Returns: LowerCase(ChangeFileExt(ExtractFileName(StringReplace(APath, '/', '\', [rfReplaceAll])), ''))</para>
    /// <seealso cref="System.SysUtils.ChangeFileExt"/>
    /// <seealso cref="System.SysUtils.ExtractFileName"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Audit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StemOf(const APath: string): string;
    /// <summary>Resolves a path to its indexed file by unit stem.</summary>
    /// <param name="APath">The unit's path (only its stem matters).</param>
    /// <param name="AFileId">Out: files.id when found.</param>
    /// <returns>True when the stem is indexed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.UsesVerbs.DoUsesAudit (DRagLint.CLI.UsesVerbs.pas)</para>
    /// <para>Calls: DRagLint.Lint.UsesAudit.TUsesAuditor.StemOf, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: FIndexedUnits.TryGetValue(StemOf(APath), AFileId)</para>
    /// <para>Reads: FIndexedUnits</para>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.StemOf"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Audit"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.Create"/>
    /// <seealso cref="DRagLint.Lint.UsesAudit.TUsesAuditor.CreditsItsUnit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TryFindFile(const APath: string; out AFileId: Int64): Boolean;
    /// <summary>The audit verdicts for one indexed file, in uses-clause order.</summary>
    /// <param name="AFileId">files.id of the unit to audit.</param>
    /// <param name="AFallbackPath">Source path to read when the stored path no longer exists.</param>
    /// <returns>One row per entry that is unused or movable; empty when none. No entry is called movable when the file was edited since
    /// it was indexed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.UsesVerbs.DoUsesAudit (DRagLint.CLI.UsesVerbs.pas), DRagLint.Lint.ProjectRules.CollectUsesMovableToImplementation (DRagLint.Lint.ProjectRules.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Encoding.CanReadSource, DRagLint.Core.Encoding.TSourceFile.LoadLines, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile, DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile, DRagLint.Core.Model.TUnitUse.FromInclude, DRagLint.Core.Model.TUnitUse.HostCol, DRagLint.Core.Model.TUnitUse.HostLine, DRagLint.Core.Model.TUnitUse.IncludeSuffix (+15 more)</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 82 lines (full implementation)</para>
    /// <para>Reads: FStore, FIndexedUnits</para>
    /// <seealso cref="DRagLint.Core.Encoding.CanReadSource"/>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.LoadLines"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetUnitUsesForFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Audit(AFileId: Int64; const AFallbackPath: string): TArray<TUsesAuditRow>;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.StrUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.FileTime,
  DRagLint.Lint.DirectiveNames;

const
  SYM_CACHE_MAX = 1_000_000;  { rows SymbolById keeps before it starts over. 2.10 R6: only the fields this unit reads are kept, so more fit;
    with 200000 a project of 227000 symbols loaded its largest units again and again }

class function TUsesAuditor.StemOf(const APath: string): string;
begin
  Result:= LowerCase(ChangeFileExt(ExtractFileName(StringReplace(APath, '/', '\', [rfReplaceAll])), ''));
end;

constructor TUsesAuditor.Create(const AStore: ISymbolStore);
var
  Fid: Int64;
  U  : string;
begin
  inherited Create;
  FStore       := AStore;
  FIndexedUnits:= TDictionary<string, Int64>.Create;
  FNameCache   := TDictionary<string, TArray<string>>.Create;
  FCredited    := TDictionary<Int64, TArray<string>>.Create;
  FSyms        := TDictionary<Int64, TSymbol>.Create;
  FSymFiles    := TDictionary<Int64, Boolean>.Create;
  for Fid in FStore.GetUnitFileIds do
  begin
    U:= StemOf(FStore.GetFilePath(Fid));
    if U <> '' then FIndexedUnits.AddOrSetValue(U, Fid);
  end;
end;

destructor TUsesAuditor.Destroy;
begin
  FSymFiles    .Free;
  FSyms        .Free;
  FCredited    .Free;
  FNameCache   .Free;
  FIndexedUnits.Free;
  inherited Destroy;
end;

{ The fields of ASym this unit reads. }
function KeptPart(const ASym: TSymbol): TSymbol;
begin
  Result:= Default(TSymbol);
  Result.Id      := ASym.Id;
  Result.FileId  := ASym.FileId;
  Result.ParentId:= ASym.ParentId;
  Result.Kind    := ASym.Kind;
  Result.Section := ASym.Section;
  Result.IsHelper:= ASym.IsHelper;
end;

function TUsesAuditor.SymbolById(AId: Int64): TSymbol;
begin
  if FSyms.TryGetValue(AId, Result) then Exit;
  Result:= FStore.GetSymbolById(AId);
  if Result.Id <> AId then Exit;  { no such row: nothing to cache, the next ask reads again }
  if not FSymFiles.ContainsKey(Result.FileId) then
  begin
    if FSyms.Count >= SYM_CACHE_MAX then
    begin
      FSyms.Clear;
      FSymFiles.Clear;
    end;
    FSymFiles.Add(Result.FileId, True);
    for var S: TSymbol in FStore.FindSymbolsByFile(FStore.GetFilePath(Result.FileId)) do FSyms.AddOrSetValue(S.Id, KeptPart(S));
  end;
  FSyms.AddOrSetValue(AId, KeptPart(Result));
end;

function TUsesAuditor.TryFindFile(const APath: string; out AFileId: Int64): Boolean;
begin
  Result:= FIndexedUnits.TryGetValue(StemOf(APath), AFileId);
end;

{ v1511 PROJ R5: the unit stems a reference credits. A reference the resolver bound to a symbol
  credits ONLY that symbol's unit (a local / parameter credits none). An unbound reference falls back
  to the name match -- never through a local / parameter of another unit, which only shares the name. }
function TUsesAuditor.UnitsOfRef(const ARef: TReference): TArray<string>;
var
  Sm: TSymbol;
begin
  if ARef.SymbolId > 0 then
  begin
    if FCredited.TryGetValue(ARef.SymbolId, Result) then Exit;
    Sm:= SymbolById(ARef.SymbolId);
    if Sm.Id = ARef.SymbolId then
    begin
      Result:= nil;
      if CreditsItsUnit(Sm) then Result:= TArray<string>.Create(StemOf(FStore.GetFilePath(Sm.FileId)));
      FCredited.Add(ARef.SymbolId, Result);
      Exit;
    end;
  end;
  Result:= UnitsDefining(ARef.NameText);
end;

function TUsesAuditor.UnitsCredited(const ARef: TReference): TArray<string>;
begin
  Result:= UnitsOfRef(ARef);
  if SameText(ARef.Kind, 'attribute') and not EndsText('Attribute', ARef.NameText) then
    for var St: string in UnitsDefining(ARef.NameText + 'Attribute') do
      if IndexText(St, Result) < 0 then Result:= Result + [St];
end;

{ 1.52 USESAUD: does a unit EXPORT this symbol? Same notion as the rule unused-unit-in-uses: a top-level
  interface declaration (or a top-level declaration of an include, which has no parent), or an enum value of
  one. A class / record MEMBER, a local, a parameter and an implementation-section helper are not exports --
  a unit that merely declares a field `Format` must not stay alive for every unbound `Format(...)` call
  (docs\INBOX-uses-audit-undercount.md: 5 unused reported where the rule reports 186). }
function TUsesAuditor.IsExportOfItsUnit(const ASym: TSymbol): Boolean;
var
  Par: TSymbol;
  Gra: TSymbol;
begin
  if (ASym.Kind = skLocalVar) or (ASym.Kind = skParam) then Exit(False);
  if ASym.ParentId <= 0 then Exit(True);
  Par:= SymbolById(ASym.ParentId);
  if Par.Id <> ASym.ParentId then Exit(True);
  if Par.Kind = skUnit then Exit(SameText(ASym.Section, 'interface'));
  if (Par.Kind = skEnum) and (ASym.Kind = skEnumValue) then
  begin
    Gra:= SymbolById(Par.ParentId);
    Exit((Par.ParentId <= 0) or ((Gra.Id = Par.ParentId) and (Gra.Kind = skUnit) and SameText(Par.Section, 'interface')));
  end;
  Result:= False;
end;

{ 1.65 FP165: a BOUND reference credits its unit only when naming it needs that unit in scope: an export,
  or a member of a class / record helper (helper members resolve only while the helper's unit is used).
  A plain member (`GS.KName`, GS declared elsewhere) needs no uses entry -- crediting it called a dead
  import "movable" (ORM3 CLIENT uMain.ViewModel.pas:24, 224 of 251 findings). }
function TUsesAuditor.CreditsItsUnit(const ASym: TSymbol): Boolean;
var
  Par: TSymbol;
begin
  if IsExportOfItsUnit(ASym) then Exit(True);
  if (ASym.Kind = skLocalVar) or (ASym.Kind = skParam) or (ASym.ParentId <= 0) then Exit(False);
  Par:= SymbolById(ASym.ParentId);
  Result:= (Par.Id = ASym.ParentId) and Par.IsHelper;
end;

{ distinct indexed-unit stems that EXPORT a symbol named AName (cached) }

function TUsesAuditor.UnitsDefining(const AName: string): TArray<string>;
var
  Sm: TSymbol      ;
  Us: TList<string>;
  St: string       ;
begin
  if FNameCache.TryGetValue(AName, Result) then Exit;
  Us:= TList<string>.Create;
  try
    for Sm in FStore.FindSymbolsByExactName(AName) do
    begin
      if not IsExportOfItsUnit(Sm) then Continue;
      St:= StemOf(FStore.GetFilePath(Sm.FileId));
      if (St <> '') and not Us.Contains(St) then Us.Add(St);
    end;
    Result:= Us.ToArray;
  finally
    Us.Free;
  end;
  FNameCache.AddOrSetValue(AName, Result);
end;

{ 2.11 CENSUS311: the references carry the lines of the indexed text and the line of implementation is read from the file; after an
  edit the two do not fit, and an entry the interface needs was called movable. An equal text under a new time is no edit.
  2.13: an equal time is no proof of an equal text, the index keeps full seconds and an edit can fall into the second of the index run. }
function TUsesAuditor.EditedSinceIndexed(AFileId: Int64; const ASourcePath: string): Boolean;
begin
  Result:= not FStore.FileShaMatches(FStore.GetFilePath(AFileId),
    SourceSha256(ASourcePath, SourceStampOf(ASourcePath), TEncoding.ANSI.GetString(TSourceFile.ReadAllBytes(ASourcePath))));
end;

function TUsesAuditor.Audit(AFileId: Int64; const AFallbackPath: string): TArray<TUsesAuditRow>;
var
  ThisStem: string                    ;
  ImplLine: Integer                   ;
  Lines   : TStringList               ;
  RefIntf : TDictionary<string, Boolean>;
  RefImpl : TDictionary<string, Boolean>;
  SrcPath : string                    ;
  R       : TReference                ;
  Uo      : TUnitUse                  ;
  U       : string                    ;
  UnitStem: string                    ;
  Row     : TUsesAuditRow             ;
  i       : Integer                   ;
  Edited  : Boolean                   ;
begin
  Result:= nil;
  Edited:= False;
  ThisStem:= StemOf(FStore.GetFilePath(AFileId));
  RefIntf:= TDictionary<string, Boolean>.Create;
  RefImpl:= TDictionary<string, Boolean>.Create;
  try
    { which section references each indexed unit }
    ImplLine:= MaxInt;
    SrcPath:= FStore.GetFilePath(AFileId);
    if not FileExists(SrcPath) then SrcPath:= AFallbackPath;
    if FileExists(SrcPath) and CanReadSource(SrcPath) then
    begin
      Edited:= EditedSinceIndexed(AFileId, SrcPath);
      Lines:= TStringList.Create;
      try
        TSourceFile.LoadLines(Lines, SrcPath);
        for i:= 0 to Lines.Count - 1 do
          if SameText(Trim(Lines[i]), 'implementation') then
          begin
            ImplLine:= i + 1;
            Break;
          end;
      finally
        Lines.Free;
      end;
    end;

    for R in FStore.GetReferencesFromFile(AFileId) do
      for U in UnitsCredited(R) do
      begin
        if SameText(U, ThisStem) then Continue;
        if R.StartLine < ImplLine then RefIntf.AddOrSetValue(U, True)
        else RefImpl.AddOrSetValue(U, True);
      end;
    { 2.11: a name in an IF directive or in an include file needs its unit as well }
    for var Hidden: THiddenName in THiddenNames.OfIndexed(FStore, AFileId).Names do
      for U in UnitsDefining(Hidden.Name) do
        if Hidden.Line < ImplLine then RefIntf.AddOrSetValue(U, True)
        else RefImpl.AddOrSetValue(U, True);

    for Uo in FStore.GetUnitUsesForFile(AFileId) do
    begin
      UnitStem:= LowerCase(Uo.UnitName);
      { audit only project units we can actually see in the index }
      if not FIndexedUnits.ContainsKey(UnitStem) then Continue;
      if SameText(UnitStem, ThisStem) then Continue;

      Row:= Default(TUsesAuditRow);
      if (not RefIntf.ContainsKey(UnitStem)) and (not RefImpl.ContainsKey(UnitStem)) then Row.Verdict:= USES_VERDICT_UNUSED
      else if (Uo.Section = uusInterface) and not Edited and (not RefIntf.ContainsKey(UnitStem)) then Row.Verdict:= USES_VERDICT_MOVE
      else Continue;
      Row.UnitName := Uo.UnitName;
      Row.Section  := Uo.Section;
      // 150 CF: an entry written inside an include file has its coordinates in the .inc, not in
      // this file -- anchor at the host's include directive (as used-unit-not-resolvable does).
      Row.StartLine:= Uo.HostLine;
      Row.StartCol := Uo.HostCol;
      Row.EndLine  := if Uo.FromInclude then Uo.IncludeLine else Uo.EndLine;
      Row.EndCol   := if Uo.FromInclude then 1 else Uo.EndCol;
      Row.IncludeSuffix:= Uo.IncludeSuffix;
      Result:= Result + [Row];
    end;
  finally
    RefImpl.Free;
    RefIntf.Free;
  end;
end;

end.