unit DRagLint.Core.FileTime;

/// <summary>One way to read a file's last-write time as the unix epoch the
/// indexer stores, so a reader and the writer cannot drift apart.</summary>
/// <remarks>
/// <para>WHY THIS UNIT EXISTS. The indexer writes mtimes with
/// `DateTimeToUnix(TFile.GetLastWriteTime(P), False)`
/// (DRagLint.Core.Indexer.pas:882). Two readers instead used `FileAge`, which is
/// a DIFFERENT Win32 path, and the RTL says so in its own source
/// (System.SysUtils.FileAgeInternal):</para>
///
/// <para>`// FileAge uses the current TimeZone/time-offset.`
/// `// To use the file's TimeZone, System.IOUtils.TFile.GetLastWriteTime should be used.`</para>
///
/// <para>`FileTimeToLocalFileTime` applies the UTC offset in force NOW;
/// `TFile.GetLastWriteTime` applies the offset in force WHEN THE FILE WAS
/// WRITTEN. So the two agree for every file dated in the current daylight-saving
/// period and disagree by exactly one hour for every file dated in the other
/// one. Measured 2026-09-14: the freshness note claimed 3,258 of 7,001 library
/// files had changed immediately after a complete from-scratch re-parse in which
/// nothing had changed and 100% of the stored stamps were correct.</para>
///
/// <para>WHY THE RAW FILETIME AND NOT A LOCAL TDateTime. A FILETIME is already
/// UTC, so converting it straight to a unix epoch involves no time zone at all
/// and therefore has no DST period to get wrong. That it equals what the writer
/// stores is MEASURED, not argued: across the two library indexes, 16,586 of
/// 16,586 stored stamps equal the floor of the file's true UTC epoch, which is
/// exactly what this computes.</para>
///
/// <para>NON-RAISING BY CONTRACT. A freshness check must not be able to break
/// the command it is advising, so a missing, denied or locked file returns False
/// rather than raising -- the property the callers previously got from FileAge
/// and the reason they chose it over TFile.GetLastWriteTime. The locked-file
/// fallback via FindFirstFile is kept for the same reason the RTL keeps it: a
/// share-exclusive file is common here (the IDE holds units open) and must stay
/// measurable rather than silently counting as absent.</para>
///
/// <para>All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.</para>
/// </remarks>

interface

/// <summary>The file's last-write time as seconds since the unix epoch, UTC.</summary>
/// <param name="APath">Full path to a file. A directory is not a file and
/// returns False, matching FileAge.</param>
/// <param name="AMTimeUnix">Set to the epoch on success; 0 otherwise.</param>
/// <returns>False when the path does not exist, is a directory, or cannot be
/// read at all. Never raises.</returns>
/// <remarks>
/// Truncates sub-second precision downwards, which is what
/// `SecondsBetween` does on the writer's side and what the stored stamps show.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Analysis.LintTree.CollectUnchecked (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.PurityStage.TPurityRun.ScanFiles (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.VerifyEdit.UnitsTheIndexMissed (DRagLint.CLI.VerifyEdit.pas), DRagLint.Core.FileTime.FileMTimeUnix (DRagLint.Core.FileTime.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.EditedSinceIndexed (DRagLint.Lint.UsesAudit.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Core.FileTime.TryGetFileMTimeAndSize</para>
/// <para>Returns: TryGetFileMTimeAndSize(APath, AMTimeUnix, Size)</para>
/// <seealso cref="DRagLint.Core.FileTime.TryGetFileMTimeAndSize"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TryGetFileMTimeUnix(const APath: string; out AMTimeUnix: Int64): Boolean;

