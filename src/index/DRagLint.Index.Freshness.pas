unit DRagLint.Index.Freshness;

/// <summary>Is this index still describing the source on disk? A warn-only
/// sweep over the DB's own file rows, comparing recorded mtime against the
/// filesystem.</summary>
/// <remarks>
/// <para>Backs the 2026-08-13 owner ruling ("a stale DB is not authoritative;
/// the answer is to rescan, not to report") --
/// `docs\superpowers\specs\2026-08-13-db-authority-and-freshness.md`. This is
/// the DECISION-FREE half of it: the sweep and a note on stderr. The ruling's
/// open questions -- where the gate lives, and whether a failed gate refuses,
/// warns, or auto-reindexes -- are NOT answered here. A warning changes no
/// output and no exit code, so it cannot pre-empt them.</para>
///
/// <para>WHY THIS IS NOT DRagLint.Project.Coherence, which already compares the
/// same two numbers. ComputeCoherence is driven by the PROJECT MEMBER LIST and
/// is the better instrument where a .dproj is in hand -- the ruling explicitly
/// wants member units, not DB rows, because a DB can hold ghost rows that no
/// reindex evicts (INBOX-ignored-files-already-indexed-are-never-evicted: YADF's
/// DB reports 18 files where the compile closure is 9). But an ordinary consumer
/// command has a --db and frequently no project file at all, so the member list
/// is not available at the point where the warning has to be emitted. This
/// sweep therefore asks the DB's rows, and handles ghosts by NOT counting them
/// as staleness -- see TFreshnessReport.Missing.</para>
///
/// <para>THE MTIME EXPRESSION IS NOT REINVENTED HERE, AND ONCE IT WAS.
/// The indexer writes `DateTimeToUnix(TFile.GetLastWriteTime(P), False)`
/// (`DRagLint.Core.Indexer.pas:882`); this unit read it back with `FileAge`,
/// which is a different Win32 path applying the CURRENT utc offset instead of
/// the file's own. The two agreed for every file dated in the current
/// daylight-saving period and disagreed by exactly one hour for every file dated
/// in the other, so the note fired on every command against every index while
/// being false for every file it named. The single reader is now
/// `DRagLint.Core.FileTime.TryGetFileMTimeUnix`, which carries the mechanism and
/// the measurement.</para>
///
/// <para>Getting this wrong does not fail loudly -- it reports files as changed
/// on every command, which reads as a broken index rather than a broken check,
/// and trains the reader to ignore the one signal that says an answer is not
/// trustworthy.</para>
///
/// <para>SILENCE IS NOT A CLAIM OF FRESHNESS. This is an mtime fast path, and
/// the ruling's own concern #3 records why that is not a proof: a file restored
/// from backup or checked out at an older revision has an mtime OLDER than the
/// DB and DIFFERENT content. `ISymbolStore.FileIsUpToDate` takes mtime AND sha
/// for that reason, but a sha means reading every file, which is not affordable
/// on every command. So fvFresh means "nothing detected by the fast path", and
/// the note wording must not promise more.</para>
///
/// <para>All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.</para>
/// </remarks>

interface

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces
  ;

const
  /// <summary>DB-level meta key: unix seconds at which a COMPLETED index run
  /// last stamped this database.</summary>
  /// <remarks>Written beside the indexer fingerprint and for the same reason --
  /// only after a walk that ran to completion, so an interrupted run leaves the
  /// old value and the next run still knows it must look.</remarks>
  INDEXED_AT_KEY = 'indexed_at_unix';

