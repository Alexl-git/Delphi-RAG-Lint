unit DRagLint.Charts.MemberAccess;

(* The DATA layer of who-writes and who-reads, in-process: a port of charts\src\Emit-MemberAccess.ps1
  steps 1-5 and its measurement functions (spec s11; the PS output is the reference, P3). The Q unit
  that renders the rows, the dot and the fields is DRagLint.Charts.Q.MemberAccess; this unit only
  COLLECTS the facts of one selection in one mode, so the numbers can be pinned without a bundle.

  THE THING THAT LOOKS LIKE A DEFECT AND IS NOT. member_accesses.accessor_symbol_id does NOT mean
  "who touched the member": it names the ACCESSOR that implements the access (Connected -> the
  field FConnected, VERDICT -> GetVERDICT / SetVERDICT) and is NULL for every plain field access
  by owner ruling (INBOX-property-refs-never-resolve, RETIRED). The caller list is therefore
  built on find-callers' computation, uncapped, never on that column.

  TWO QUERIES, NEVER N. Step 1 asks the shared engine routine for the routines and the totals;
  step 2 asks SQL once for the SITE anchors of the routines that survived the cap. A site is a
  line AND a column (BASICSF.pas:4072 holds three accesses to RChartSampleData.R), and a routine
  that both reads and writes appears on both sides.

  D13 / D31 in two sentences: what find-callers reports is RESOLVED; what the index holds UNBOUND
  (a ref with no symbol, named like the member) is disclosed by name and never counted in a wing
  or a total. A bare access bound to the member with no member_accesses row is anchored by the
  second arm of the site query, so the verb and the SQL still count the same population.

  Data route (M2): the PS spawns `query find-callers --name N --db D --resolved --json`. The port
  calls DRagLint.Query.Callers.ResolvedCallersForName on a read-only ISymbolStore opened BESIDE
  the TChartsIndex: that function IS the shared engine code the verb renders from, so there is no
  mirror, no JSON and no spawn. The PS exit-1-with-[] acceptance is an empty array here.

  PS traps closed: hashtable keys, -eq, -in and Group-Object are case-blind (SameText,
  TIStringComparer.Ordinal); Group-Object's group name keeps the FIRST-SEEN casing; the two
  Sort-Object calls go through TPsSort and `Sort-Object -Unique` is SortUniqueNames; the PS
  200-row refusal of the site query cannot fire (TChartsIndex.Query has no cap) and is not
  ported; `$x = if (...) { @() }` assigning $null does not exist here; Write-Host is not output. *)

interface

uses
  System.Generics.Collections, DRagLint.Core.Interfaces,
  DRagLint.Charts.Index, // dl:unit DRagLint.Charts.Index accepted -- the resolver, the SQL text escaper and CompareGroupKeys travel with TChartsIndex, so the refusal texts and the sort order cannot drift from the other questions
  DRagLint.Charts.Text;

const
  /// <summary>The writers wing only (who-writes).</summary>
  MODE_WRITE = 'write';
  /// <summary>The readers wing only (who-reads).</summary>
  MODE_READ = 'read';
  /// <summary>Both wings; reachable only by the data layer (ruling R5), never by a question id.</summary>
  MODE_BOTH = 'both';
  /// <summary>How many unbound same-file lines are listed before the rest is only counted (the PS LIMIT 12).</summary>
  UNREPORTED_LINES_MAX = 12;