/// <summary>The file's last-write time (as TryGetFileMTimeUnix) and its size in bytes, from the same one read.</summary>
/// <param name="pPath">Full path to a file; a directory returns False.</param>
/// <param name="pMTimeUnix">Out: unix seconds UTC on success; 0 otherwise.</param>
/// <param name="pSize">Out: size in bytes on success; 0 otherwise.</param>
/// <returns>False when the path does not exist, is a directory, or cannot be read at all. Never raises.</returns>
/// <remarks>
/// v170 FIXDOC: the freshness sweep compares the recorded size too, because a rewrite in the same second
/// the index stamped the file keeps the unix-second mtime.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.FileTime.TryGetFileMTimeUnix (DRagLint.Core.FileTime.pas), DRagLint.Doc.GitSince.THgDays.DayOf (DRagLint.Doc.GitSince.pas), DRagLint.Index.Freshness.StampState (DRagLint.Index.Freshness.pas), DRagLint.Report.RoutineHistory.THoverStore.LineOf (DRagLint.Report.RoutineHistory.pas)</para>
/// <para>Calls: DRagLint.Core.FileTime.FileTimeToUnix, FindFirstFile, GetFileAttributesEx, Int64, PChar</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: pMTimeUnix (out), pSize (out)</para>
/// <seealso cref="DRagLint.Core.FileTime.FileTimeToUnix"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TryGetFileMTimeAndSize(const pPath: string; out pMTimeUnix, pSize: Int64): Boolean;

/// <summary>Write times of many files from one folder listing per folder, where the folder holds enough of them.</summary>
/// <param name="pPaths">File paths; a path without a folder part is never listed.</param>
/// <param name="pMinPerFolder">A folder is listed only when at least this many paths lie in it.</param>
/// <param name="pFound">Out: per path, True when a listing named the file (name compared case-insensitively).</param>
/// <param name="pMTimes">Out: per path, the listed write time in unix seconds UTC (0 where pFound is False), from the
/// same FILETIME and by the same conversion as TryGetFileMTimeUnix.</param>
/// <param name="pSizes">Out: per path, the listed size in bytes (0 where pFound is False).</param>
/// <returns>The number of folders listed.</returns>
/// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// 1.70 LIBSPEED2: a listing costs about as much as a few file queries, so a folder of many indexed files
/// is read at a fraction of the per-file cost. pFound = False says only "not listed", never "gone": the caller asks
/// TryGetFileMTimeUnix. Never raises for a missing or unreadable folder.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.Freshness.SweepStampStates (DRagLint.Index.Freshness.pas)</para>
/// <para>Calls: DRagLint.Core.FileTime.FileTimeToUnix, FindFirstFileEx, FindNextFile, Int64, PChar, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetValues (+15 more)</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 70 lines (full implementation)</para>
/// <para>Mutates: pFound (out), pMTimes (out), pSizes (out)</para>
/// <seealso cref="DRagLint.Core.FileTime.FileTimeToUnix"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ListFolderMTimesUnix(const pPaths: TArray<string>; pMinPerFolder: Integer; out pFound: TArray<Boolean>;
  out pMTimes, pSizes: TArray<Int64>): Integer;

/// <summary>The real UTC clock as a TDateTime, read straight from the OS.</summary>
/// <returns>UTC now. Never consults a time zone, so it has no daylight-saving day to get wrong.</returns>
/// <remarks>
/// WHY NOT `TTimeZone.Local.ToUniversalTime(Now)` / `DateTimeToUnix(Now, False)`: on a transition day
/// (2026-11-01 here) the RTL converted a plain afternoon `Now` one hour off for the WHOLE day, so
/// every stamp written by the indexer and every `Z` log line was +1 h (lane 140-cli DST;
/// pinned by DLTester DLT.T4cs3.IndexUtcStamps). Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas), DRagLint.Core.UsageLog.RecordUsage (DRagLint.Core.UsageLog.pas), DRagLint.Project.ContextFile.SaveProjectContext (DRagLint.Project.ContextFile.pas)</para>
/// <para>Calls: GetSystemTime, System.SysUtils.SystemTimeToDateTime</para>
/// <para>Returns: SystemTimeToDateTime(ST)</para>
/// <seealso cref="System.SysUtils.SystemTimeToDateTime"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NowUtc: TDateTime;