type
  /// <summary>Three outcomes, and folding any two together is worse than not
  /// checking at all.</summary>
  /// <remarks>
  /// fvUnknown exists so "I cannot tell" never renders as "fresh".
  /// It is the honest answer for an index written before the stamp existed.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.Freshness.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFreshnessVerdict = (fvFresh, fvStale, fvUnknown);

  /// <summary>What one freshness sweep found.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Common.pas) ?, [drag-lint]declaration (DRagLint.CLI.RenewHint.pas) ?, [drag-lint]declaration (DRagLint.Index.Freshness.pas) ?, [drag-lint]DRagLint.Charts.AskVerb.ProbeDb (DRagLint.Charts.AskVerb.pas) ?, [drag-lint]DRagLint.Charts.AskVerb.TAskRun.CheckFreshness (DRagLint.Charts.AskVerb.pas) ?, [drag-lint]DRagLint.Charts.Producer.Delphi.Freshness (DRagLint.Charts.Producer.Delphi.pas) ?, [drag-lint]DRagLint.CLI.Common.AddStalenessPairs (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.Common.EndCliRunState (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ComputeInfoIndexVerdict (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.RenewHint.StaleIndexNote (DRagLint.CLI.RenewHint.pas) ?, [drag-lint]DRagLint.CLI.StaleReindex.ProbeProjectIndex (DRagLint.CLI.StaleReindex.pas) ?,
  /// [drag-lint]DRagLint.Index.Freshness.FreshnessNote (DRagLint.Index.Freshness.pas) ?, [drag-lint]DRagLint.Index.Freshness.ProbeIndexFreshness (DRagLint.Index.Freshness.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.NoteFor (DRagLint.MCP.Server.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Charts.AskVerb, [drag-lint]DRagLint.Charts.Producer.Delphi, [drag-lint]DRagLint.CLI.Common, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.RenewHint, [drag-lint]DRagLint.CLI.StaleReindex, [drag-lint]DRagLint.Index.Freshness, [drag-lint]DRagLint.MCP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFreshnessReport = record
    /// <summary>fvStale iff at least one still-present file's mtime differs.</summary>
    Verdict : TFreshnessVerdict;
    /// <summary>File rows compared.</summary>
    Checked : Integer;
    /// <summary>Files whose on-disk mtime differs from the recorded one.</summary>
    Changed : Integer;
    /// <summary>Rows whose file is GONE from disk. Counted, reported, and
    /// deliberately NOT treated as staleness: a never-evicted ghost row is a
    /// known separate defect, and letting it raise a staleness warning on every
    /// command would make the warning worthless.</summary>
    Missing : Integer;
    /// <summary>Up to AMaxExamples changed paths, so the note can name one.</summary>
    Examples: TArray<string>;
    /// <summary>Populated only for fvUnknown: why no verdict was reached.</summary>
    Reason  : string;
    /// <summary>schema_meta scan_type of the index ('project' for an
    /// index --project DB, '' or 'folder' otherwise); FreshnessNote picks the
    /// repair command from it.</summary>
    ScanType: string;
  end;

/// <summary>Compare every file row's recorded mtime against the filesystem.</summary>
/// <param name="AStore">An open store. Not modified.</param>
/// <param name="AMaxExamples">How many changed paths to keep for the message.</param>
/// <returns>A report; fvUnknown when the DB carries no INDEXED_AT_KEY stamp,
/// because an index written before this existed cannot be judged.</returns>
/// <remarks>
/// One query plus one stat per row. Never raises: an unreadable path
/// counts as Missing, on the principle that a freshness check must not be able
/// to break the command it is advising.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.ProbeDb (DRagLint.Charts.AskVerb.pas), DRagLint.CLI.Common.AddStalenessPairs (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas), DRagLint.CLI.OtherVerbs.ComputeInfoIndexVerdict (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.StaleReindex.ProbeProjectIndex (DRagLint.CLI.StaleReindex.pas) (+8 more)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileStamps, DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue, DRagLint.Index.Freshness.SweepStampStates</para>
/// <para>Returns: Default(TFreshnessReport)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileStamps"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue"/>
/// <seealso cref="DRagLint.Index.Freshness.SweepStampStates"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProbeIndexFreshness(const AStore: ISymbolStore;
  AMaxExamples: Integer = 3): TFreshnessReport;