type
  /// <summary>One Group-Routines row: a routine and how many access sites find-callers reported in it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.CollectMemberAccess (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.CrossCheckSites (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.GroupRoutines (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.Q.MemberAccess.RoutineRow (DRagLint.Charts.Q.MemberAccess.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Charts.MemberAccess, DRagLint.Charts.Q.MemberAccess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRoutineHits = record
    /// <summary>The caller's qualified name, in the casing first seen.</summary>
    Routine: string;
    /// <summary>The number of reported sites in that routine.</summary>
    Sites  : Integer;
  end;

  /// <summary>One access site: a file, a line AND a column.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.LoadSites (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.TMemberAccessData.Create (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.TMemberAccessData.SitesOf (DRagLint.Charts.MemberAccess.pas)</para>
  /// <para>Used in units: DRagLint.Charts.MemberAccess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteAnchor = record
    /// <summary>files.path of the file holding the site.</summary>
    Path: string;
    /// <summary>refs.start_line.</summary>
    Line: Integer;
    /// <summary>refs.start_col.</summary>
    Col : Integer;
  end;

  /// <summary>The refs of one kind that are named like the member but bound to no symbol (the PS Get-UnreportedAccess object).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.MemberAccess.FormatAccessCount (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.MemberAccess.TMemberAccessData.CountLabel (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.MemberAccess.UnreportedOf (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.UnreportedTail (DRagLint.Charts.MemberAccess.pas) ? (+2 more)</para>
  /// <para>Used in units: DRagLint.Charts.MemberAccess, DRagLint.Charts.Q.MemberAccess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUnreportedAccess = record
    /// <summary>'write' or 'read'.</summary>
    Kind     : string;
    /// <summary>How many sit in the member's own file.</summary>
    Same     : Integer;
    /// <summary>':&lt;line&gt;' per same-file ref, ascending, at most UNREPORTED_LINES_MAX.</summary>
    SameLines: TArray<string>;
    /// <summary>How many sit in other files (the PS field is called Else, a reserved word here).</summary>
    Elsewhere: Integer;
    /// <summary>Same + Elsewhere.</summary>
    Total    : Integer;
  end;

  /// <summary>One accessor that implements a property (the backing query row).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.BackingOf (DRagLint.Charts.MemberAccess.pas)</para>
  /// <para>Used in units: DRagLint.Charts.MemberAccess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TBackingAccessor = record
    /// <summary>symbols.qualified_name of the accessor.</summary>
    QName: string;
    /// <summary>symbols.name of the accessor.</summary>
    Name : string;
    /// <summary>member_accesses.accessor_kind: 'field' or 'method'.</summary>
    Kind : string;
  end;

  /// <summary>The collected facts of one member selection in one mode.</summary>
  /// <remarks>
  /// Built only by CollectMemberAccess, which hands the caller ownership. The site map
  /// is owned here and freed by the destructor; every other member is a value.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.MemberAccess.CollectMemberAccess (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.CrossCheckSites (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.MemberAccess.LoadSites (DRagLint.Charts.MemberAccess.pas) ?, DRagLint.Charts.Q.MemberAccess.RoutineRow (DRagLint.Charts.Q.MemberAccess.pas) ? (+4 more)</para>
  /// <para>Used in units: DRagLint.Charts.MemberAccess, DRagLint.Charts.Q.MemberAccess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TMemberAccessData = class
  private
    FSel             : TMemberSelection;
    FUnitName        : string;
    FMode            : string;
    FShowWrite       : Boolean;
    FShowRead        : Boolean;
    FTotalWrites     : Integer;
    FTotalReads      : Integer;
    FDistinctRoutines: Integer;
    FTotalSites      : Integer;
    FWriteRoutines   : TArray<TRoutineHits>;
    FReadRoutines    : TArray<TRoutineHits>;
    FWTop            : TRanked<TRoutineHits>;
    FRTop            : TRanked<TRoutineHits>;
    FMismatches      : TArray<string>;
    FCrossCheck      : string;
    FWU              : TUnreportedAccess;
    FRU              : TUnreportedAccess;
    FBacking         : TArray<TBackingAccessor>;
    FSites           : TObjectDictionary<string, TList<TSiteAnchor>>;
  public
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.MemberAccess.CollectMemberAccess (DRagLint.Charts.MemberAccess.pas)</para>
    /// <para>Calls: System.Generics.Collections.TObjectDictionary.Create/2</para>
    /// <para>constructor</para>
    /// <para>Writes: FSites</para>
    /// <seealso cref="System.Generics.Collections.TObjectDictionary.Create"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.CountLabel"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.Destroy"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.RoutinesLabel"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.SitesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FSites</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.CountLabel"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.Create"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.RoutinesLabel"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.SitesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The resolved field or property (Kind is 'field' or 'property').</summary>
    property Sel: TMemberSelection read FSel;
    /// <summary>UnitNameOf(Sel.Path).</summary>
    property UnitName: string read FUnitName;
    /// <summary>MODE_WRITE, MODE_READ or MODE_BOTH, as asked.</summary>
    property Mode: string read FMode;
    /// <summary>True when the writers wing is rendered (Mode is write or both).</summary>
    property ShowWrite: Boolean read FShowWrite;
    /// <summary>True when the readers wing is rendered (Mode is read or both).</summary>
    property ShowRead: Boolean read FShowRead;
    /// <summary>Write sites find-callers reports, whatever Mode renders.</summary>
    property TotalWrites: Integer read FTotalWrites;
    /// <summary>Read sites find-callers reports, whatever Mode renders.</summary>
    property TotalReads: Integer read FTotalReads;
    /// <summary>Case-blind distinct routines across the RENDERED modes only.</summary>
    property DistinctRoutines: Integer read FDistinctRoutines;
    /// <summary>Sites across the RENDERED modes only.</summary>
    property TotalSites: Integer read FTotalSites;
    /// <summary>The writers, ranked (Sites descending, then name); empty when not ShowWrite.</summary>
    property WriteRoutines: TArray<TRoutineHits> read FWriteRoutines;
    /// <summary>The readers, ranked; empty when not ShowRead.</summary>
    property ReadRoutines: TArray<TRoutineHits> read FReadRoutines;
    /// <summary>WriteRoutines capped; HiddenSites is the sites of the routines cut.</summary>
    property WTop: TRanked<TRoutineHits> read FWTop;
    /// <summary>ReadRoutines capped.</summary>
    property RTop: TRanked<TRoutineHits> read FRTop;
    /// <summary>One '&lt;routine&gt; &lt;mode&gt;: verb N, sql M' per shown routine where the two routes disagree.</summary>
    property Mismatches: TArray<string> read FMismatches;
    /// <summary>'agree' or 'mismatch: ...'; surfaced, never smoothed.</summary>
    property CrossCheck: string read FCrossCheck;
    /// <summary>The unbound writes named like the member.</summary>
    property WU: TUnreportedAccess read FWU;
    /// <summary>The unbound reads named like the member.</summary>
    property RU: TUnreportedAccess read FRU;
    /// <summary>The accessors of a property in query order; empty for a field.</summary>
    property Backing: TArray<TBackingAccessor> read FBacking;
    /// <summary>The sites of one routine in one mode (the PS $sites["routine|mode"] lookup).</summary>
    /// <param name="pRoutine">The routine's qualified name; case-blind.</param>
    /// <param name="pMode">MODE_WRITE or MODE_READ.</param>
    /// <returns>The sites in line, column order; empty when the index has none for that key.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.MemberAccess.CrossCheckSites (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.Q.MemberAccess.RoutineRow (DRagLint.Charts.Q.MemberAccess.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: if FSites.TryGetValue(pRoutine + '|' + pMode, List) then List.ToArray</para>
    /// <para>Reads: FSites</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.CountLabel"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.Create"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SitesOf(const pRoutine, pMode: string): TArray<TSiteAnchor>;
    /// <summary>The bundle header's own wording for one count (the PS $writesLabel / $readsLabel).</summary>
    /// <param name="pU">WU or RU.</param>
    /// <returns>'resolved &lt;kind&gt; sites reported by find-callers' plus the unreported tail; '' (the PS $null) when nothing is unreported.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.MemberAccess.Emit (DRagLint.Charts.Q.MemberAccess.pas)</para>
    /// <para>Calls: DRagLint.Charts.MemberAccess.UnreportedTail</para>
    /// <para>Returns: ''; 'resolved ' + pU.Kind + ' sites reported by find-callers' + UnreportedTail(pU, FSel)</para>
    /// <para>Reads: FSel</para>
    /// <seealso cref="DRagLint.Charts.MemberAccess.UnreportedTail"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.Create"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.Destroy"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.RoutinesLabel"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.SitesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountLabel(const pU: TUnreportedAccess): string;
    /// <summary>The routine count's own wording (the PS $routinesLabel).</summary>
    /// <returns>'routines reported by find-callers' when a rendered direction has unreported refs, else '' (the PS $null).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.MemberAccess.Emit (DRagLint.Charts.Q.MemberAccess.pas)</para>
    /// <para>Returns: ''; 'routines reported by find-callers'</para>
    /// <para>Reads: FShowWrite, FWU, FShowRead, FRU</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.CountLabel"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.Create"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.Destroy"/>
    /// <seealso cref="DRagLint.Charts.MemberAccess.TMemberAccessData.SitesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RoutinesLabel: string;
  end;