/// <summary>The wall clock in the machine's local time zone, for log lines a person reads.</summary>
/// <returns>Local date and time, derived from the real UTC instant converted with the zone offset in force
/// AT THAT INSTANT (SystemTimeToTzSpecificLocalTime).</returns>
/// <remarks>
/// Replaces the RTL's Now for stamps: on a daylight-saving transition day (2026-11-01 here) the
/// RTL's Now printed started HH:MM one hour ahead of the real clock for the whole day (1.41 DST-LOGSTAMP;
/// pinned by DLTester DLT.T4fs6.Cli141Followups). Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConvertApply.DoConvertApply.PerformApplyWrites (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.Stage (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas) (+1 more)</para>
/// <para>Calls: GetSystemTime, System.SysUtils.Now, System.SysUtils.SystemTimeToDateTime, SystemTimeToTzSpecificLocalTime</para>
/// <para>Returns: if SystemTimeToTzSpecificLocalTime(nil, UtcST, LocalST) then SystemTimeToDateTime(LocalST)</para>
/// <seealso cref="System.SysUtils.Now"/>
/// <seealso cref="System.SysUtils.SystemTimeToDateTime"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NowLocal: TDateTime;

/// <summary>The real UTC clock as unix epoch seconds (what files.parsed_at stores).</summary>
/// <returns>Whole seconds since 1970-01-01 UTC. Same source as NowUtc.</returns>
/// <remarks>
/// Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Export.DoImportLog (DRagLint.CLI.Export.pas), DRagLint.CLI.Export.OpenInObsidian (DRagLint.CLI.Export.pas), DRagLint.CLI.IndexRun.CommitIndexerFingerprint (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.FinishLibraryResolve (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas) (+8 more)</para>
/// <para>Calls: DRagLint.Core.FileTime.FileTimeToUnix, GetSystemTimeAsFileTime</para>
/// <para>Returns: FileTimeToUnix(Stamp)</para>
/// <seealso cref="DRagLint.Core.FileTime.FileTimeToUnix"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NowUnixUtc: Int64;

/// <summary>A file's last-write time as unix epoch seconds, UTC, raising like TFile.</summary>
/// <param name="APath">Full path to an existing file.</param>
/// <returns>Floor of the file's true UTC epoch -- the value TryGetFileMTimeUnix reports.</returns>
/// <exception cref="EFileNotFoundException">Raised when the path is missing, a directory, or unreadable.</exception>
/// <remarks>
/// Replaces `DateTimeToUnix(TFile.GetLastWriteTime(P), False)`: that round-trips through a LOCAL
/// TDateTime, which is ambiguous for the repeated hour at DST end (stored +3600 s). This reads the
/// UTC FILETIME and never touches a time zone.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.FileStampIsCurrent (DRagLint.CLI.CycleFix.pas), DRagLint.Convert.Apply.FileStampIsCurrent (DRagLint.Convert.Apply.pas), DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.RereadEditedFiles (DRagLint.Core.Indexer.pas), DRagLint.FormsMap.Dfm.TFormDfmTree.LoadFromIndexOrFile (DRagLint.FormsMap.Dfm.pas) (+12 more)</para>
/// <para>Calls: DRagLint.Core.FileTime.TryGetFileMTimeUnix, System.SysUtils.Exception.CreateFmt</para>
/// <seealso cref="DRagLint.Core.FileTime.TryGetFileMTimeUnix"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FileMTimeUnix(const APath: string): Int64;

/// <summary>The text that identifies a SQLite library database for the scoped purity run
/// (TPurityStage.LibraryEffectsStamp): its path, the size and write time of the database file,
/// and the size and header identity (checkpoint sequence and both salts) of its -wal.</summary>
/// <param name="pLibPath">The library .sqlite path. A missing file or -wal stamps as '-'.</param>
/// <returns>A text that moves when a writer commits to the library and stays put when a
/// reader only opens it.</returns>
/// <remarks>
/// 1.67 TAILS167: the -wal write TIME is not part of the stamp. Opening the WAL-mode
/// library, even read-only (the CLI stamps while its own connection is open), creates or touches
/// the -wal, so every reader -- that run, an IDE, an LSP, another index -- sent the next scoped
/// purity run to the whole database. A writer either appends frames (the -wal grows), rewrites
/// the -wal from its start after a reset (new checkpoint sequence and salts in the header), or
/// checkpoints into the database file (its size or write time moves). Reads at most the 32-byte
/// -wal header, sharing the file with any writer; a -wal that cannot be read stamps as '?', which
/// a later run never matches by accident (a whole-database run, the safe side). Lives here, not
/// in DRagLint.Analysis.PurityStage (resolver surface), because it decides only WHEN the stage
/// runs whole, never what it writes.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.RunPurityStage (DRagLint.CLI.IndexRun.pas)</para>
/// <para>Calls: DRagLint.Core.FileTime.LibraryDbStamp.FileStamp, DRagLint.Core.FileTime.LibraryDbStamp.WalStamp, FileExists, FindClose, FindFirst, Format, FormatDateTime, IntToStr, System.SysUtils.LowerCase/1</para>
/// <para>Returns: LowerCase(pLibPath) + '|' + FileStamp(pLibPath) + '|' + WalStamp(pLibPath + '-wal')</para>
/// <para>Catches: EStreamError (swallowed)</para>
/// <seealso cref="DRagLint.Core.FileTime.LibraryDbStamp.FileStamp"/>
/// <seealso cref="DRagLint.Core.FileTime.LibraryDbStamp.WalStamp"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LibraryDbStamp(const pLibPath: string): string;