/// <summary>The one-line stderr note for a report, or '' when there is nothing
/// actionable to say.</summary>
/// <param name="AReport">A report from ProbeIndexFreshness.</param>
/// <param name="ADbPath">Database path, named so the reader knows which index.</param>
/// <returns>Empty for fvFresh and for fvUnknown -- see the remarks.</returns>
/// <remarks>
/// The repair names the form that is right for the DB (1.67 M-02): a PROJECT
/// index (AReport.ScanType = 'project') is refreshed with
/// `index --project <file.dproj> --db`, never `index <dir> --db` -- the folder
/// form widens a project DB and index refuses it; any other index keeps the
/// folder form. Same rule as DRagLint.CLI.Common.IndexRemedyFor.
/// fvUnknown returns EMPTY on purpose, and that is the one place this
/// unit bends the "never fold UNKNOWN into FRESH" rule: every index built before
/// the stamp existed is fvUnknown, so speaking would put a line on every command
/// until the whole tree is reindexed, and a warning that always fires is one
/// nobody reads. The verdict is still fvUnknown in the record for any caller
/// that wants to render it; only this convenience line stays quiet.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RenewHint.StaleIndexNote (DRagLint.CLI.RenewHint.pas)</para>
/// <para>Calls: System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
/// <para>Returns: ''</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FreshnessNote(const AReport: TFreshnessReport; const ADbPath: string): string;

/// <summary>EVERY file row whose on-disk mtime (or, v170 FIXDOC, recorded size) differs from the recorded one --
/// the full list, where ProbeIndexFreshness keeps only a few examples.</summary>
/// <param name="AStore">An open store (read-only is enough). Not modified.</param>
/// <returns>Changed paths in the stored form, in GetAllFileStamps order; empty
/// when nothing changed or AStore is nil.</returns>
/// <remarks>
/// <para>Same comparison as ProbeIndexFreshness, through the same helper, so the
/// two can never disagree on what "changed" means: a row whose recorded mtime is
/// absent (0) counts as CHANGED, and a row whose file is gone from disk is NOT
/// listed (it is a ghost row, not staleness -- see TFreshnessReport.Missing).</para>
/// <para>Does NOT consult the DB-level INDEXED_AT_KEY stamp: a list of paths
/// cannot say "unknown". A caller that must not treat an unstamped index as
/// fresh checks GetMetaValue(INDEXED_AT_KEY) itself, as RefreshOwner does.</para>
/// <para>One query plus one stat per row. Store errors propagate.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CodeList.ReadAnswer (DRagLint.CLI.CodeList.pas), DRagLint.CLI.DocCoverage.Measure (DRagLint.CLI.DocCoverage.pas), DRagLint.CLI.DocVerbs.StaleFactSources (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.CountStaleFilesWithoutCallEdges (DRagLint.CLI.LintRun.pas), DRagLint.Doc.Batch.DocFilesDisagreeingWithSource (DRagLint.Doc.Batch.pas) (+5 more)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.GetAllFileStamps, DRagLint.Index.Freshness.SweepStampStates</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileStamps"/>
/// <seealso cref="DRagLint.Index.Freshness.SweepStampStates"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ChangedFilePaths(const AStore: ISymbolStore): TArray<string>;

type
  /// <summary>The disk state of one stored file stamp: same stamp, another mtime or recorded size, or no file.</summary>
  TStampState = (ssSame, ssChanged, ssGone);

/// <summary>The disk state of every stamp, as the per-file read (TryGetFileMTimeUnix) gives it.</summary>
/// <param name="AStamps">Stored stamps; not modified.</param>
/// <param name="AStates">Out: one state per stamp, in AStamps order.</param>
/// <param name="AListedFolders">Out: how many folders were read by one listing.</param>
/// <remarks>
/// <para>1.70 LIBSPEED2: a folder that holds at least 8 stamps is read with ONE listing
/// (DRagLint.Core.FileTime.ListFolderMTimesUnix); a stamp whose listed write time equals the stored one is ssSame.
/// Every other stamp -- not listed, another time, another name -- takes the per-file read, which alone decides
/// ssChanged and ssGone. The listing reads the same FILETIME as the per-file read, so the answers are equal; the one
/// window where they can differ is NTFS updating a folder entry lazily while a writer still holds the file open.
/// The library (7207 files in 339 folders) is swept in about a fifth of the per-file time.</para>
/// <para>v170 FIXDOC: a stamp whose recorded Size (when not 0) differs from the disk is ssChanged even when the mtime
/// matches -- the mtime is unix seconds, so a rewrite in the second the index stamped the file keeps it.</para>
/// <para>Never raises for a missing or unreadable file or folder.</para>
/// </remarks>
procedure SweepStampStates(const AStamps: TArray<TFileStamp>; out AStates: TArray<TStampState>;
  out AListedFolders: Integer);