/// <summary>A count named for what it is (the PS Format-AccessCount).</summary>
/// <param name="pN">The number of sites find-callers reports.</param>
/// <param name="pU">The unreported refs of the same kind.</param>
/// <param name="pSel">The selection.</param>
/// <returns>'N resolved kind(s) reported by find-callers + ...' when pU.Total &gt; 0, else 'N kind' with a plural s unless N is 1.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.MemberAccess.ZeroNote (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.Q.MemberAccess.FocusTable (DRagLint.Charts.Q.MemberAccess.pas)</para>
/// <para>Calls: DRagLint.Charts.MemberAccess.UnreportedTail, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.Charts.MemberAccess.UnreportedTail"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FormatAccessCount(pN: Integer; const pU: TUnreportedAccess; const pSel: TMemberSelection): string;

/// <summary>The note for a zero in the rendered direction (the PS Get-ZeroNote).</summary>
/// <param name="pKind">'write' or 'read'.</param>
/// <param name="pU">The unreported refs of that kind.</param>
/// <param name="pOtherN">The other direction's reported count.</param>
/// <param name="pOtherU">The other direction's unreported refs.</param>
/// <param name="pSel">The selection.</param>
/// <returns>The zero, named, with the other direction's count beside it in brackets.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.MemberAccess.FocusTable (DRagLint.Charts.Q.MemberAccess.pas)</para>
/// <para>Calls: DRagLint.Charts.MemberAccess.FormatAccessCount</para>
/// <para>Returns: Head + ' (' + FormatAccessCount(pOtherN, pOtherU, pSel) + ')'</para>
/// <seealso cref="DRagLint.Charts.MemberAccess.FormatAccessCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ZeroNote(const pKind: string; const pU: TUnreportedAccess; pOtherN: Integer;
  const pOtherU: TUnreportedAccess; const pSel: TMemberSelection): string;