type
  /// <summary>A file's identity as the shared source-hash memo sees it: the raw 100-ns write FILETIME and the size.</summary>
  TSourceStamp = record
    /// <summary>False when the file could not be stat'ed; such a stamp is never memoised.</summary>
    Valid  : Boolean;
    /// <summary>Raw FILETIME of the last write (not the unix-second form).</summary>
    Written: UInt64;
    /// <summary>Size in bytes.</summary>
    Size   : Int64;
  end;

/// <summary>2.3 SHA2X23: stats a file for the shared source-hash memo. Call it BEFORE reading the bytes.</summary>
/// <param name="APath">Full path of the file about to be read.</param>
/// <returns>The stamp; Valid = False when the file cannot be stat'ed. Never raises.</returns>
/// <remarks>Taken before the read on purpose: a write between stat and read leaves a stamp that no later
/// stat can equal, so the memo can only miss, never answer for other bytes.</remarks>
function SourceStampOf(const APath: string): TSourceStamp;

/// <summary>SourceStampOf, asked once per file between BeginStampMemo and EndStampMemo of the calling thread; outside of them the
/// same as SourceStampOf.</summary>
/// <param name="APath">Full path of the file.</param>
/// <returns>The stamp of the first question of the run. A file that is changed during the run is seen as it was then.</returns>
/// <remarks>For readers that keep what they read, as doc-drift. Not for SourceSha256: that one needs a stamp taken directly before the
/// read.</remarks>
function KeptSourceStampOf(const APath: string): TSourceStamp;

/// <summary>Begins the memo of KeptSourceStampOf for the calling thread; an open one is forgotten.</summary>
procedure BeginStampMemo;

/// <summary>Ends the memo of the calling thread.</summary>
/// <returns>How many questions the memo answered without the system; 0 without a memo.</returns>
function EndStampMemo: Int64;

/// <summary>2.3 SHA2X23: the SHA-256 hex of a source file's ANSI text, hashed once per (path, stamp) and shared.</summary>
/// <param name="APath">Full path (case-insensitive key).</param>
/// <param name="AStamp">SourceStampOf(APath), taken before AText was read.</param>
/// <param name="AText">The file's bytes decoded as ANSI -- exactly what the indexer hashes.</param>
/// <returns>THashSHA2.GetHashString(AText); from the memo when the same path was hashed at the same stamp.</returns>
/// <remarks>The call-site resolvers (calls, dispatch, indirect) each probe the same files per run; this makes
/// the second and third probe free. Thread-safe. Entries live until SourceShaClear.</remarks>
function SourceSha256(const APath: string; const AStamp: TSourceStamp; const AText: string): string;

/// <summary>2.3 SHA2X23: forgets every memoised hash. Called when a resolve pass chain starts and ends.</summary>
procedure SourceShaClear;

/// <summary>2.3 SHA2X23: how many SourceSha256 calls hashed and how many reused a memoised hash, since process start.</summary>
/// <param name="AHashed">Out: calls that ran SHA-256.</param>
/// <param name="AReused">Out: calls answered from the memo.</param>
procedure SourceShaCounts(out AHashed, AReused: Int64);

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Hash, System.SyncObjs, System.Generics.Collections;