implementation

uses
  DRagLint.Core.FileTime;


const
  { A folder holding at least this many stamps is read by one listing (SweepStampStates). }
  FOLDER_LISTING_MIN = 8;

{ v170 FIXDOC: the mtime is stored in unix SECONDS, so a file rewritten in the second the index stamped it (an
  index followed at once by `document --apply`) keeps its stamp. A recorded size that differs from the disk says
  changed; 0 is "not recorded" and is never compared. }
function SizeDiffers(const AStamp: TFileStamp; ADiskSize: Int64): Boolean;
begin
  Result:= (AStamp.Size > 0) and (AStamp.Size <> ADiskSize);
end;

{ The ONE comparison rule. TryGetFileMTimeUnix, never FileAge -- see the note
  in ProbeIndexFreshness for the one-hour DST defect FileAge caused. }
function StampState(const AStamp: TFileStamp): TStampState;
var
  DiskUnix: Int64;
  DiskSize: Int64;
begin
  if not TryGetFileMTimeAndSize(AStamp.Path, DiskUnix, DiskSize) then Exit(ssGone);
  Result:= if (DiskUnix <> AStamp.MTimeUnix) or SizeDiffers(AStamp, DiskSize) then ssChanged else ssSame;
end; // function

procedure SweepStampStates(const AStamps: TArray<TFileStamp>; out AStates: TArray<TStampState>;
  out AListedFolders: Integer);
var
  Paths : TArray<string>;
  Found : TArray<Boolean>;
  MTimes: TArray<Int64>;
  Sizes : TArray<Int64>;
begin
  SetLength(Paths, Length(AStamps));
  for var I: Integer:= 0 to High(AStamps) do Paths[I]:= AStamps[I].Path;
  AListedFolders:= ListFolderMTimesUnix(Paths, FOLDER_LISTING_MIN, Found, MTimes, Sizes);
  SetLength(AStates, Length(AStamps));
  for var I: Integer:= 0 to High(AStamps) do  // dl:ok index-possibly-out-of-range@9efc -- REVIEWED 2026-12-18 LIBSPEED2:  Found and MTimes have one entry per path (ListFolderMTimesUnix)
    AStates[I]:= if Found[I] and (MTimes[I] = AStamps[I].MTimeUnix) and not SizeDiffers(AStamps[I], Sizes[I]) then ssSame
      else StampState(AStamps[I]);
end; // procedure

const
  { schema_meta scan_type key / value, as DRagLint.CLI.Common SCAN_TYPE_KEY /
    SCAN_TYPE_PROJECT write them (an index unit cannot use the CLI unit). }
  FRESH_SCAN_TYPE_KEY     = 'scan_type';
  FRESH_SCAN_TYPE_PROJECT = 'project';

function ChangedFilePaths(const AStore: ISymbolStore): TArray<string>;
var
  Stamps: TArray<TFileStamp>;
  States: TArray<TStampState>;
  Listed: Integer;
begin
  Result:= nil;
  if AStore = nil then Exit;
  Stamps:= AStore.GetAllFileStamps;
  SweepStampStates(Stamps, States, Listed);
  for var I: Integer:= 0 to High(Stamps) do  // dl:ok index-possibly-out-of-range@1a67 -- REVIEWED 2026-12-18 LIBSPEED2:  SweepStampStates returns one state per stamp
    if States[I] = ssChanged then Result:= Result + [Stamps[I].Path];
end; // function

function ProbeIndexFreshness(const AStore: ISymbolStore;
  AMaxExamples: Integer = 3): TFreshnessReport;
var
  Stamps  : TArray<TFileStamp> ;
  States  : TArray<TStampState>;
  Listed  : Integer            ;
  S       : TFileStamp         ;
  State   : TStampState        ;