/// <summary>PS steps 1-5 plus Get-UnreportedAccess and the backing query for one member.</summary>
/// <param name="pIndex">The open index; not owned.</param>
/// <param name="pStore">A read-only store on the same file; not owned. It feeds ResolvedCallersForName.</param>
/// <param name="pTarget">The member's qualified or bare name.</param>
/// <param name="pMode">MODE_WRITE, MODE_READ or MODE_BOTH (case-blind).</param>
/// <param name="pCap">How many routines per wing are kept; Cap 20 is the PS default.</param>
/// <returns>The facts; the caller frees it.</returns>
/// <exception cref="EChartsQuestion">pMode is none of write, read, both.</exception>
/// <exception cref="EChartsIndex">The name is not in the index, is ambiguous, or is a method (the text is ResolveMemberSelection's).</exception>
/// <remarks>
/// MODE_BOTH is accepted so the data layer keeps the PS lines verbatim (ruling R5);
/// the question unit never passes it. Opens no connection of its own.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.MemberAccess.Emit (DRagLint.Charts.Q.MemberAccess.pas)</para>
/// <para>Calls: DRagLint.Charts.Index.TChartsIndex.ResolveMemberSelection, DRagLint.Charts.MemberAccess.BackingOf, DRagLint.Charts.MemberAccess.CanonicalMode, DRagLint.Charts.MemberAccess.CrossCheckSites, DRagLint.Charts.MemberAccess.GroupRoutines, DRagLint.Charts.MemberAccess.HitsOf, DRagLint.Charts.MemberAccess.LoadSites, DRagLint.Charts.MemberAccess.TMemberAccessData.Create, DRagLint.Charts.MemberAccess.UnreportedOf, DRagLint.Charts.Text.TRanked.TopRanked, DRagLint.Charts.Text.UnitNameOf, DRagLint.Query.Callers.ResolvedCallersForName, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/1, System.SysUtils.FreeAndNil</para>
/// <para>Returns: TMemberAccessData.Create</para>
/// <seealso cref="DRagLint.Charts.Index.TChartsIndex.ResolveMemberSelection"/>
/// <seealso cref="DRagLint.Charts.MemberAccess.BackingOf"/>
/// <seealso cref="DRagLint.Charts.MemberAccess.CanonicalMode"/>
/// <seealso cref="DRagLint.Charts.MemberAccess.CrossCheckSites"/>
/// <seealso cref="DRagLint.Charts.MemberAccess.GroupRoutines"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectMemberAccess(pIndex: TChartsIndex; const pStore: ISymbolStore; const pTarget, pMode: string;
  pCap: Integer): TMemberAccessData;

implementation

uses
  System.SysUtils,
  System.Classes, System.Generics.Defaults, DRagLint.Query.Callers, DRagLint.Charts.Question,
  DRagLint.Charts.PsSort, DRagLint.Charts.Sql;

const
  ENCL_SELECT = 'encl.qualified_name';

{ ---- TMemberAccessData ---- }

/// <summary>What find-callers does NOT report, as a ' + ...' tail (the PS Get-UnreportedTail).</summary>
/// <param name="pU">The unreported refs of one kind.</param>
/// <param name="pSel">The selection, for the member name and its file.</param>
/// <returns>'' when nothing is unreported.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.MemberAccess.FormatAccessCount (DRagLint.Charts.MemberAccess.pas), DRagLint.Charts.MemberAccess.TMemberAccessData.CountLabel (DRagLint.Charts.MemberAccess.pas)</para>
/// <para>Calls: DRagLint.Charts.Text.FileNameOf, Format</para>
/// <seealso cref="DRagLint.Charts.Text.FileNameOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UnreportedTail(const pU: TUnreportedAccess; const pSel: TMemberSelection): string; forward;