const
  { 100-ns intervals between 1601-01-01 (the FILETIME epoch) and 1970-01-01. }
  FILETIME_UNIX_DELTA = Int64(116_444_736_000_000_000);
  FILETIME_PER_SECOND = Int64(10_000_000);
  { FindFirstFileEx: FindExInfoBasic (no short name) and FIND_FIRST_EX_LARGE_FETCH, as Winapi.Windows names neither. }
  FIND_INFO_BASIC  = TFindexInfoLevels(1);
  FIND_LARGE_FETCH = 2;
  { A FILETIME is a 64-bit count split across two DWORDs; this is the width of
    the low half, i.e. how far the high half has to move to sit above it. }
  DWORD_BITS          = 32;

function FileTimeToUnix(const AFileTime: TFileTime): Int64;
var
  Q: Int64;
begin
  Q := (Int64(AFileTime.dwHighDateTime) shl DWORD_BITS) or Int64(AFileTime.dwLowDateTime);
  Result := (Q - FILETIME_UNIX_DELTA) div FILETIME_PER_SECOND;
end;

function TryGetFileMTimeUnix(const APath: string; out AMTimeUnix: Int64): Boolean;
var
  Size: Int64;
begin
  Result:= TryGetFileMTimeAndSize(APath, AMTimeUnix, Size);
end;

function TryGetFileMTimeAndSize(const pPath: string; out pMTimeUnix, pSize: Int64): Boolean;
var
  Attr    : TWin32FileAttributeData;
  FindData: TWin32FindData          ;
  Handle  : THandle                 ;
  Got     : Boolean                 ;
  Written : TFileTime               ;