begin
  Result := Default(TFreshnessReport);
  Result.Verdict := fvUnknown;

  if AStore = nil then
  begin
    Result.Reason := 'no store';
    Exit;
  end;
  Result.ScanType := AStore.GetMetaValue(FRESH_SCAN_TYPE_KEY);

  { The DB-level stamp is asked FIRST and is not merely informational: without
    it there is no evidence the index was ever completed by an engine that knew
    to record one, so a clean mtime sweep would be answering a question the DB
    cannot support. }
  if AStore.GetMetaValue(INDEXED_AT_KEY) = '' then
  begin
    Result.Reason := 'index predates the freshness stamp; reindex to enable the check';
    Exit;
  end;

  Stamps := AStore.GetAllFileStamps;
  SweepStampStates(Stamps, States, Listed);
  for var I: Integer:= 0 to High(Stamps) do  // dl:ok index-possibly-out-of-range@1a67 -- REVIEWED 2026-12-18 LIBSPEED2:  SweepStampStates returns one state per stamp
  begin
    S:= Stamps[I];
    { THIS USED TO BE FileAge, AND THAT WAS THE DEFECT -- see
      DRagLint.Core.FileTime for the mechanism and the measurement.

      The comment that stood here named the right risk and then mis-priced it.
      It said FileAge "must produce the SAME number the indexer wrote", and
      asserted that DLTester DLT.T2f1.IndexFreshness's F1 proved it. F1 cannot: it creates
      its fixture files during the run, so every file it indexes carries an mtime
      in the CURRENT daylight-saving period -- the one period in which FileAge and
      TFile.GetLastWriteTime agree. The guard could only ever be fed the input
      that passes.

      What it cost: on 2026-09-14 the note claimed 3,258 of 7,001 library files
      had changed immediately after a complete from-scratch re-parse in which
      nothing had changed, and it fired on EVERY command against EVERY index.

      TryGetFileMTimeUnix keeps the property FileAge was chosen for -- it reports
      failure by returning False rather than raising, so a freshness check still
      cannot break the command it is advising -- and reads the FILETIME directly,
      which is already UTC and so has no DST period to get wrong.
      DLTester DLT.T2f1.IndexFreshnessDst is the guard that CAN fail: its fixture is
      back-dated into the other period. The read now lives in StampState,
      shared with ChangedFilePaths so the two sweeps cannot drift apart; 1.70 LIBSPEED2:
      SweepStampStates answers ssSame from a folder listing (same FILETIME) and asks StampState for the rest. }
    State:= States[I];
    if State = ssGone then
    begin
      Inc(Result.Missing);
      Continue;
    end;
    Inc(Result.Checked);
    if State = ssChanged then
    begin
      Inc(Result.Changed);
      if Length(Result.Examples) < AMaxExamples then
        Result.Examples := Result.Examples + [S.Path];
    end;
  end;

  Result.Verdict := if Result.Changed > 0 then fvStale else fvFresh;
end;

function FreshnessNote(const AReport: TFreshnessReport; const ADbPath: string): string;
var Extra: string;
begin
  Result := '';
  if AReport.Verdict <> fvStale then Exit;

  Extra := '';
  if Length(AReport.Examples) > 0 then
    Extra := ' e.g. ' + TPath.GetFileName(AReport.Examples[0]);

  { Names the count, one example, and the repair -- in that order, because a
    warning that does not say what to do about it gets read once and then
    ignored. The repair is the incremental form on purpose: the ruling is
    "refresh, do not full-reindex". }
  var Remedy: string := if SameText(AReport.ScanType, FRESH_SCAN_TYPE_PROJECT)
    then 'this is a PROJECT index, so refresh it with: drag-lint index --project <file.dproj> --db '
    else 'refresh with: drag-lint index <dir> --db ';
  Result := Format(
    'drag-lint: note: %d of %d indexed file(s) changed since this index was built%s.' +
    ' Answers may be stale -- %s%s',
    [AReport.Changed, AReport.Checked, Extra, Remedy, ADbPath]);
end;

end.