constructor TMemberAccessData.Create;
begin
  inherited Create;
  FSites:= TObjectDictionary<string, TList<TSiteAnchor>>.Create([doOwnsValues], TIStringComparer.Ordinal);
end;

destructor TMemberAccessData.Destroy;
begin
  FSites.Free;
  inherited Destroy;
end;

function TMemberAccessData.SitesOf(const pRoutine, pMode: string): TArray<TSiteAnchor>;
begin
  var List: TList<TSiteAnchor>;
  Result:= if FSites.TryGetValue(pRoutine + '|' + pMode, List) then List.ToArray else nil;
end;

function TMemberAccessData.CountLabel(const pU: TUnreportedAccess): string;
begin
  Result:= '';
  if pU.Total > 0 then
    Result:= 'resolved ' + pU.Kind + ' sites reported by find-callers' + UnreportedTail(pU, FSel);
end;

function TMemberAccessData.RoutinesLabel: string;
begin
  Result:= '';
  if (FShowWrite and (FWU.Total > 0)) or (FShowRead and (FRU.Total > 0)) then
    Result:= 'routines reported by find-callers';
end;

{ ---- the M7 texts ---- }

function UnreportedTail(const pU: TUnreportedAccess; const pSel: TMemberSelection): string;
begin
  Result:= '';
  if pU.Same > 0 then
    Result:= Result + Format(' + %d unbound %s(s) named %s in %s', [pU.Same, pU.Kind, pSel.Name, FileNameOf(pSel.Path)]);
  if pU.Elsewhere > 0 then
    Result:= Result + Format(' + %d unbound same-name %s(s) in other files (may be other symbols)', [pU.Elsewhere, pU.Kind]);
end;

function FormatAccessCount(pN: Integer; const pU: TUnreportedAccess; const pSel: TMemberSelection): string;
begin
  if pU.Total > 0 then
    Result:= Format('%d resolved %s(s) reported by find-callers%s', [pN, pU.Kind, UnreportedTail(pU, pSel)])
  else
  begin
    Result:= Format('%d %s', [pN, pU.Kind]);
    if pN <> 1 then
      Result:= Result + 's';
  end;
end;

function ZeroNote(const pKind: string; const pU: TUnreportedAccess; pOtherN: Integer;
  const pOtherU: TUnreportedAccess; const pSel: TMemberSelection): string;
begin
  var Head:= 'no ' + pKind + ' sites';
  if pU.Total > 0 then
    Head:= FormatAccessCount(0, pU, pSel);
  Result:= Head + ' (' + FormatAccessCount(pOtherN, pOtherU, pSel) + ')';
end;

{ ---- the collection ---- }

// PS Group-Routines (101-106): a case-blind group per caller whose name keeps the FIRST-SEEN casing,
// ranked Sites descending then name. The composite comparison is total, so the group order
// Group-Object hands Sort-Object cannot change the result.
function GroupRoutines(const pHits: TArray<TQueryCallerRow>): TArray<TRoutineHits>;
begin
  Result:= nil;
  var Position:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  try
    for var Hit in pHits do
    begin
      var At: Integer;
      if Position.TryGetValue(Hit.CallerQName, At) then
        Inc(Result[At].Sites)
      else
      begin
        Position.Add(Hit.CallerQName, Length(Result));
        SetLength(Result, Length(Result) + 1);  // dl:ok setlength-in-loop@ccdf -- REVIEWED SLZ-S11 2026-11-22: few members per class; growth cost not measurable
        Result[High(Result)].Routine:= Hit.CallerQName;
        Result[High(Result)].Sites:= 1;
      end;
    end;
  finally
    Position.Free;
  end;
  TPsSort<TRoutineHits>.Sort(Result,
    function(const pA, pB: TRoutineHits): Integer
    begin
      Result:= pB.Sites - pA.Sites;
      if Result = 0 then
        Result:= CompareGroupKeys(pA.Routine, pB.Routine);
    end);
end;

// The hits whose target is the selected member, in one mode (PS 89-94); an empty pMode keeps both.
function HitsOf(const pRows: TQueryCallerRows; const pQName, pMode: string): TArray<TQueryCallerRow>;
begin
  Result:= nil;
  for var Row in pRows do
    if SameText(Row.TargetQName, pQName) and ((pMode = '') or SameText(Row.Mode, pMode)) then
      Result:= Result + [Row];