begin
  pMTimeUnix := 0;
  pSize      := 0;
  Result     := False;

  Got := GetFileAttributesEx(PChar(pPath), GetFileExInfoStandard, @Attr);
  if Got then
    Written := Attr.ftLastWriteTime
  else
  begin
    { Locked or share-exclusive: GetFileAttributesEx refuses where FindFirstFile
      still answers. The RTL's FileAge does the same dance, and dropping it here
      would quietly reclassify every file the IDE holds open as absent. }
    Handle := FindFirstFile(PChar(pPath), FindData);
    if Handle = INVALID_HANDLE_VALUE then Exit;
    Winapi.Windows.FindClose(Handle);
    Attr.dwFileAttributes := FindData.dwFileAttributes;
    Attr.nFileSizeHigh    := FindData.nFileSizeHigh;
    Attr.nFileSizeLow     := FindData.nFileSizeLow;
    Written               := FindData.ftLastWriteTime;
  end;

  if (Attr.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then Exit;

  pMTimeUnix := FileTimeToUnix(Written);
  pSize      := (Int64(Attr.nFileSizeHigh) shl DWORD_BITS) or Int64(Attr.nFileSizeLow);
  Result     := True;
end;

function ListFolderMTimesUnix(const pPaths: TArray<string>; pMinPerFolder: Integer; out pFound: TArray<Boolean>;
  out pMTimes, pSizes: TArray<Int64>): Integer;
type
  TListed = record
    MTime: Int64;
    Size : Int64;
  end;
var
  Groups  : TObjectDictionary<string, TList<Integer>>;
  Names   : TDictionary<string, TListed>;
  Listed  : TListed;
  Members : TList<Integer>;
  FindData: TWin32FindData;
  Handle  : THandle;
  Dir     : string;
begin
  Result:= 0;
  SetLength(pFound , Length(pPaths));
  SetLength(pMTimes, Length(pPaths));
  SetLength(pSizes , Length(pPaths));
  Groups:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  Names := TDictionary<string, TListed>.Create;
  try
    for var I: Integer:= 0 to High(pPaths) do
    begin
      pFound[I] := False;
      pMTimes[I]:= 0;
      pSizes[I] := 0;
      Dir:= UpperCase(ExtractFileDir(pPaths[I]));
      if Dir = '' then Continue;
      if not Groups.TryGetValue(Dir, Members) then
      begin
        Members:= TList<Integer>.Create;
        Groups.Add(Dir, Members);
      end;
      Members.Add(I);
    end;
    for Members in Groups.Values do
    begin
      if Members.Count < pMinPerFolder then Continue;
      { Basic info (no 8.3 name) in large batches: the listing is the cost of this function }
      Handle:= FindFirstFileEx(PChar(IncludeTrailingPathDelimiter(ExtractFileDir(pPaths[Members[0]])) + '*'), FIND_INFO_BASIC, @FindData,
        FindExSearchNameMatch, nil, FIND_LARGE_FETCH);
      if Handle = INVALID_HANDLE_VALUE then Continue;
      Names.Clear;
      try
        repeat
          if (FindData.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) = 0 then
          begin
            Listed.MTime:= FileTimeToUnix(FindData.ftLastWriteTime);
            Listed.Size := (Int64(FindData.nFileSizeHigh) shl DWORD_BITS) or Int64(FindData.nFileSizeLow);
            Names.AddOrSetValue(UpperCase(string(FindData.cFileName)), Listed);
          end;
        until not FindNextFile(Handle, FindData);
      finally
        Winapi.Windows.FindClose(Handle);
      end;
      Inc(Result);
      for var I: Integer in Members do
      begin
        pFound[I]:= Names.TryGetValue(UpperCase(ExtractFileName(pPaths[I])), Listed);
        if not pFound[I] then Continue;
        pMTimes[I]:= Listed.MTime;
        pSizes[I] := Listed.Size;
      end;
    end;
  finally
    Names .Free;
    Groups.Free;
  end;
end;

function NowUtc: TDateTime;
var
  ST: TSystemTime;
begin
  GetSystemTime(ST);
  Result:= SystemTimeToDateTime(ST);
end;

function NowLocal: TDateTime;
var
  UtcST  : TSystemTime;
  LocalST: TSystemTime;
begin
  GetSystemTime(UtcST);
  Result:= if SystemTimeToTzSpecificLocalTime(nil, UtcST, LocalST) then SystemTimeToDateTime(LocalST)
    else Now; { no zone data: the RTL clock is all there is }
end;

function NowUnixUtc: Int64;
var
  Stamp: TFileTime;
begin
  GetSystemTimeAsFileTime(Stamp);
  Result:= FileTimeToUnix(Stamp);
end;

function FileMTimeUnix(const APath: string): Int64;
begin
  { Raw FILETIME, NOT TFile.GetLastWriteTimeUtc: that one is measured to round-trip through the LOCAL
    zone too, so it collapses the repeated DST hour exactly like the call it replaces. }
  if not TryGetFileMTimeUnix(APath, Result) then
    raise EFileNotFoundException.CreateFmt('Cannot read the last-write time of %s', [APath]);
end;

function LibraryDbStamp(const pLibPath: string): string;
const
  WAL_HEADER_BYTES = 32;  { the SQLite -wal header }
  WAL_ID_OFFSET    = 12;  { checkpoint sequence, salt-1, salt-2: bytes 12..23 }
  WAL_ID_BYTES     = 12;

  { The -wal's size and, once it has a header, its checkpoint sequence and salts -- never its
    write time (a reader's open touches it). '-' = no -wal; '?' = it could not be read. }
  function WalStamp(const APath: string): string;
  var
    S: TFileStream;
    Id: TBytes;
  begin
    if not FileExists(APath) then Exit('-');
    try
      S:= TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
      try
        Result:= IntToStr(S.Size);
        if S.Size < WAL_HEADER_BYTES then Exit;
        SetLength(Id, WAL_ID_BYTES);
        S.Position:= WAL_ID_OFFSET;
        S.ReadBuffer(Id[0], WAL_ID_BYTES);
        Result:= Result + ':' + THash.DigestAsString(Id);
      finally
        S.Free;
      end;
    except
      on EStreamError do Result:= '?';  // a -wal deleted or truncated under us: no match, a whole-database run
    end;
  end;

  function FileStamp(const APath: string): string;
  var
    SR: TSearchRec;
  begin
    if FindFirst(APath, faAnyFile, SR) <> 0 then Exit('-');
    try
      Result:= Format('%d|%s', [SR.Size, FormatDateTime('yyyymmddhhnnsszzz', SR.TimeStamp)]);
    finally
      FindClose(SR);
    end;
  end;

begin
  Result:= LowerCase(pLibPath) + '|' + FileStamp(pLibPath) + '|' + WalStamp(pLibPath + '-wal');
end;

type
  TSourceShaEntry = record
    Written: UInt64;
    Size   : Int64;
    Sha    : string;
  end;

var
  GShaLock   : TCriticalSection;
  GShaMemo   : TDictionary<string, TSourceShaEntry>;
  GShaHashed : Int64;
  GShaReused : Int64;

function SourceStampOf(const APath: string): TSourceStamp;
var
  Attr: TWin32FileAttributeData;
begin
  Result:= Default(TSourceStamp);
  if GetFileAttributesEx(PChar(APath), GetFileExInfoStandard, @Attr) and (Attr.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY = 0) then
  begin
    Result.Valid  := True;
    Result.Written:= (UInt64(Attr.ftLastWriteTime.dwHighDateTime) shl DWORD_BITS) or Attr.ftLastWriteTime.dwLowDateTime;
    Result.Size   := (Int64(Attr.nFileSizeHigh) shl DWORD_BITS) or Attr.nFileSizeLow;
  end;
end;

type
  TStampMemo = class
  public
    Stamps: TDictionary<string, TSourceStamp>;
    Reused: Int64;
    constructor Create;
    destructor Destroy; override;
  end;

threadvar
  GStampMemo: TStampMemo; { nil outside a run }

constructor TStampMemo.Create;
begin
  inherited Create;
  Stamps:= TDictionary<string, TSourceStamp>.Create;
end;

destructor TStampMemo.Destroy;
begin
  Stamps.Free;
  inherited Destroy;
end;

function KeptSourceStampOf(const APath: string): TSourceStamp;
begin
  if GStampMemo = nil then Exit(SourceStampOf(APath));
  if GStampMemo.Stamps.TryGetValue(APath, Result) then
  begin
    Inc(GStampMemo.Reused);
    Exit;
  end;
  Result:= SourceStampOf(APath);
  GStampMemo.Stamps.Add(APath, Result);
end;

procedure BeginStampMemo;
begin
  EndStampMemo;
  GStampMemo:= TStampMemo.Create;
end;

function EndStampMemo: Int64;
begin
  if GStampMemo = nil then Exit(0);
  Result:= GStampMemo.Reused;
  FreeAndNil(GStampMemo);
end;

function SourceSha256(const APath: string; const AStamp: TSourceStamp; const AText: string): string;
var
  Key  : string;
  Entry: TSourceShaEntry;
begin
  Key:= LowerCase(APath);
  if AStamp.Valid then
  begin
    GShaLock.Enter;
    try
      if GShaMemo.TryGetValue(Key, Entry) and (Entry.Written = AStamp.Written) and (Entry.Size = AStamp.Size) then
      begin
        TInterlocked.Increment(GShaReused);
        Exit(Entry.Sha);
      end;
    finally
      GShaLock.Leave;
    end;
  end;
  Result:= THashSHA2.GetHashString(AText);
  TInterlocked.Increment(GShaHashed);
  if AStamp.Valid then
  begin
    Entry.Written:= AStamp.Written;
    Entry.Size   := AStamp.Size;
    Entry.Sha    := Result;
    GShaLock.Enter;
    try
      GShaMemo.AddOrSetValue(Key, Entry);
    finally
      GShaLock.Leave;
    end;
  end;
end;

procedure SourceShaClear;
begin
  GShaLock.Enter;
  try
    GShaMemo.Clear;
  finally
    GShaLock.Leave;
  end;
end;

procedure SourceShaCounts(out AHashed, AReused: Int64);
begin
  AHashed:= TInterlocked.Read(GShaHashed);
  AReused:= TInterlocked.Read(GShaReused);
end;

initialization
  GShaLock:= TCriticalSection.Create;
  GShaMemo:= TDictionary<string, TSourceShaEntry>.Create;

finalization
  GShaMemo.Free;
  GShaLock.Free;

end.