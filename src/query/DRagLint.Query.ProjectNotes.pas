unit DRagLint.Query.ProjectNotes;

{ 1.67 COND-DOC (SPEC-COND-INDEX section 4, owner design 2026-12-04): the per-project notes of a
  unit that two or more indexes compile DIFFERENTLY.

  WHAT IT ANSWERS. A unit can be compiled with different defines by different projects: a common
  unit two projects share, or a library unit one project holds as a conditional COPY (lane
  COND-SEL, project_copies) while the others read the platform library's build. Each index stores
  the unit's active-code fingerprint (file_build.active_fp, lane COND-EXT). When the indexes a
  hover / help request can see disagree about it, the notes (the inbound facts `document` writes
  per project: Called from, Used in, ...) are only true for ONE build each. The owner's design:
  every project's notes stay under that project's label -- the same label autodoc tags its
  entries with -- and help + hover show ALL of them, plus one divergence line naming the projects
  and the defines, because "two or more projects look at this code completely differently, which
  might point to a bug or intent".

  WHAT IT NEVER DOES. It writes nothing: no store write, no source write (autodoc never writes a
  copied vendor unit; lane COND-SEL's document skip rule). It never changes which symbol answers:
  the caller resolved the symbol first, this unit only looks at the same file in the other
  indexes. With no file_build row (an index built before 1.67), a single build, or builds that
  agree, the answer is empty and every surface renders exactly what it rendered before.

  Not hashed: a reader of stored facts (the extractor and resolver surfaces are untouched). }

interface

uses
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

const
  /// <summary>The label of a build that is the platform library's own and that no project of the
  /// session is known to use.</summary>
  LIBRARY_NOTE_LABEL = 'library';

  /// <summary>The first words of the divergence line (hover facts, md card, get_symbol_doc).</summary>
  DIVERGENCE_PREFIX = 'Conditional code differs: ';

type
  /// <summary>One distinct build of a unit: every index of the session whose file_build.active_fp
  /// for the unit is the same.</summary>
  /// <remarks>
  /// Store / Sym / FileId are the REPRESENTATIVE index of the build (the hovered store for build 0)
  /// and the hovered symbol as that index holds it (Sym.Id = 0 when it does not declare it, e.g. a
  /// member only another build's defines declare). Extras are the other PROJECT indexes of the
  /// same build -- for the library build, the projects of the session that use the unit without a
  /// copy -- handed to the facts builder as extra stores, never a library index.
  /// </remarks>
  TProjectBuild = record
    /// <summary>Project tags (the autodoc label) whose index compiles the unit this way.</summary>
    Projects : TArray<string>;
    /// <summary>True when this is the platform library's build.</summary>
    IsLibrary: Boolean;
    /// <summary>True when a project holds this build as a conditional copy of a library unit.</summary>
    IsCopy   : Boolean;
    /// <summary>Lowercased defines the difference hangs on for this build; may be empty.</summary>
    Symbols  : TArray<string>;
    /// <summary>The stored active-code fingerprint (16 hex).</summary>
    ActiveFp : string;
    /// <summary>The representative index of this build.</summary>
    Store    : ISymbolStore;
    /// <summary>The unit's files.id in Store.</summary>
    FileId   : Int64;
    /// <summary>The hovered symbol as Store holds it; Id = 0 when Store does not declare it.</summary>
    Sym      : TSymbol;
    /// <summary>Other project indexes that belong to this build (facts extras).</summary>
    Extras   : TArray<ISymbolStore>;
    /// <summary>The build's note lines, unlabelled; filled by FillBuildFacts.</summary>
    FactLines: TArray<string>;
    /// <summary>The label the build's lines carry: its project tags joined by ',' or 'library'.</summary>
    /// <returns>For example 'ProjA', 'ProjB,ProjC' or 'library'.</returns>
    function TagText: string;
    /// <summary>The build's part of the divergence line.</summary>
    /// <returns>For example 'ProjA (proj_x)', 'ProjB = library' or 'library'.</returns>
    function DivergencePart: string;
  end;

  /// <summary>The builds of one unit across the indexes of a session, the hovered one first.</summary>
  /// <remarks>
  /// Builds is empty unless at least two builds disagree (Diverges); Divergence is then the one
  /// line every surface shows first. Value type; a stores' lifetime is the caller's.
  /// </remarks>
  TProjectNotes = record
    /// <summary>Distinct builds; [0] is the hovered index's own build.</summary>
    Builds    : TArray<TProjectBuild>;
    /// <summary>The divergence line; '' when the builds agree.</summary>
    Divergence: string;
    /// <summary>True when two or more indexes compile the unit differently.</summary>
    /// <returns>Length(Builds) &gt;= 2.</returns>
    function Diverges: Boolean;
  end;

/// <summary>Finds the builds of the hovered symbol's unit across the session's indexes.</summary>
/// <param name="AStore">The index that answered the symbol (first hit).</param>
/// <param name="ASym">The resolved symbol; its FileId is AStore's.</param>
/// <param name="ANoteStores">Every other index of the session -- project AND library indexes, also
/// project indexes a --project run left out of the answer (notes only); AStore itself, nil and
/// repeated entries are skipped.</param>
/// <returns>Empty unless two or more indexes hold the unit with different active code; then the
/// builds (hovered first, others in ANoteStores order) and the divergence line. FactLines are not
/// filled (FillBuildFacts).</returns>
/// <remarks>
/// An index is compared only when its files.sha256 for the unit matches the file on disk (the
/// fingerprints of different source bytes are not comparable); a stale index is left out. A
/// project index that does not hold the unit but names it in a uses clause joins the LIBRARY build
/// (it compiles the library's code). Cost without a difference: a few indexed lookups per store.
/// </remarks>
function FindProjectBuilds(const AStore: ISymbolStore; const ASym: TSymbol;
  const ANoteStores: TArray<ISymbolStore>): TProjectNotes;

/// <summary>The hovered build's facts extras: AExtras minus every index that belongs to another
/// build, so the hovered project's notes are its own build's only.</summary>
/// <param name="ANotes">FindProjectBuilds' answer; an empty one returns AExtras unchanged.</param>
/// <param name="AExtras">The extra stores the caller would hand the facts builder today.</param>
/// <returns>The filtered extras.</returns>
function OwnBuildExtras(const ANotes: TProjectNotes; const AExtras: TArray<ISymbolStore>): TArray<ISymbolStore>;

/// <summary>Builds the note lines of the builds from AFrom on: Called from, Used in and the
/// Phase-2 facts, from the same builder and formatters `document` writes with.</summary>
/// <param name="ANotes">FindProjectBuilds' answer; filled in place.</param>
/// <param name="AFrom">First build to fill: 1 when the caller has the hovered build's lines, 0 for all.</param>
/// <remarks>
/// A build whose representative index does not declare the symbol gets one line saying so.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Query.HoverModel.AttachProjectNotes (DRagLint.Query.HoverModel.pas)</para>
/// <para>Calls: DRagLint.Doc.Facts.FormatHoverCalledFromLine, DRagLint.Doc.Facts.TDocFactsBuilder.Build, DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines, DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines, DRagLint.Index.Manifest.LoadDocComplexityMin, DRagLint.Index.Manifest.LoadDocHandlesOptions</para>
/// <seealso cref="DRagLint.Doc.Facts.FormatHoverCalledFromLine"/>
/// <seealso cref="DRagLint.Doc.Facts.TDocFactsBuilder.Build"/>
/// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatPhase2FactLines"/>
/// <seealso cref="DRagLint.Doc.Regions.TDocRegions.FormatUsedInLines"/>
/// <seealso cref="DRagLint.Index.Manifest.LoadDocComplexityMin"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure FillBuildFacts(var ANotes: TProjectNotes; AFrom: Integer);

/// <summary>The labelled note lines every surface shows: the divergence line, the hovered build's
/// lines each prefixed '[Tag] ', then every other build's lines prefixed the same way.</summary>
/// <param name="ANotes">A diverging answer with FactLines filled from build 1 on.</param>
/// <param name="AOwnLines">The hovered build's lines as the surface already built them.</param>
/// <returns>AOwnLines unchanged when ANotes does not diverge.</returns>
function LabelledNoteLines(const ANotes: TProjectNotes; const AOwnLines: TArray<string>): TArray<string>;

/// <summary>The `project_notes` JSON array: one object per build (projects, build, symbols,
/// active_fp, current, facts).</summary>
/// <param name="ANotes">A diverging answer with FactLines filled from build 1 on.</param>
/// <param name="AOwnLines">The hovered build's lines (unlabelled).</param>
/// <returns>'' when ANotes does not diverge.</returns>
function ProjectNotesJson(const ANotes: TProjectNotes; const AOwnLines: TArray<string>): string;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.Project.Coherence,
  DRagLint.Project.CondSelect,
  DRagLint.Doc.Facts,
  DRagLint.Doc.Regions,
  DRagLint.Index.Manifest;

const
  META_SCAN_TYPE = 'scan_type';
  SCAN_PROJECT   = 'project';
  ROLE_TESTED    = 1;
  BUILD_PROJECT  = 'project';
  BUILD_COPY     = 'copy';
  BUILD_LIBRARY  = 'library';
  { Bits a region number is shifted by in BranchKey; a region has far fewer branches. }
  REGION_KEY_SHIFT = 16;

function IsProjectStore(const AStore: ISymbolStore): Boolean;
begin
  Result:= (AStore <> nil) and SameText(AStore.GetMetaValue(META_SCAN_TYPE), SCAN_PROJECT);
end;

{ The project label of an index: its stored project tag (schema_meta project_tag), else its file
  base name -- the tag autodoc writes into, and reaps from, inbound doc-fact entries; 'library' for
  a library-like index (scan_type not 'project'). }
function ProjectLabelOf(const AStore: ISymbolStore): string;
begin
  if AStore = nil then Exit('');
  if not IsProjectStore(AStore) then Exit(LIBRARY_NOTE_LABEL);
  Result:= SanitizeProjectTag(Trim(AStore.GetMetaValue(PROJECT_TAG_KEY)));
  if Result = '' then Result:= SanitizeProjectTag(TPath.GetFileNameWithoutExtension(AStore.DbPath));
end;

function TProjectBuild.TagText: string;
begin
  Result:= if Length(Projects) = 0 then LIBRARY_NOTE_LABEL else string.Join(',', Projects);
end;

function TProjectBuild.DivergencePart: string;
begin
  Result:= TagText;
  if IsLibrary and (Length(Projects) > 0) then Result:= Result + ' = ' + LIBRARY_NOTE_LABEL;
  if Length(Symbols) > 0 then Result:= Result + ' (' + string.Join('; ', Symbols) + ')';
end;

function TProjectNotes.Diverges: Boolean;
begin
  Result:= Length(Builds) >= 2;
end;

function AddUnique(const AList: TArray<string>; const AItem: string): TArray<string>;
begin
  Result:= AList;
  if AItem = '' then Exit;
  for var S: string in AList do
    if SameText(S, AItem) then Exit;
  Result:= Result + [AItem];
end;

function SortedUnique(const AList: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in AList do Result:= AddUnique(Result, LowerCase(S));
  TArray.Sort<string>(Result);
end;

{ The define names a conditional-region condition (pp_regions.directive / .condition) tests:
  lowercased; an IFOPT switch test as '$x'; Declared() arguments and keywords left out; an ELSE
  branch names none. }
function ConditionSymbols(const ADirective, ACondition: string): TArray<string>;
const
  KEYWORDS: array[0..12] of string = ('and', 'or', 'not', 'xor', 'defined', 'declared', 'true',
    'false', 'div', 'mod', 'shl', 'shr', 'sizeof');
var
  D, C: string;
begin
  Result:= nil;
  D:= LowerCase(Trim(ADirective));
  C:= Trim(ACondition);
  if C = '' then Exit;
  if (D = 'ifdef') or (D = 'ifndef') then
  begin
    var M: TMatch:= TRegEx.Match(C, '^[A-Za-z_][A-Za-z0-9_]*');
    if M.Success then Result:= [LowerCase(M.Value)];
    Exit;
  end;
  if D = 'ifopt' then
  begin
    if C.Length >= 1 then Result:= ['$' + LowerCase(C.Chars[0])];
    Exit;
  end;
  if (D <> 'if') and (D <> 'elseif') then Exit;
  { Declared(X) names an identifier, not a define (spec 1.1): blank it out first. }
  C:= TRegEx.Replace(C, 'declared\s*\(\s*[A-Za-z_][A-Za-z0-9_.]*\s*\)', ' ', [roIgnoreCase]);
  for var M: TMatch in TRegEx.Matches(C, '[A-Za-z_][A-Za-z0-9_]*') do
    if not MatchText(M.Value, KEYWORDS) then Result:= AddUnique(Result, LowerCase(M.Value));
end;

{ The state of the branch of region ARegion that encloses ALine, in ARows; False when none does. }
function EnclosingBranchActive(const ARows: TArray<TPpRegionRow>; ARegion, ALine: Integer;
  out AActive: Boolean): Boolean;
begin
  AActive:= False;
  for var R: TPpRegionRow in ARows do
    if (R.Region = ARegion) and (R.StartLine <= ALine) and (ALine <= R.EndLine) then
    begin
      AActive:= R.Active;
      Exit(True);
    end;
  Result:= False;
end;

{ A branch whose enclosing branch is active in BOTH builds: its own state is decided by its own
  condition, not inherited (a nested test under a differing parent says nothing new). }
function DecidedByOwnCondition(const ARow: TPpRegionRow; const AMine, ATheirs: TArray<TPpRegionRow>): Boolean;
var
  MineActive, TheirsActive: Boolean;
begin
  if ARow.Parent < 0 then Exit(True);
  Result:= EnclosingBranchActive(AMine, ARow.Parent, ARow.StartLine, MineActive) and
           EnclosingBranchActive(ATheirs, ARow.Parent, ARow.StartLine, TheirsActive) and
           MineActive and TheirsActive;
end;

{ One branch of one region as a dictionary key: region number high, branch number low. }
function BranchKey(const ARow: TPpRegionRow): Int64;
begin
  Result:= (Int64(ARow.Region) shl REGION_KEY_SHIFT) or ARow.Branch;
end;

{ The defines two builds of the same source disagree on, read from the stored region states
  (pp_regions, the unit's own text): a branch active in one build and not in the other names its
  condition's defines; an IFNDEF names it for the build where it is INACTIVE. }
procedure RegionDiffSymbols(const AMine, ATheirs: TProjectBuild;
  var AMineSyms, ATheirSyms: TArray<string>);
var
  Mine, Theirs: TArray<TPpRegionRow>;
  TheirState  : TDictionary<Int64, Boolean>;
  TheirActive : Boolean;
begin
  Mine  := AMine.Store.GetPpRegions(AMine.FileId);
  Theirs:= ATheirs.Store.GetPpRegions(ATheirs.FileId);
  TheirState:= TDictionary<Int64, Boolean>.Create;
  try
    for var R: TPpRegionRow in Theirs do TheirState.AddOrSetValue(BranchKey(R), R.Active);
    for var R: TPpRegionRow in Mine do
    begin
      if not TheirState.TryGetValue(BranchKey(R), TheirActive) then Continue;
      if (TheirActive = R.Active) or not DecidedByOwnCondition(R, Mine, Theirs) then Continue;
      var Names: TArray<string>:= ConditionSymbols(R.Directive, R.Condition);
      var ForMine: Boolean:= R.Active <> SameText(R.Directive, 'ifndef');
      for var N: string in Names do
        if ForMine then AMineSyms:= AddUnique(AMineSyms, N) else ATheirSyms:= AddUnique(ATheirSyms, N);
    end;
  finally
    TheirState.Free;
  end;
end;

function CopySymbolsOf(const AStore: ISymbolStore; const APath: string; out AIsCopy: Boolean): TArray<string>;
begin
  Result:= nil;
  AIsCopy:= False;
  if not IsProjectStore(AStore) or not AStore.HasProjectCopies then Exit;
  for var Row: TProjectCopyRow in AStore.GetProjectCopies do
    if SameText(ExpandFileName(Row.Path), ExpandFileName(APath)) then
    begin
      AIsCopy:= True;
      Result:= SortedUnique(Row.Symbols.Split([';'], TStringSplitOptions.ExcludeEmpty));
      Exit;
    end;
end;

function SymbolInFile(const AStore: ISymbolStore; const AQName, APath: string): TSymbol;
begin
  Result:= Default(TSymbol);
  for var S: TSymbol in AStore.FindSymbolsByQualifiedName(AQName) do
    if SameText(ExpandFileName(AStore.GetFilePath(S.FileId)), ExpandFileName(APath)) then Exit(S);
end;

function SameStore(const A, B: ISymbolStore): Boolean;
begin
  Result:= (A = B) or ((A <> nil) and (B <> nil) and (A.DbPath <> '') and SameText(ExpandFileName(A.DbPath), ExpandFileName(B.DbPath)));
end;

function StoreIn(const AStore: ISymbolStore; const AList: TArray<ISymbolStore>): Boolean;
begin
  for var S: ISymbolStore in AList do
    if SameStore(S, AStore) then Exit(True);
  Result:= False;
end;

{ A project index that names the unit in a uses clause (full name or last dotted segment). }
function UsesUnit(const AStore: ISymbolStore; const APath: string): Boolean;
begin
  var Name: string:= LowerCase(TPath.GetFileNameWithoutExtension(APath));
  if Length(AStore.FindUsersOfUnit(Name)) > 0 then Exit(True);
  var Dot: Integer:= Name.LastIndexOf('.');
  Result:= (Dot >= 0) and (Length(AStore.FindUsersOfUnit(Name.Substring(Dot + 1))) > 0);
end;

function DiskSha(const APath: string): string;
begin
  { The sha the indexer stores in files.sha256 (raw bytes, ANSI view; Project.CondSelect.IndexerSha).
    '' when the file cannot be read: no build is then compared (no divergence is claimed). }
  Result:= '';
  if not TFile.Exists(APath) then Exit;
  try
    Result:= THashSHA2.GetHashString(TEncoding.ANSI.GetString(TSourceFile.ReadAllBytes(APath)));
  except
    on EStreamError do Result:= '';
    on EInOutError do Result:= '';
  end;
end;

function NewBuild(const AStore: ISymbolStore; AFileId: Int64; const ASym: TSymbol; const AFp, APath: string): TProjectBuild;
begin
  Result:= Default(TProjectBuild);
  Result.Store    := AStore;
  Result.FileId   := AFileId;
  Result.Sym      := ASym;
  Result.ActiveFp := AFp;
  Result.IsLibrary:= not IsProjectStore(AStore);
  if not Result.IsLibrary then Result.Projects:= [ProjectLabelOf(AStore)];
  Result.Symbols:= CopySymbolsOf(AStore, APath, Result.IsCopy);
end;

function TestedSymbolsOf(const AStore: ISymbolStore; AFileId: Int64): TArray<string>;
begin
  Result:= nil;
  for var Row: TFileConditionalRow in AStore.GetFileConditionals(AFileId) do
    if ((Row.Roles and ROLE_TESTED) <> 0) and not IsEnvironmentSymbol(Row.Symbol) then
      Result:= AddUnique(Result, LowerCase(Row.Symbol));
  TArray.Sort<string>(Result);
end;

{ S holds the same build as ABuild: a project joins its tag, its copy defines and the extras; a
  library index only marks the build as the library's. }
procedure JoinBuild(var ABuild: TProjectBuild; const AStore: ISymbolStore; const APath: string);
var
  IsCopy: Boolean;
begin
  if not IsProjectStore(AStore) then
  begin
    ABuild.IsLibrary:= True;
    Exit;
  end;
  ABuild.Projects:= AddUnique(ABuild.Projects, ProjectLabelOf(AStore));
  ABuild.Extras  := ABuild.Extras + [AStore];
  for var Sy: string in CopySymbolsOf(AStore, APath, IsCopy) do ABuild.Symbols:= AddUnique(ABuild.Symbols, Sy);
  ABuild.IsCopy:= ABuild.IsCopy or IsCopy;
end;

{ Projects that read the library's build: they name the unit in a uses clause and hold no file of it. }
procedure AddLibraryUsers(var ABuilds: TArray<TProjectBuild>; const AUsers: TArray<ISymbolStore>; const APath: string);
begin
  for var K:= 0 to High(ABuilds) do
    if ABuilds[K].IsLibrary then
    begin
      for var U: ISymbolStore in AUsers do
        if UsesUnit(U, APath) then
        begin
          ABuilds[K].Projects:= AddUnique(ABuilds[K].Projects, ProjectLabelOf(U));
          ABuilds[K].Extras  := ABuilds[K].Extras + [U];
        end;
      Exit;
    end;
end;

{ The divergence line of ABuilds; when no build names a define (the difference sits where no region
  row reaches, an include), the unit's tested defines follow. }
function DivergenceLineOf(const ABuilds: TArray<TProjectBuild>; const AStore: ISymbolStore; AFileId: Int64): string;
var
  Parts : TArray<string>;
  AnySym: Boolean;
begin
  Parts := nil;
  AnySym:= False;
  for var B: TProjectBuild in ABuilds do
  begin
    Parts := Parts + [B.DivergencePart];
    AnySym:= AnySym or (Length(B.Symbols) > 0);
  end;
  Result:= DIVERGENCE_PREFIX + string.Join(' | ', Parts);
  if AnySym then Exit;
  var Tested: TArray<string>:= TestedSymbolsOf(AStore, AFileId);
  if Length(Tested) > 0 then Result:= Result + ' -- tested: ' + string.Join('; ', Tested);
end;

function IndexOfBuild(const ABuilds: TArray<TProjectBuild>; const AFp: string): Integer;
begin
  for var K:= 0 to High(ABuilds) do
    if SameText(ABuilds[K].ActiveFp, AFp) then Exit(K);
  Result:= -1;
end;

function FindProjectBuilds(const AStore: ISymbolStore; const ASym: TSymbol;
  const ANoteStores: TArray<ISymbolStore>): TProjectNotes;
var
  Path, Digest, Fp, Sha: string;
  Builds  : TArray<TProjectBuild>;
  Users   : TArray<ISymbolStore>;
  Seen    : TArray<ISymbolStore>;
begin
  Result:= Default(TProjectNotes);
  if (AStore = nil) or (ASym.FileId <= 0) or (Length(ANoteStores) = 0) or not AStore.HasCondFacts then Exit;
  Path:= AStore.GetFilePath(ASym.FileId);
  if (Path = '') or not AStore.GetFileBuild(ASym.FileId, Digest, Fp) or (Fp = '') then Exit;

  Builds:= [NewBuild(AStore, ASym.FileId, ASym, Fp, Path)];
  Users := nil;
  Seen  := [AStore];
  Sha   := '';
  for var S: ISymbolStore in ANoteStores do
  begin
    if (S = nil) or StoreIn(S, Seen) then Continue;
    Seen:= Seen + [S];
    var Fid: Int64:= S.FindFileIdByPath(Path);
    if Fid <= 0 then
    begin
      if IsProjectStore(S) then Users:= Users + [S];
      Continue;
    end;
    var SFp: string;
    if not S.HasCondFacts or not S.GetFileBuild(Fid, Digest, SFp) or (SFp = '') then Continue;
    var Found: Integer:= IndexOfBuild(Builds, SFp);
    if Found >= 0 then
    begin
      JoinBuild(Builds[Found], S, Path);
      Continue;
    end;
    { A different fingerprint is a different build only for the same source bytes (spec 2.2). }
    if Sha = '' then
    begin
      Sha:= DiskSha(Path);
      if (Sha = '') or not AStore.FileShaMatches(Path, Sha) then Exit; { the hovered index is stale for this file }
    end;
    if S.FileShaMatches(Path, Sha) then
      Builds:= Builds + [NewBuild(S, Fid, SymbolInFile(S, ASym.QualifiedName, Path), SFp, Path)];
  end;
  if Length(Builds) < 2 then Exit;

  AddLibraryUsers(Builds, Users, Path);
  { A common unit (no copy, no library): the defines come from the stored region states. }
  for var K:= 1 to High(Builds) do
    if not Builds[0].IsLibrary and not Builds[0].IsCopy and not Builds[K].IsLibrary and not Builds[K].IsCopy then
      RegionDiffSymbols(Builds[0], Builds[K], Builds[0].Symbols, Builds[K].Symbols);
  Result.Builds    := Builds;
  Result.Divergence:= DivergenceLineOf(Builds, AStore, ASym.FileId);
end;

function OwnBuildExtras(const ANotes: TProjectNotes; const AExtras: TArray<ISymbolStore>): TArray<ISymbolStore>;
begin
  if not ANotes.Diverges then Exit(AExtras);
  Result:= nil;
  for var S: ISymbolStore in AExtras do
  begin
    var Other: Boolean:= False;
    for var K:= 1 to High(ANotes.Builds) do
      if SameStore(ANotes.Builds[K].Store, S) or StoreIn(S, ANotes.Builds[K].Extras) then Other:= True;
    if not Other then Result:= Result + [S];
  end;
  { The projects of the hovered build that the caller's list did not carry (a --project run). }
  for var S: ISymbolStore in ANotes.Builds[0].Extras do
    if not StoreIn(S, Result) then Result:= Result + [S];
end;

procedure FillBuildFacts(var ANotes: TProjectNotes; AFrom: Integer);
begin
  var First: Integer:= if AFrom < 0 then 0 else AFrom;
  for var K:= First to High(ANotes.Builds) do
  begin
    var B: TProjectBuild:= ANotes.Builds[K];
    if B.Sym.Id <= 0 then
    begin
      ANotes.Builds[K].FactLines:= ['Not declared in this build'];
      Continue;
    end;
    var Facts: TDocFacts:= TDocFactsBuilder.Build(B.Store, B.Sym, LoadDocHandlesOptions, False, False, '', B.Extras);
    var Lines: TArray<string>:= TDocRegions.FormatUsedInLines(Facts);
    var Called: string:= FormatHoverCalledFromLine(Facts, '');
    if Called <> '' then Lines:= [Called] + Lines;
    ANotes.Builds[K].FactLines:= Lines + TDocRegions.FormatPhase2FactLines(Facts, LoadDocComplexityMin);
  end;
end;

function Labelled(const ATag: string; const ALines: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var L: string in ALines do Result:= Result + ['[' + ATag + '] ' + L];
end;

function LabelledNoteLines(const ANotes: TProjectNotes; const AOwnLines: TArray<string>): TArray<string>;
begin
  if not ANotes.Diverges then Exit(AOwnLines);
  Result:= [ANotes.Divergence] + Labelled(ANotes.Builds[0].TagText, AOwnLines);
  for var K:= 1 to High(ANotes.Builds) do
    Result:= Result + Labelled(ANotes.Builds[K].TagText, ANotes.Builds[K].FactLines);
end;

function JsonStringArray(const AItems: TArray<string>): string;
begin
  Result:= '';
  for var S: string in AItems do
    Result:= Result + IfThen(Result <> '', ',', '') + '"' + JsonEscape(S) + '"';
  Result:= '[' + Result + ']';
end;

function ProjectNotesJson(const ANotes: TProjectNotes; const AOwnLines: TArray<string>): string;
begin
  if not ANotes.Diverges then Exit('');
  Result:= '';
  for var K:= 0 to High(ANotes.Builds) do
  begin
    var B: TProjectBuild:= ANotes.Builds[K];
    var Kind: string:= if B.IsLibrary then BUILD_LIBRARY else if B.IsCopy then BUILD_COPY else BUILD_PROJECT;
    var Lines: TArray<string>:= if K = 0 then AOwnLines else B.FactLines;
    Result:= Result + IfThen(K > 0, ',', '') + Format(
      '{"label":"%s","projects":%s,"build":"%s","symbols":%s,"active_fp":"%s","current":%s,"facts":%s}',
      [JsonEscape(B.TagText), JsonStringArray(B.Projects), Kind, JsonStringArray(B.Symbols),
       JsonEscape(B.ActiveFp), IfThen(K = 0, 'true', 'false'), JsonStringArray(Lines)]);
  end;
  Result:= '[' + Result + ']';
end;

end.