end;

{ The key of one site. }
function SiteKeyOf(const pPath: string; pLine, pCol: Integer): string;
begin
  Result:= Format('%s|%d|%d', [pPath.ToLowerInvariant, pLine, pCol]);
end;

{ Splits the sites of the member into the two wings. The index stores `Inc(X)`, `SetLength(X, 3)` and a whole var / out
  argument as a read; such a site belongs to the writers (a var argument to both), as in `usages --rw`.
  pUse: site key -> its directions, for the sites that are not what the index says. }
procedure SplitHits(const pRows: TQueryCallerRows; const pQName: string; const pStore: ISymbolStore;
  pUse: TDictionary<string, TArray<string>>; out pWrites, pReads: TArray<TQueryCallerRow>);
begin
  pWrites:= nil;
  pReads:= nil;
  var Dirs:= NewUseDirections(pStore);
  for var Row in HitsOf(pRows, pQName, '') do
  begin
    var Modes:= Dirs.ChangeModesOf(Row);
    if (Length(Modes) <> 1) or not SameText(Modes[0], Row.Mode) then
      pUse.AddOrSetValue(SiteKeyOf(Row.FullPath, Row.CallSiteLine, Row.CallSiteCol), Modes);
    for var Mode in Modes do
      if SameText(Mode, MODE_WRITE) then
        pWrites:= pWrites + [Row]
      else if SameText(Mode, MODE_READ) then
        pReads:= pReads + [Row];
  end;
end;

// PS 162-184 verbatim: the two arms (the member or its accessor; a bare ref bound to the member)
function SiteSql(const pSel: TMemberSelection; const pShownNames: TArray<string>): string;
begin
  var Join:= TChartsIndex.EnclosingRoutineJoin('r');
  var QName:= TChartsIndex.SqlText(pSel.QName);
  var InList:= TChartsIndex.SqlInList(pShownNames);
  Result:=
    'SELECT ' + ENCL_SELECT + ' AS routine, ma.mode AS mode, f.path AS path,' + sLineBreak +
    '       r.start_line AS ln, r.start_col AS col' + sLineBreak +
    '  FROM member_accesses ma' + sLineBreak +
    '  JOIN refs r    ON r.id = ma.ref_id' + sLineBreak +
    '  JOIN symbols m ON m.id = ma.member_symbol_id' + sLineBreak +
    '  JOIN files f   ON f.id = r.file_id' + sLineBreak +
    '  LEFT JOIN symbols acc ON acc.id = ma.accessor_symbol_id' + sLineBreak +
    '  ' + Join + sLineBreak +
    ' WHERE (m.qualified_name = ''' + QName + '''' + sLineBreak +
    '        OR acc.qualified_name = ''' + QName + ''')' + sLineBreak +
    '   AND ' + ENCL_SELECT + ' IN (' + InList + ')' + sLineBreak +
    'UNION ALL' + sLineBreak +
    'SELECT ' + ENCL_SELECT + ' AS routine, r.kind AS mode, f.path AS path,' + sLineBreak +
    '       r.start_line AS ln, r.start_col AS col' + sLineBreak +
    '  FROM refs r' + sLineBreak +
    '  JOIN files f ON f.id = r.file_id' + sLineBreak +
    '  ' + Join + sLineBreak +
    ' WHERE r.symbol_id = ' + IntToStr(pSel.Id) + ' AND r.kind IN (''read'', ''write'')' + sLineBreak +
    '   AND NOT EXISTS (SELECT 1 FROM member_accesses ma WHERE ma.ref_id = r.id)' + sLineBreak +
    '   AND ' + ENCL_SELECT + ' IN (' + InList + ')' + sLineBreak +
    ' ORDER BY ln, col';
end;

// PS 139-197: one query for the SITE anchors of the shown routines, keyed "routine|mode"
procedure LoadSites(pIndex: TChartsIndex; pData: TMemberAccessData; pUse: TDictionary<string, TArray<string>>);

  procedure Put(const pKey: string; const pSite: TSiteAnchor);
  begin
    var List: TList<TSiteAnchor>;
    if not pData.FSites.TryGetValue(pKey, List) then
    begin
      List:= TList<TSiteAnchor>.Create;
      pData.FSites.Add(pKey, List);
    end;
    List.Add(pSite);
  end;

begin
  var Names: TArray<string>:= nil;
  for var Row in pData.FWTop.Shown do
    Names:= Names + [Row.Routine];
  for var Row in pData.FRTop.Shown do
    Names:= Names + [Row.Routine];
  Names:= SortUniqueNames(Names);
  if Length(Names) = 0 then
    Exit;
  var Rows:= pIndex.Query(SiteSql(pData.FSel, Names));
  try
    for var Row in Rows do
    begin
      var Site: TSiteAnchor;
      Site.Path:= Row.S('path');
      Site.Line:= Row.I('ln');
      Site.Col:= Row.I('col');
      var Modes: TArray<string>;
      if not pUse.TryGetValue(SiteKeyOf(Site.Path, Site.Line, Site.Col), Modes) then
        Modes:= [Row.S('mode')];
      for var Mode in Modes do
        Put(Row.S('routine') + '|' + Mode, Site);
    end;
  finally
    Rows.Free;
  end;
end;

// PS 203-214: the verb and the SQL are two routes to one fact; a disagreement is a finding
procedure CrossCheckSites(pData: TMemberAccessData);
begin
  pData.FMismatches:= nil;
  var Pairs: array[0..1] of record
    Rows: TArray<TRoutineHits>;
    Mode: string;
  end;
  Pairs[0].Rows:= pData.FWTop.Shown;
  Pairs[0].Mode:= MODE_WRITE;
  Pairs[1].Rows:= pData.FRTop.Shown;
  Pairs[1].Mode:= MODE_READ;
  for var Pair in Pairs do
    for var Row in Pair.Rows do
    begin
      var Found:= Length(pData.SitesOf(Row.Routine, Pair.Mode));
      if Found <> Row.Sites then
        pData.FMismatches:= pData.FMismatches +
          [Format('%s %s: verb %d, sql %d', [Row.Routine, Pair.Mode, Row.Sites, Found])];
    end;
  pData.FCrossCheck:= 'agree';
  if Length(pData.FMismatches) > 0 then
    pData.FCrossCheck:= 'mismatch: ' + string.Join('; ', pData.FMismatches);
end;

// PS 342-364 Get-UnreportedAccess: refs of one kind named like the member and bound to nothing
function UnreportedOf(pIndex: TChartsIndex; const pSel: TMemberSelection; const pKind: string): TUnreportedAccess;
begin
  Result:= Default(TUnreportedAccess);
  Result.Kind:= pKind;
  var Nm:= TChartsIndex.SqlText(pSel.Name);
  var Pth:= TChartsIndex.SqlText(pSel.Path);
  var Unbound:= 'r.kind = ''' + pKind + ''' AND r.symbol_id IS NULL AND lower(r.name_text) = lower(''' + Nm + ''')';
  var Counts:= pIndex.Query(
    'SELECT (f.path = ''' + Pth + ''') AS same, COUNT(*) AS c' + sLineBreak +
    '  FROM refs r JOIN files f ON f.id = r.file_id' + sLineBreak +
    ' WHERE ' + Unbound + sLineBreak +
    ' GROUP BY (f.path = ''' + Pth + ''')');
  try
    for var Row in Counts do
      if Row.I('same') = 1 then
        Result.Same:= Row.I('c')
      else
        Result.Elsewhere:= Row.I('c');
  finally
    Counts.Free;
  end;
  if Result.Same > 0 then
  begin
    var Lines:= pIndex.Query(
      'SELECT r.start_line AS ln FROM refs r JOIN files f ON f.id = r.file_id' + sLineBreak +  // dl:ok sql-injection-concat@6442 -- REVIEWED 2026-10-17: Pth comes from TChartsIndex.SqlText and the rest is constant text or an integer; TChartsIndex.Query takes text, as the PS did
      ' WHERE ' + Unbound + ' AND f.path = ''' + Pth + '''' + sLineBreak +
      ' ORDER BY r.start_line LIMIT ' + IntToStr(UNREPORTED_LINES_MAX));
    try
      for var Row in Lines do
        Result.SameLines:= Result.SameLines + [':' + IntToStr(Row.I('ln'))];
    finally
      Lines.Free;
    end;
  end;
  Result.Total:= Result.Same + Result.Elsewhere;
end;

// PS 440-458: the accessors of a property, in name order; a field has none
function BackingOf(pIndex: TChartsIndex; const pSel: TMemberSelection): TArray<TBackingAccessor>;
begin
  Result:= nil;
  if not SameText(pSel.Kind, 'property') then
    Exit;
  var Rows:= pIndex.Query(
    'SELECT DISTINCT acc.qualified_name AS acc, acc.name AS nm, ma.accessor_kind AS k' + sLineBreak +
    '  FROM member_accesses ma' + sLineBreak +
    '  JOIN symbols m   ON m.id = ma.member_symbol_id' + sLineBreak +
    '  JOIN symbols acc ON acc.id = ma.accessor_symbol_id' + sLineBreak +
    ' WHERE m.qualified_name = ''' + TChartsIndex.SqlText(pSel.QName) + '''' + sLineBreak +
    ' ORDER BY acc.name');
  try
    for var Row in Rows do
    begin
      var Acc: TBackingAccessor;
      Acc.QName:= Row.S('acc');
      Acc.Name:= Row.S('nm');
      Acc.Kind:= Row.S('k');
      Result:= Result + [Acc];
    end;
  finally
    Rows.Free;
  end;
end;

// the PS ValidateSet, which gave the refusal for free
function CanonicalMode(const pMode: string): string;
begin
  if SameText(pMode, MODE_WRITE) then
    Exit(MODE_WRITE);
  if SameText(pMode, MODE_READ) then
    Exit(MODE_READ);
  if SameText(pMode, MODE_BOTH) then
    Exit(MODE_BOTH);
  raise EChartsQuestion.Create(pMode + ' is not a mode');
end;

function CollectMemberAccess(pIndex: TChartsIndex; const pStore: ISymbolStore; const pTarget, pMode: string;
  pCap: Integer): TMemberAccessData;
begin
  var Mode:= CanonicalMode(pMode);
  Result:= TMemberAccessData.Create;
  var Built:= False;
  var Use:= TDictionary<string, TArray<string>>.Create;
  try
    Result.FMode:= Mode;
    Result.FShowWrite:= (Mode = MODE_WRITE) or (Mode = MODE_BOTH);
    Result.FShowRead:= (Mode = MODE_READ) or (Mode = MODE_BOTH);
    { ---- 1. the selection, REFUSING an ambiguous name ---- }
    var Found: Boolean;
    Result.FSel:= pIndex.ResolveMemberSelection(pTarget, ['field', 'property'], False, RESOLVE_HINT_DEFAULT, Found);
    Result.FUnitName:= UnitNameOf(Result.FSel.Path);
    { ---- 2. the routines and the TOTALS, uncapped, from the engine's own routine ---- }
    var Rows:= ResolvedCallersForName(pStore, Result.FSel.Name);
    var WriteHits, ReadHits: TArray<TQueryCallerRow>;
    SplitHits(Rows, Result.FSel.QName, pStore, Use, WriteHits, ReadHits);
    Result.FTotalWrites:= Length(WriteHits);
    Result.FTotalReads:= Length(ReadHits);
    var Rendered: TArray<TQueryCallerRow>:= nil;
    if Result.FShowWrite then
    begin
      Result.FWriteRoutines:= GroupRoutines(WriteHits);
      Rendered:= Rendered + WriteHits;
    end;
    if Result.FShowRead then
    begin
      Result.FReadRoutines:= GroupRoutines(ReadHits);
      Rendered:= Rendered + ReadHits;
    end;
    var Distinct:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
    try
      for var Hit in Rendered do
        Distinct.AddOrSetValue(Hit.CallerQName, True);
      Result.FDistinctRoutines:= Distinct.Count;
    finally
      Distinct.Free;
    end;
    Result.FTotalSites:= Length(Rendered);
    { ---- 3. rank, cap and DISCLOSE (the site function is passed: HiddenSites is summed) ---- }
    var SiteCount:= function(pRow: TRoutineHits): Integer
      begin
        Result:= pRow.Sites;
      end;
    Result.FWTop:= TRanked<TRoutineHits>.TopRanked(Result.FWriteRoutines, pCap, SiteCount);
    Result.FRTop:= TRanked<TRoutineHits>.TopRanked(Result.FReadRoutines, pCap, SiteCount);
    { ---- 4./5. the site anchors for the shown routines, and the cross-check ---- }
    LoadSites(pIndex, Result, Use);
    CrossCheckSites(Result);
    { ---- the unreported populations (both kinds always) and the backing ---- }
    Result.FWU:= UnreportedOf(pIndex, Result.FSel, MODE_WRITE);
    Result.FRU:= UnreportedOf(pIndex, Result.FSel, MODE_READ);
    Result.FBacking:= BackingOf(pIndex, Result.FSel);
    Built:= True;
  finally
    Use.Free;
    if not Built then
      FreeAndNil(Result);
  end;
end;

end.
