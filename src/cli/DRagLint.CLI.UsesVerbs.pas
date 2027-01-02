unit DRagLint.CLI.UsesVerbs;

/// <summary>The verbs around uses and single compiles: uses-fix, uses-audit, find-unit, cycles, check-unit, ghost-check.</summary>
/// <remarks>Cut out of DRagLint.CLI.pas in 2.7 without a change of the code. A unit of this group uses only the ones before it: Support, QueryVerbs, IndexRun, LintRun, UsesVerbs, DocVerbs, OtherVerbs.</remarks>

interface

uses
  DRagLint.CLI.Common;

/// <summary>Runs the verb `find-unit`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoFindUnit(const AArgs: TArgs): Integer;

/// <summary>Refuses a --library-db that names no library file.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="AMissingToo">True refuses a file that does not exist too.</param>
/// <returns>True = refused, the message is written.</returns>
function LibraryDbArgRefused(const AArgs: TArgs; AMissingToo: Boolean): Boolean;

/// <summary>Runs the verb `ghost-check`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoGhostCheck(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `check-unit`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoCheckUnit(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `cycles`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoCycles(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `uses-audit`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoUsesAudit(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `uses-fix`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoUsesFix(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.CLI.CycleNamesakes, // 2.9 W42C
  DRagLint.Core.BackupFile,
  DRagLint.CLI.JsonAnswers { 2.8 JSON28 },
  DRagLint.CLI.ApplyResult,
  DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- drag_home_dir belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Core.JsonFile { JsonDocText }
  , DRagLint.CLI.WriteTarget { ResolveWriteTarget: which file a unit argument names }
  , Winapi.Windows
  , DRagLint.Core.Encoding { EnsureUtf8Bytes -- ApplyLineMarkers reads a file the way the rules did }
  , DRagLint.Query.PlaceRows { v156 TS-N: place on query --name / --text and find-unit rows, repository rows, --place, notes }
  , DRagLint.Core.OutputEncoding { --output-encoding / "outputEncoding": stdout + stderr bytes (2026-10-26) }
  , System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.JSON
  , System.StrUtils
  , System.DateUtils
  , System.RegularExpressions
  , System.Generics.Collections
  , System.SyncObjs { TEvent -- the resolve-stage heartbeat's interruptible wait }
  , System.Math
  , Data.DB
  , FireDAC.Comp.Client
  , FireDAC.Stan.Option { fmOnDemand / RecsMax -- the row cap `sql` enforces at the engine }
  , TreeSitter
  , DRagLint.Lint.DirectiveNames
  , DRagLint.Lint.UsesAudit { TUsesAuditor -- the uses-audit core shared with the uses-movable-to-implementation rule (G8) }  // dl:unit DRagLint.Lint.UsesAudit accepted -- uses_verdict_unused belong to the interface of that unit; this unit only reads or sets them there
  { DRagLint.Core.Model moved to the INTERFACE uses (for DRAGLINT_VERSION); it
    must not be listed twice. }
  , DRagLint.Core.Interfaces
  , DRagLint.Core.DirWalk { CreateFolderIfMissing }
  , DRagLint.Project.Resolver
  , DRagLint.Refactor.TextEdit
  , DRagLint.Diagnostics.CompileCheck
  , DRagLint.Index.Manifest
  , DRagLint.Index.DbSelect
  , DRagLint.Report.CycleHub // cycles --hub (spec 2026-11-08-hub-scc-phased P1)
  , DRagLint.Report.CycleHubSurface // cycles --plan --hub-surface (spec 2026-11-08-hub-scc-phased P2)
  , DRagLint.Report.CyclePlan // dl:unit DRagLint.Report.CyclePlan accepted -- the report's line formats travel with the playbook that predicts them, so the predicted output cannot drift from what cycles prints
  , DRagLint.CLI.CycleFix
  , DRagLint.CLI.LooseFix { NotCompiledLine }
  , DRagLint.Report.DotGraph // cycles --format dot (1.69 SHOW-GRAPH)
  , DRagLint.CLI.GraphRender // cycles --render (1.69 SHOW-GRAPH)
  , DRagLint.CLI.ConsumerDbs { ResolveConsumerDbs + platform detection + project index auto-create (v1511 SPLIT) }
  , DRagLint.CLI.Support;

// v0.69 D2b: drag-lint find-unit --name <Symbol> --in <file> [--json|--apply|--no-backup] --db <db>
// Resolves the unit declaring Symbol and inserts it into InFile's uses clause.
// Exit 0 on success or already-used; 1 if unresolvable or no edit; 2 on usage error.
function DoFindUnit(const AArgs: TArgs): Integer;
var
  Edits: TArray<TTextEdit>; ResolvedUnit: string; Already: Boolean;
begin
  if not ExplicitDbsExist(AArgs, 'find-unit') then Exit(2);
  if (AArgs.Name = '') or (AArgs.InFile = '') then
  begin
    ReportNotFound(AArgs, 'ERROR: find-unit needs --name <Symbol> --in <file>');
    Exit(2);
  end;

  { INBOX find-unit-silently-uses-only-the-last-db. This read AArgs.DbPath --
    the LAST `--db` -- and opened exactly one store, while ParseArgs happily
    accepted every earlier `--db` and appended it to DbPaths. So the answer
    depended on the ORDER of flags a caller has every reason to think are
    commutative, and the order the standing rule asks for was the broken one:

      --db <library> --db <project>   -> Could not resolve a unit declaring "TEdit"
      --db <project> --db <library>   -> uses Vcl.StdCtrls

    That is worse than a wrong answer in one direction, because "Could not
    resolve" is indistinguishable from "no such symbol" -- and `--apply` WRITES
    a uses clause off this.

    THE TWO STORES ARE DIFFERENT QUESTIONS, which is why one store could never
    serve both: the declaring unit of `TEdit` is a LIBRARY fact, while the
    `--in` file's id, its existing uses clause and the insertion point are
    PROJECT facts, and file ids are per-DB. TFindUnitRefactoring already has the
    two-store overload -- built for convert-apply, which hit exactly this -- so
    this is wiring, not new mechanism.

    Each is resolved INDEPENDENTLY and in scan order, so the project index
    (promoted to the front by ResolveConsumerDbs) wins the name when it declares
    it too, which is the right precedence: a project's own type beats a
    same-named RTL one. }
  var PathsToScan: TArray<string>:= ResolveConsumerDbs(AArgs);
  var AnyDb: Boolean:= False;
  var NameStore: ISymbolStore:= nil;
  var UnitStore: ISymbolStore:= nil;
  { v156 TS-N: --place narrows the places that may DECLARE the unit (the --in file is a project fact and is found anywhere);
    the declaring store's place is printed on the answer. }
  var UnitPlaces: TSearchPlaces;
  if not ParsePlaces(AArgs.Place, UnitPlaces) then
  begin
    Writeln(ErrOutput, PlaceUsageError);
    Exit(2);
  end;
  var NameDb: string:= '';
  var Libraries: TArray<string>:= LibrariesOfRun(AArgs);
  for var DbP in PathsToScan do
  begin
    if not TFile.Exists(DbP) then Continue;
    AnyDb:= True;
    var RoOk: Boolean;
    var St: ISymbolStore:= OpenReadOnlyStore(DbP, RoOk);
    if (not RoOk) or (St = nil) then
    begin
      { St = nil with RoOk true is an OPEN failure, not a stale schema, so
        only the stale case can refuse the run. }
      if (not RoOk) and StaleDbRefusesRun(AArgs, 'find-unit', DbP) then Exit(2);
      Continue; { manifest-resolved: stale DB reported, scan the rest }
    end;
    if UnitStore = nil then
    begin
      var Fid: Int64:= St.FindFileIdByPath(TPath.GetFullPath(AArgs.InFile));
      if Fid <= 0 then Fid:= St.FindFileIdByPath(AArgs.InFile);
      if Fid > 0 then UnitStore:= St;
    end;
    if (NameStore = nil) and (PlaceOfDb(DbP, Libraries) in UnitPlaces) and (Length(St.FindSymbolsByExactName(AArgs.Name)) > 0) then
    begin
      NameStore:= St;
      NameDb:= DbP; { v156 TS-N }
    end;
    if (NameStore <> nil) and (UnitStore <> nil) then Break;
  end;
  if not AnyDb then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Writeln('Run "drag-lint index <path>" first.');
    Exit(2);
  end;
  PrintPlaceNotes(PathsToScan, UnitPlaces, AArgs.ProjectPath, False, {pRepoNote=}False, AArgs.Quiet); { v156 TS-N: stderr; a repository declares no unit }
  if NameStore = nil then
  begin
    ReportNotFound(AArgs, Format('Could not resolve a unit declaring "%s".', [AArgs.Name]));
    Exit(1);
  end;
  var UnitPlace: string:= PlaceName(PlaceOfDb(NameDb, Libraries)); { v156 TS-N }
  { No index contains the target file -- exactly the single-store situation this
    verb was in before, so hand the same store to both halves and let Build
    report what it always did. }
  if UnitStore = nil then UnitStore:= NameStore;
  var IncReason: string;
  Edits:= TFindUnitRefactoring.Build(NameStore, UnitStore, AArgs.Name, AArgs.InFile, ResolvedUnit, Already, IncReason);
  if Already then
  begin
    ReportNotFound(AArgs, Format('"%s" is already in the uses clause.', [ResolvedUnit]));
    if AArgs.AsJson then Writeln(if AArgs.Apply then EditsDoneJson('find-unit', AArgs.Name, nil) else '[]'); { the --json contract: the edits to apply, none here }
    Exit(0);
  end;
  if ResolvedUnit  = '' then
  begin
    ReportNotFound(AArgs, Format('Could not resolve a unit declaring "%s".', [AArgs.Name]));
    Exit(1);
  end;
  if (Length(Edits) = 0) and (IncReason <> '') then { N-06 }
  begin
    ReportNotFound(AArgs, 'No edit computed: ' + IncReason);
    Exit(1);
  end;
  if Length(Edits) = 0 then
  begin
    ReportNotFound(AArgs, 'No edit computed.');
    Exit(1);
  end;
  if AArgs.AsJson and not AArgs.Apply then
  begin
    var Arr: TJSONArray:= TJSONArray.Create;
    try
      for var E in Edits do
      begin
        var O: TJSONObject:= TJSONObject.Create;
        O.AddPair('file', E.FilePath);
        O.AddPair('unit', ResolvedUnit);
        O.AddPair('line', TJSONNumber.Create(E.Line));
        O.AddPair('text', E.Text);
        O.AddPair('place', UnitPlace); { v156 TS-N }
        Arr.AddElement(O);
      end;
      Writeln(Arr.ToJson);
    finally Arr.Free; end;
    Exit(0);
  end; // if
  if not AArgs.Apply then
  begin
    Writeln(TTextEditApplier.RenderDryRun(Edits));
    Writeln(Format('Dry run: add unit "%s". Pass --apply to write. place=%s', [ResolvedUnit, UnitPlace]));
    Exit(0);
  end;
  { 1.62 OWED-FIX: --apply writes through the compile gate by default, as extract-method (1.52 GATE2): --project, the
    DB's project or the project that names --in; none = REFUSED (no-project), exit 2; --no-compile-gate writes unbuilt.
    The BEFORE build may fail (the missing unit is why find-unit is called); the write is kept only when the project
    builds AFTER it. `drag-lint shutdown --db` stops the build and rolls the write back (exit 1). }
  var Touched: Integer;
  if not WriteFixerEdits(Edits, 'find-unit', AArgs, AArgs.InFile, {pBaselineMayFail=}True, Touched, Result) then Exit;
  Writeln(if AArgs.AsJson then EditsDoneJson('find-unit', ResolvedUnit, Edits)
    else Format('Applied: added "%s" (%d file). place=%s', [ResolvedUnit, Touched, UnitPlace]));
  Result:= 0;
end; // function

{ 1.69.1: a --library-db that names no library file. A folder can never be one: refused for every verb (index and
  lint skipped it and answered without a library, find-callees and context died in SQLite). `index` refuses a missing
  file too -- it STORES what the library answers, so a skipped library is a wrong index with exit 0 -- and so do
  find-callees and context, which died in SQLite on one, and lint, cycles, implementors and warm-rule-cache, which
  answered without the library they were given. The other verbs keep their own refusal of a missing file (lint-all,
  sbom, cycles --plan and --fix: --fix --format json answers with its own document; cycles --causes --format json says
  "library unavailable" in its fix objects). 'none' = no library. AMissingToo = refuse a missing file, not only a folder: the
  check before dispatch passes the verb list, DoCycles asks for itself. True = refused (the message is on stderr); the
  caller exits 2. }
function LibraryDbArgRefused(const AArgs: TArgs; AMissingToo: Boolean): Boolean;
begin
  Result:= False;
  for var Lib: string in AArgs.LibraryDbs do
  begin
    if SameText(Lib, 'none') or TFile.Exists(Lib) then Continue;
    var IsFolder:= TDirectory.Exists(Lib);
    if not IsFolder and not AMissingToo then Continue;
    Writeln(ErrOutput, Format('ERROR: %s: --library-db %s: %s. Nothing was done. Pass a library index file (<lib.sqlite>; ' +
      'resolve-dbs --platform win32|win64 prints the configured one), or --library-db none for no library.',
      [AArgs.Command, (if IsFolder then 'is a folder, not a file' else 'does not exist'), Lib]));
    Exit(True);
  end;
end;

{ Resolve <unit>.dcu inside the project's DCU output dir (DCC_DcuOutput in the
  .dproj, with $(Platform)/$(Config) expanded) so ghost-check can delete it and
  force a recompile. Best-effort; '' if it cannot be determined. }
function ResolveGhostDcu(const ADproj, AUnit, APlatform: string): string;
var
  Content: string;
  DcuOut : string;
  Plat   : string;
  M      : TMatch;
begin
  Result:= '';
  Plat  := APlatform;
  if Plat = '' then Plat:= 'Win64';
  DcuOut:= '.\' + Plat + '\Debug\DCU';
  try
    Content:= TSourceFile.ReadAllText(ADproj);
    M:= TRegEx.Match(Content, '<DCC_DcuOutput>(.*?)</DCC_DcuOutput>', [roIgnoreCase, roSingleLine]);
    if M.Success and (Trim(M.Groups[1].Value) <> '') then DcuOut:= Trim(M.Groups[1].Value);
  except  // dl:ok try-except-swallowed@e230, empty-except@e230 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort cleanup or timestamp restore of the check's own overlay, journal or temp file; it must not fail the check and a failure only leaves a stale file
  end;
  DcuOut:= StringReplace(DcuOut, '$(Platform)', Plat   , [rfReplaceAll, rfIgnoreCase]);
  DcuOut:= StringReplace(DcuOut, '$(Config)'  , 'Debug', [rfReplaceAll, rfIgnoreCase]);
  if not TPath.IsPathRooted(DcuOut) then
  try DcuOut:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ADproj), DcuOut)); except end;  // dl:ok empty-except@b4fc, try-except-swallowed@b4fc -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
  Result:= TPath.Combine(DcuOut, ChangeFileExt(ExtractFileName(AUnit), '.dcu'));
end; // function

{ v0.47: ensure a hidden "_D-RAG" working folder exists (like the IDE's _history
  / _recovery). Holds ghost-check crash-recovery journals. }
procedure MakeGhostDir(const ADproj: string);
var
  Attrs: Cardinal;
begin
  var Folder: string:= TPath.Combine(ExtractFilePath(ADproj), DRAG_HOME_DIR);
  try
    if not TDirectory.Exists(Folder) then CreateFolderIfMissing(Folder);
    Attrs:= GetFileAttributes(PChar(Folder));
    if Attrs <> INVALID_FILE_ATTRIBUTES then SetFileAttributes(PChar(Folder), Attrs or FILE_ATTRIBUTE_HIDDEN);
  except  // dl:ok empty-except@e230, try-except-swallowed@e230 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
  end;
end;

{ Byte-exact buffer compare (dependency-free; files here are small). Used by
  ghost-check to decide whether its overlay is still on disk before restoring. }
function BytesSame(const A, B: TBytes): Boolean;
var
  i: Integer;
begin
  if Length(A) <> Length(B) then Exit(False);
  for i:= 0 to High(A) do
    if A[i] <> B[i] then Exit(False);
  Result:= True;
end;

type { v0.48: one unsaved file to overlay during a ghost-check (a .pas now; a .dfm in
    a later phase). Carries everything needed to restore it EXACTLY afterwards. }
  TGhostOverlay = record
    RealPath : string   ; { the real file we briefly overwrite }
    BufPath  : string   ; { temp file holding the unsaved buffer }
    DcuPath  : string   ; { stale .dcu to drop (forces recompile); '' if none }
    OrigBak  : string   ; { _D-RAG\<name>.ghost-orig (crash backup) }
    Journal  : string   ; { _D-RAG\<name>.ghost-journal }
    OrigBytes: TBytes   ;
    BufBytes : TBytes   ;
    OrigMtime: TDateTime;
    OrigFT   : TFileTime;
    HaveFT   : Boolean  ;
    { The last-write time our own overlay write left on RealPath. This is the
      OWNERSHIP TOKEN: at restore time the file may hold BufBytes because we put
      them there, or because the user pressed Ctrl+S on the very buffer we
      overlaid -- byte-identical, and only the timestamp tells them apart. }
    OvlFT    : TFileTime;
    HaveOvlFT: Boolean  ;
  end;

  { Apply one overlay: write the crash-recovery journal, overlay the buffer, stamp a
  CURRENT mtime so the incremental compiler rebuilds the unit, and drop the stale
  .dcu. Best-effort; GhostRestoreOverlay is the guarantee. }
procedure GhostApplyOverlay(var E: TGhostOverlay);
var
  JournalText: string;
begin
  { A pair that an interrupted check left, or that another unit of the same name has in this run, is never written over: its
    .ghost-orig can be the only copy of the last saved text. }
  var Stem: string:= ChangeFileExt(E.OrigBak, '');
  var Number: Integer:= 1;
  while TFile.Exists(E.OrigBak) or TFile.Exists(E.Journal) do
  begin
    Inc(Number);
    E.OrigBak:= Format('%s.%d%s', [Stem, Number, ExtractFileExt(E.OrigBak)]);
    E.Journal:= ChangeFileExt(E.OrigBak, ExtractFileExt(E.Journal));
  end;
  try
    TFile.WriteAllBytes(E.OrigBak, E.OrigBytes);
    JournalText:= 'unit=' + E.RealPath + sLineBreak + 'orig=' + E.OrigBak + sLineBreak +
    'mtime=' + FloatToStrF(Double(E.OrigMtime), ffGeneral, 17, 0, TFormatSettings.Invariant) + sLineBreak;
    if E.HaveFT then JournalText:= JournalText + 'ft=' + IntToStr(FileTimeToI64(E.OrigFT)) + sLineBreak;
    TFile.WriteAllText(E.Journal, JournalText);
  except
    on Ex: Exception do
      Writeln(ErrOutput, 'ghost-check: WARNING: could not write the recovery journal ', E.Journal, ' (', Ex.Message, '); ghost-recover cannot undo this overlay after a crash.');
  end;
  TFile.WriteAllBytes(E.RealPath, E.BufBytes);
  try TFile.SetLastWriteTime(E.RealPath, Now); except end;  // dl:ok empty-except@7a44, try-except-swallowed@7a44 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
  { Capture the timestamp our write actually left behind, and record it in the
    journal too. Read it back rather than assuming the value we asked for: the
    filesystem's granularity, not ours, decides what is stored, and the restore
    compares for EQUALITY. Written after the stamp, so a crash in between simply
    leaves the journal without the token -- ghost-recover then refuses to revert
    rather than reverting on a guess. }
  E.HaveOvlFT:= ReadFileWriteTime(E.RealPath, E.OvlFT);
  if E.HaveOvlFT then
  try TFile.AppendAllText(E.Journal, 'ovlft=' + IntToStr(FileTimeToI64(E.OvlFT)) + sLineBreak); except end;  // dl:ok try-except-swallowed@f795, empty-except@f795 -- v167 LOOPZERO-DL: best-effort journal append: the overlay still works without the ovlft line, and a journal write error must not abort the compile check
  if (E.DcuPath <> '') and TFile.Exists(E.DcuPath) then
  try TFile.Delete(E.DcuPath); except end;  // dl:ok empty-except@d5d0, try-except-swallowed@d5d0 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
end; // procedure

{ Restore one overlay: put the original content + EXACT timestamp back (verified),
  never clobbering a concurrent external save; drop the buffer-built .dcu; clear
  the journal ONLY if the restore is provable (else keep it so ghost-recover can
  finish on next startup). }
procedure GhostRestoreOverlay(const E: TGhostOverlay);
var
  CurBytes   : TBytes   ;
  RestoreDone: Boolean  ;
  CurFT      : TFileTime;
  StillOurs  : Boolean  ;
begin
  RestoreDone:= False;
  try
    CurBytes:= TSourceFile.ReadAllBytes(E.RealPath);
    if BytesSame(CurBytes, E.OrigBytes) then
    begin
      { Already the original content. Nothing to rewrite; just put the ORIGINAL
        timestamp back (the overlay stamped 'Now' to force the rebuild). }
      if not (E.HaveFT and SetFileWriteTime(E.RealPath, E.OrigFT)) then
      try TFile.SetLastWriteTime(E.RealPath, E.OrigMtime); except end;  // dl:ok try-except-swallowed@9cd0, empty-except@9cd0 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort cleanup or timestamp restore of the check's own overlay, journal or temp file; it must not fail the check and a failure only leaves a stale file
      RestoreDone:= True;
    end
    else if BytesSame(CurBytes, E.BufBytes) then
    begin
      { The file holds the overlaid bytes -- but CONTENT ALONE DOES NOT PROVE WE
        PUT THEM THERE. If the user pressed Ctrl+S during the compile window, the
        IDE wrote the SAME buffer, and treating that as our overlay meant writing
        the pre-edit original back over their save: the file silently reverted a
        minute or two after they edited it, with the original timestamp restored
        so nothing even looked changed. That is the ghost-check data-loss bug.

        The write timestamp is the discriminator: ours is the one our own write
        left. A save by anyone else moves it. If we cannot prove ownership we do
        NOT restore -- leaving the user's own bytes on disk is at worst a file
        that got saved, whereas restoring wrongly destroys work. }
      CurFT:= Default(TFileTime);
      StillOurs:= E.HaveOvlFT and ReadFileWriteTime(E.RealPath, CurFT)
                  and (FileTimeToI64(CurFT) = FileTimeToI64(E.OvlFT));
      if StillOurs then
      begin
        TFile.WriteAllBytes(E.RealPath, E.OrigBytes);
        if not (E.HaveFT and SetFileWriteTime(E.RealPath, E.OrigFT)) then
        try TFile.SetLastWriteTime(E.RealPath, E.OrigMtime); except end;  // dl:ok empty-except@9cd0, try-except-swallowed@9cd0 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
        try RestoreDone:= BytesSame(TSourceFile.ReadAllBytes(E.RealPath), E.OrigBytes);
        except RestoreDone:= False; end;  // dl:ok bare-except@8989 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
      end
      else
      begin
        RestoreDone:= True; { nothing of ours left to undo }
        Writeln('ghost-check: NOTE -- ', E.RealPath,
          ' was written by something else during the check (same content, different timestamp);'
          + ' left as-is rather than reverting a save.');
      end;
    end
    else
    begin
      { changed by something else (e.g. an IDE save) during the window -- that is
        the user's content, not our overlay. Leave it. }
      RestoreDone:= True;
      Writeln('ghost-check: NOTE -- ', E.RealPath, ' changed externally during the check; left as-is.');
    end;
  except  // dl:ok bare-except@2d51 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    RestoreDone:= False;
  end; // try
  if (E.DcuPath <> '') and TFile.Exists(E.DcuPath) then
  try TFile.Delete(E.DcuPath); except end;  // dl:ok empty-except@d5d0, try-except-swallowed@d5d0 -- REVIEWED 2026-11-19 SLZ-MARK: own .dcu, journal or -wal/-shm sidecar inside try/except; a failed stat only leaves a stale file
  if RestoreDone then
  begin
    try if TFile.Exists(E.Journal) then TFile.Delete(E.Journal); except end;  // dl:ok try-except-swallowed@6637, empty-except@6637 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort cleanup or timestamp restore of the check's own overlay, journal or temp file; it must not fail the check and a failure only leaves a stale file
    try if TFile.Exists(E.OrigBak) then TFile.Delete(E.OrigBak); except end;  // dl:ok empty-except@84b0, try-except-swallowed@84b0 -- REVIEWED 2026-11-19 SLZ-MARK: own .dcu, journal or -wal/-shm sidecar inside try/except; a failed stat only leaves a stale file
  end
  else Writeln('ghost-check: WARNING -- could not safely restore ', E.RealPath, '; recovery journal kept (run ghost-recover or restart the IDE).');
end; // procedure

{ FORWARD: the shadow compiler lives ~1,250 lines further down (it is shared with
  check-unit and uses-fix), and Delphi resolves an implementation-section call
  top-down. DoGhostCheck's default path calls it, so without this the unit fails
  with E2003 rather than merely reading oddly. }

{ v0.48: ghost-check -- compile one or more units against their UNSAVED buffers.

  SINCE 2026-09-08 THE DEFAULT NEVER WRITES YOUR FILES. Each dirty buffer is
  staged into a temp shadow dir and compiled there via CompileUnitInContext
  (dcc with the shadow dir first on -U, in full project context). The real
  paths are not touched, no mtime is stamped, no _D-RAG journal is written and
  no .dcu is deleted -- so the IDE has nothing to notice and no reload prompt
  can discard the edits being compiled.

  --in-place selects the historical behaviour described below, which DOES
  rewrite the real files for the duration of the compile. Each
  overlay is stamped with a current mtime to force its recompile, the project is
  compiled ONCE, then EVERY file is restored to its original content + EXACT
  timestamp (verified, crash-journaled in _D-RAG). Overlays come from --overlays
  <manifest> ('realpath'<TAB>'bufferpath' per line) or a single --unit/--buffer. }
function DoGhostCheck(const AArgs: TArgs): Integer;
var
  Dproj        : string              ;
  Fmt          : string              ;
  FilePath     : string              ;
  DragDir      : string              ;
  Ln           : string              ;
  Entries      : TList<TGhostOverlay>;
  E            : TGhostOverlay       ;
  ManifestLines: TArray<string>      ;
  Parts        : TArray<string>      ;
  Res          : TCompileCheckResult ;
  ErrCount     : Integer             ;
  WarnCount    : Integer             ;
  HintCount    : Integer             ;
  i            : Integer             ;
  F            : TCompilerFinding    ;
  Sb           : TStringBuilder      ;
  ShadowDir    : string              ;
const
  USAGE = 'Usage: drag-lint ghost-check <dproj> ( --unit <real.pas> --buffer <buf>' + ' | --overlays <manifest> ) [--platform win32|win64] [--in-place] [--format json|text]';
begin
  Dproj:= AArgs.Target;
  if Dproj = '' then
  begin
    Writeln(USAGE);
    Exit(2);
  end;

  Entries:= TList<TGhostOverlay>.Create;
  try
    { The path only: the shadow default writes nothing beside the project, so
      the folder is created by the --in-place branch, which journals there
      (docs\INBOX-ghost-check-leaves-empty-drag-dir.md). }
    DragDir:= TPath.Combine(ExtractFilePath(Dproj), DRAG_HOME_DIR);

    { Build the overlay list from a manifest, or a single --unit/--buffer pair. }
    if AArgs.GhostOverlays <> '' then
    begin
      if not TFile.Exists(AArgs.GhostOverlays) then
      begin
        Writeln('ERROR: overlays manifest not found: ', AArgs.GhostOverlays);
        Exit(2);
      end;
      try ManifestLines:= TSourceFile.ReadAllLines(AArgs.GhostOverlays);
      except SetLength(ManifestLines, 0); end;  // dl:ok try-except-swallowed@a1d6, bare-except@a1d6 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
      for Ln in ManifestLines do
      begin
        if Trim(Ln) = '' then Continue;
        Parts:= Ln.Split([#9]);
        if Length(Parts) < 2 then Continue;
        E:= Default(TGhostOverlay);
        E.RealPath:= Parts[0];
        E.BufPath := Parts[1];
        Entries.Add(E);
      end;
    end // if
    else if (AArgs.GhostUnit <> '') and (AArgs.GhostBuffer <> '') then
    begin
      E:= Default(TGhostOverlay);
      E.RealPath:= AArgs.GhostUnit;
      E.BufPath := AArgs.GhostBuffer;
      Entries.Add(E);
    end
    else
    begin
      Writeln(USAGE);
      Exit(2);
    end;

    { Load + validate each entry (drop any whose files are missing). }
    for i:= Entries.Count - 1 downto 0 do
    begin
      E:= Entries[i];
      if (not TFile.Exists(E.RealPath)) or (not TFile.Exists(E.BufPath)) then
      begin
        Writeln('ghost-check: skip (missing): ', E.RealPath);
        Entries.Delete(i);
        Continue;
      end;
      E.OrigBytes:= TSourceFile.ReadAllBytes    (E.RealPath);
      E.OrigMtime:= TFile.GetLastWriteTime(E.RealPath);
      E.HaveFT:= ReadFileWriteTime(E.RealPath, E.OrigFT);
      E.BufBytes:= TSourceFile.ReadAllBytes(E.BufPath);
      E.OrigBak:= TPath.Combine(DragDir, ExtractFileName(E.RealPath) + '.ghost-orig'   );
      E.Journal:= TPath.Combine(DragDir, ExtractFileName(E.RealPath) + '.ghost-journal');
      E.DcuPath:= if SameText(ExtractFileExt(E.RealPath), '.pas') then ResolveGhostDcu(Dproj, E.RealPath, AArgs.CheckPlatform) else '';
      Entries[i]:= E;
    end; // for

    if Entries.Count = 0 then
    begin
      Writeln('ghost-check: nothing to overlay.');
      Exit(2);
    end;

    Res:= Default(TCompileCheckResult);
    if AArgs.GhostInPlace then
      try
      { ---- OPT-IN SINCE 2026-09-08: the historical in-place overlay.
        It WRITES YOUR REAL FILES for the duration of the compile. Reachable only
        via --in-place; nothing in the plugin passes it. }
      { Indexed, not for-in: GhostApplyOverlay records the ownership timestamp of
        its own write back into the record, and a for-in loop variable is a COPY
        -- the token would be discarded and every restore would fall back to
        "cannot prove ownership". }
      MakeGhostDir(Dproj);
      for i:= 0 to Entries.Count - 1 do
      begin
        E:= Entries[i];
        GhostApplyOverlay(E);
        Entries[i]:= E;
      end;
      Res:= TCompileChecker.Run(Dproj);
      Res.Findings:= NormalizeFindings(Res.Findings,
        ExtractFilePath(StringReplace(Dproj, '/', '\', [rfReplaceAll])));
    finally
      { ALWAYS restore EVERY overlaid file (each independently hardened). }
      for E in Entries do GhostRestoreOverlay(E);
    end
    else
    begin
      { ---- DEFAULT SINCE 2026-09-08: SHADOW. THE REAL FILES ARE NEVER WRITTEN.

        OWNER'S RULING: "We need to stop unattended rewrites of modified files.
        If file was modified in the editor after the original save time, it means
        we cannot modify it back."

        Every entry this verb receives IS such a file. The plugin stages a buffer
        ONLY when it byte-differs from disk (Editor.pas:3267 skips the equal
        case), so "modified in the editor after save" is not a condition the
        engine has to detect -- it is the definition of the input. The engine
        cannot see the IDE's dirty flag and does not need to.

        What this replaces: the in-place path below overwrote each real file with
        the unsaved buffer, stamped mtime = Now to force a rebuild, compiled the
        whole project, then restored. Restore narrowed the window; it could not
        remove it. Fired unattended 3.5 s after you stopped typing, that window
        was enough for the IDE to see "changed on disk" and offer a reload, and
        accepting DISCARDED the live edits.

        WHY A PER-UNIT SHADOW RATHER THAN A SHADOW PROJECT. A shadow directory
        cannot shadow an msbuild project build: a .dpr binds its units with
        explicit `uses X in 'X.pas'` paths that no unit search path overrides
        (114 such clauses in this repo's own drag-lint.dpr). CompileUnitInContext
        does not use msbuild -- it invokes dcc directly with the shadow dir FIRST
        on -U, which is exactly the override a search path CAN perform. That is
        why this works where a shadowed project build would not.

        ALL dirty buffers go into ONE shadow dir before any compile, so a dirty
        unit that uses another dirty unit sees its buffer too, not the stale disk
        copy.

        WHAT IT NO LONGER CATCHES, stated rather than discovered later: an error
        in a SAVED unit newly caused by a dirty unit's interface change. Only the
        dirty units are compiled, and their dependencies resolve through existing
        .dcu files. Pass --in-place to get the old whole-project behaviour, at
        the risk this ruling exists to remove. }
      ShadowDir:= TPath.Combine(TPath.GetTempPath,
        Format('draglint_ghost_%d_%d', [GetCurrentProcessId, GetTickCount]));
      try
        CreateFolderIfMissing(ShadowDir);
        for i:= 0 to Entries.Count - 1 do
        begin
          E:= Entries[i];
          { Identical to disk means there is nothing unsaved to compile. The
            plugin already filters these, but ghost-check is a public verb and
            another caller may not. }
          if BytesSame(E.BufBytes, E.OrigBytes) then Continue;
          try
            TFile.WriteAllBytes(TPath.Combine(ShadowDir, ExtractFileName(E.RealPath)), E.BufBytes);
          except
            on Ex: Exception do
              Writeln(ErrOutput, 'ghost-check: WARNING: could not write the shadow copy of ', E.RealPath, ' (', Ex.Message, '); the compile may run on a stale file.');
          end;
        end;
        for var Item in Entries do
        begin
          E:= Item;
          if BytesSame(E.BufBytes, E.OrigBytes) then Continue;
          { Only source files are compiled. A .dfm (or .inc) is staged above for the units that read it; given to dcc
            by itself it always fails, and since 1.69 a failed compile is an Error finding (DLX0001). }
          var Ext: string:= ExtractFileExt(E.RealPath);
          if not (SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dpk')) then Continue;
          var UnitRes: TCompileCheckResult:= CompileUnitInContext(E.RealPath, Dproj, AArgs.CheckPlatform, ShadowDir);
          { Map the shadow path in each finding back to the real unit, so the
            IDE can place a marker. Same remap check-unit performs. }
          for var K:= 0 to High(UnitRes.Findings) do
            if SameText(ExtractFileName(UnitRes.Findings[K].RawPath), ExtractFileName(E.RealPath)) then
              UnitRes.Findings[K].RawPath:= E.RealPath;
          Res.Findings:= Res.Findings + UnitRes.Findings;
        end;
      finally
        { Best-effort: a leftover temp dir is harmless, and failing to delete it
          must never turn a successful check into an error. }
        try if TDirectory.Exists(ShadowDir) then TDirectory.Delete(ShadowDir, True); except end;  // dl:ok empty-except@b3c6, try-except-swallowed@b3c6 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
      end;
      Res.Findings:= NormalizeFindings(Res.Findings,
        ExtractFilePath(StringReplace(Dproj, '/', '\', [rfReplaceAll])));
    end;

    ErrCount:= 0;
    WarnCount:= 0;
    HintCount:= 0;
    for F in Res.Findings do
      if SameText(F.Severity, 'Error') then Inc(ErrCount)
    else if SameText(F.Severity, 'Warning') then Inc(WarnCount)
    else if SameText(F.Severity, 'Hint') then Inc(HintCount);

    Fmt:= LowerCase(AArgs.Format);
    if Fmt = 'json' then
    begin
      Sb:= TStringBuilder.Create;
      try
        Sb.Append('[');
        var First:= True;
        for F in Res.Findings do
        begin
          if not First then Sb.Append(',');
          First:= False;
          FilePath:= F.RawPath;
          Sb.Append(Format(
              '{"file":"%s","line":%d,"col":%d,' + '"severity":"%s","code":"%s","message":"%s"}',
              [DRagLint.Core.Model.JsonEscape(FilePath), F.LineNo, F.ColNo, DRagLint.Core.Model.JsonEscape(F.Severity), DRagLint.Core.Model.JsonEscape(F.Code), DRagLint.Core.Model.JsonEscape(F.Message)]));
        end;
        Sb.Append(']');
        Writeln(Sb.ToString);
      finally
        Sb.Free;
      end; // try
    end // if
    else
    begin
      for F in Res.Findings do Writeln(Format('%s(%d,%d): %s %s: %s', [F.RawPath, F.LineNo, F.ColNo, F.Severity, F.Code, F.Message]));
      Writeln(Format('Findings: %d errors, %d warnings, %d hints', [ErrCount, WarnCount, HintCount]));
    end;

    Result:= if ErrCount > 0 then 1 else 0;
  finally
    Entries.Free;
  end; // try
end; // function

{ ====================================================================== }
{ v0.43: check-unit -- in-memory semantic check of one unit               }
{ ====================================================================== }

type
  TUsesSuggestion = record
    Found   : Boolean;
    UnitName: string ;
    Usable  : Boolean; { symbol is in the unit's interface -> addable via uses }
  end;

  // Given an undeclared identifier, find the best unit to add to the uses clause
  // (interface-visible, not already imported, project before library). Reuses the
  // same ranking idea as resolve-uses, distilled to the single best hit.
function SuggestUnitForSymbol(const AStore: ISymbolStore; const AName, AInFile: string): TUsesSuggestion;
var
  Syms       : TArray<TSymbol>             ;
  S          : TSymbol                     ;
  UsedUnits  : TDictionary<string, Boolean>;
  InFileId   : Int64                       ;
  U          : TUnitUse                    ;
  FilePath   : string                      ;
  UnitName   : string                      ;
  LP         : string                      ;
  Usable     : Boolean                     ;
  AlreadyUsed: Boolean                     ;
  IsLib      : Boolean                     ;
  Score      : Integer                     ;
  BestScore  : Integer                     ;
begin
  Result:= Default(TUsesSuggestion);
  Syms:= AStore.FindSymbolsByExactName(AName);
  if Length(Syms) = 0 then Exit;

  UsedUnits:= TDictionary<string, Boolean>.Create;
  try
    if AInFile <> '' then
    begin
      InFileId:= AStore.FindFileIdByPath(TPath.GetFullPath(AInFile));
      if InFileId <= 0 then InFileId:= AStore.FindFileIdByPath(AInFile);
      if InFileId > 0 then
        for U in AStore.GetUnitUsesForFile(InFileId) do UsedUnits.AddOrSetValue(LowerCase(U.UnitName), True);
    end;

    BestScore:= -1;
    for S in Syms do
    begin
      FilePath:= AStore.GetFilePath(S.FileId);
      UnitName:= ChangeFileExt(ExtractFileName(FilePath), '');
      if UnitName = '' then Continue;
      Usable:= S.Section <> 'implementation';
      AlreadyUsed:= UsedUnits.ContainsKey(LowerCase(UnitName));
      LP:= LowerCase(FilePath);
      IsLib:= (LP.Contains('\embarcadero\')) or (LP.Contains('\program files'));

      Score:= 0;
      if Usable then Inc(Score, 10000);
      if not AlreadyUsed then Inc(Score, 1000);
      if not IsLib       then Inc(Score, 100 );
      if Score > BestScore then
      begin
        BestScore:= Score;
        Result.Found := True;
        Result.UnitName:= UnitName;
        Result.Usable := Usable;
      end;
    end; // for
  finally
    UsedUnits.Free;
  end; // try
end; // function
// Compiles ONE unit in full project context (single-unit dcc, deps from DCUs)
// and reports findings FOR THAT UNIT. With --shadow, the unit is read from the
// shadow dir (an overlay of the unsaved editor buffer) so errors reflect edits
// that are not yet saved -- without touching the real file. With --resolve-uses,
// each "Undeclared identifier" error is annotated with the unit to add.
function DoCheckUnit(const AArgs: TArgs): Integer;
var
  TargetBase   : string                                    ;
  Cmd          : string                                    ;
  Disp         : string                                    ;
  Ident        : string                                    ;
  Note         : string                                    ;
  Res          : TCompileCheckResult                       ;
  Store        : ISymbolStore                              ;
  HasStore     : Boolean                                   ;
  Sb           : TStringBuilder                            ;
  First        : Boolean                                   ;
  F            : TCompilerFinding                          ;
  ErrCount     : Integer                                   ;
  WarnCount    : Integer                                   ;
  Sug          : TUsesSuggestion                           ;
  MID          : TMatch                                    ;
  Keep         : Boolean                                   ;
const
  CODE_USED_UNIT_FAILED = 'F2063'; { Could not compile used unit '%s' }
begin
  if AArgs.Target = '' then
  begin
    Writeln('Usage: drag-lint check-unit <unit.pas> [--project <dproj>] ' + '[--shadow <dir>] [--resolve-uses] [--db <sqlite>] [--format json|text]');
    Exit(2);
  end;

  TargetBase:= ExtractFileName(AArgs.Target);

  { T4, 2026-09-11: ONE BUILDER. This was a second, drifted copy of
    CompileUnitInContext's path/cfg/dcc logic, and the drift was not cosmetic --
    this copy had the <BDS>\source filter and CompileUnitInContext did not, which
    cost a 6-minute tier-3 run and a session of debugging. It then misled the
    same session twice more: a fix went into the wrong copy, and a verification
    read the wrong copy's cfg.

    check-unit now calls the same function tier 3 does. Everything below -- the
    findings filter, the JSON, the exit code -- is unchanged. }
  try
    Res:= CompileUnitInContext(AArgs.Target, AArgs.ProjectPath, AArgs.CheckPlatform, AArgs.Shadow);
  finally
    DropCheckUnitWorkDir; { the run's own folder goes with the run, a failed compile's included }
  end;

  if GetEnvironmentVariable('DRAGLINT_DEBUG') <> '' then
  begin
    Writeln(ErrOutput, '[check-unit] CMD: ' + Cmd);
    Writeln(ErrOutput, '[check-unit] EXIT: ' + IntToStr(Res.ExitCode));
    Writeln(ErrOutput, '[check-unit] RAW OUTPUT >>>');
    Writeln(ErrOutput, Res.StdoutText);
    Writeln(ErrOutput, '[check-unit] <<< END, findings=' + IntToStr(Length(Res.Findings)));
  end;

  { open the index only if --resolve-uses asked AND the db exists }
  if NoDbResolved(AArgs.DbPath, 'check-unit') then Exit(2);
  HasStore:= AArgs.ResolveUsesFlag and TFile.Exists(AArgs.DbPath);
  if HasStore then
  begin
    var RoOk: Boolean;
    Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
    if (not RoOk) and StaleDbRefusesRun(AArgs, 'check-unit', AArgs.DbPath) then Exit(2);
  end;

  { COMPILE-TRUNC (1.69): a failed compile with no error placed in the target unit (a cut or unreadable
    message, or an error in another unit) used to filter down to "0 errors", exit 0. Then, and only then,
    the errors that are not the target's are reported too, under their own file ('' = unknown). F2063 'Could not
    compile used unit X' in the target is only the echo of X's error, so it does not hide that error. }
  var FailedElsewhere: Boolean:= Res.ExitCode <> 0;
  for F in Res.Findings do
    if SameText(F.Severity, 'Error') and SameText(ExtractFileName(F.RawPath), TargetBase) and not SameText(F.Code, CODE_USED_UNIT_FAILED) then FailedElsewhere:= False;

  var OtherErrs: Integer:= 0;
  var StoppedIn: string:= '';
  ErrCount:= 0;
  WarnCount:= 0;
  Sb:= TStringBuilder.Create;
  try
    Sb.Append('[');
    First:= True;
    for F in Res.Findings do
    begin
      { keep only findings for the target unit (deps compile silently from DCUs,
        but be defensive about path/basename). }
      var InTarget: Boolean:= SameText(ExtractFileName(F.RawPath), TargetBase);
      Keep:= InTarget or (FailedElsewhere and SameText(F.Severity, 'Error'));
      if not Keep then Continue;

      if not InTarget then
      begin
        if OtherErrs = 0 then StoppedIn:= ExtractFileName(F.RawPath);
        Inc(OtherErrs);
      end
      else if SameText(F.Severity, 'Error') then Inc(ErrCount)
      else if SameText(F.Severity, 'Warning') then Inc(WarnCount);

      { map the shadow path back to the real unit for display }
      Disp:= if InTarget then AArgs.Target else F.RawPath;

      { missing-unit annotation for undeclared identifiers }
      Note:= '';
      var AddUnit: string:= ''; { v0.46: dedicated field for the IDE quick-fix }
      if HasStore and InTarget and SameText(F.Code, 'E2003') then
      begin
        MID:= TRegEx.Match(F.Message, '''([A-Za-z_][A-Za-z0-9_]*)''');
        if MID.Success then
        begin
          Ident:= MID.Groups[1].Value;
          Sug:= SuggestUnitForSymbol(Store, Ident, AArgs.Target);
          if Sug.Found and Sug.Usable then
          begin
            AddUnit:= Sug.UnitName;
            Note:= Format(' -- add unit %s to the uses clause', [Sug.UnitName]);
          end;
        end;
      end;

      if not First then Sb.Append(',');
      First:= False;
      Sb.Append(Format(
          '{"file":"%s","line":%d,"col":%d,"severity":"%s","code":"%s",' + '"message":"%s","fix":"%s","addUnit":"%s"}',
          [DRagLint.Core.Model.JsonEscape(Disp), F.LineNo, F.ColNo, DRagLint.Core.Model.JsonEscape(F.Severity), DRagLint.Core.Model.JsonEscape(F.Code), DRagLint.Core.Model.JsonEscape(F.Message + Note), DRagLint.Core.Model.JsonEscape(Note), DRagLint.Core.Model.JsonEscape(AddUnit)]));
    end; // for
    Sb.Append(']');

    if SameText(AArgs.Format, 'json') then Writeln(Sb.ToString)
    else
    begin
      for F in Res.Findings do
        if SameText(ExtractFileName(F.RawPath), TargetBase) then Writeln(Format('%s(%d): %s %s: %s', [AArgs.Target, F.LineNo, F.Severity, F.Code, F.Message]))
        else if FailedElsewhere and SameText(F.Severity, 'Error') then
          Writeln(Format('%s(%d): %s %s: %s', [if F.RawPath = '' then '<unknown file>' else F.RawPath, F.LineNo, F.Severity, F.Code, F.Message]));
      { the counts are the target's own; a compile that stopped elsewhere is said to be there }
      var Tail: string:= '';
      if OtherErrs > 0 then
        Tail:= Format('; the compile %s, so %s was not fully checked',
          [if StoppedIn = '' then 'failed at a place the compiler did not say' else 'stopped in ' + StoppedIn, TargetBase]);
      Writeln(Format('-- %d error(s), %d warning(s) in %s%s', [ErrCount, WarnCount, TargetBase, Tail]));
    end;
  finally
    Sb.Free;
  end; // try

  Result:= if ErrCount + OtherErrs > 0 then 1 else 0;
end; // function

// v0.43: drag-lint cycles --db <sqlite> [--edges] [--format json|text]
// Reports circular unit dependencies (strongly-connected components of the
// unit-uses graph). These all compile (a pure interface cycle is illegal F2047,
// broken here by an implementation back-edge); we flag cycles that carry
// interface coupling (widest recompile blast radius) and, with --edges, list
// the actual uses edges + move-to-implementation candidates + layering
// inversions (e.g. COMMON -> CLIENT) so you can see exactly which line to cut.
function DoCycles(const AArgs: TArgs): Integer;
type
  TEdgeSet = TDictionary<string, Boolean>;
  { one interface-section reference of unit A to a symbol declared in unit B }
  TIntfEdgeSym = record
    Name: string ;
    Line: Integer;
    Kind: string ;
  end;
var
  Store    : ISymbolStore                      ;
  CycGraph : TCycleGraph                       ; { BuildCycleGraph; the four below alias it }
  Adj      : TDictionary<string, TList<string>>; { unit -> used units (lower) }
  IntfEdges: TEdgeSet                          ; { "a->b" if a uses b in intf }
  UnitFile : TDictionary<string, string>       ; { unit stem -> source path }
  UnitFid  : TDictionary<string, Int64>        ; { unit stem -> file_id (--causes) }
  Sccs   : TList<TArray<string>>       ;
  JArr   : TJSONArray                  ;
  i      : Integer                     ;
  CopyUnits: TArray<string>            ; { 2.2 CYCTAG: the index's conditional library copies (project_copies) }

  function UnitNameOfFile(const APath: string): string;
  var
    S: string;
  begin
    { indexed paths may use '/' -- normalise so ExtractFileName strips the dir }
    S:= StringReplace(APath, '/', '\', [rfReplaceAll]);
    Result:= LowerCase(ChangeFileExt(ExtractFileName(S), ''));
  end;

{ coarse layer from the path so we can flag inverted dependencies }
  function LayerOf(const APath: string): string;
  var
    L: string;
  begin
    L:= LowerCase(APath);
    if L.Contains('\common\') then Result:= 'COMMON'
    else if L.Contains('\client\') then Result:= 'CLIENT'
    else if L.Contains('\server\') then Result:= 'SERVER'
    else Result:= '';
  end;

  { E18 T6: recipe R2 reads class ancestry from the platform library -- the explicit
    --library-db, else the manifest's library section for EffectiveIndexPlatform (--platform, else
    the --project's active platform, else Win32 -- lane 148 CY, the platform --fix builds for),
    as `resolve-dbs --platform` lists it. Opened READ-ONLY; without one, R2 refuses
    wherever the answer needs it. `--library-db none` opens no library at all (fix
    round 1: test runners must never reach the real one through the manifest).
    E18 T13: shared by --plan, --fix and the --causes JSON (its fix object). }
  function OpenPlanLibrary(out pFailed: Boolean; out pMessage: string): ISymbolStore;
  var
    LibPath: string;
  begin
    pFailed := False;
    pMessage:= '';
    Result  := nil;
    LibPath:= '';
    if (Length(AArgs.LibraryDbs) > 0) and SameText(AArgs.LibraryDbs[0], 'none') then
      Writeln(ErrOutput, 'drag-lint: note: cycles --plan reads no platform library (--library-db none)')
    else if Length(AArgs.LibraryDbs) > 0 then
    begin
      LibPath:= AArgs.LibraryDbs[0];
      if not TFile.Exists(LibPath) then
      begin
        pMessage:= 'library database not found: ' + LibPath;
        pFailed := True;
        Exit;
      end;
    end
    else
      try
        var Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
        var LibDbs  := LibrarySectionDbs(Manifest);
        var LibRes  := DRagLint.Project.Resolver.TProjectResolver.Create;
        try
          { lane 148 CY (D4/D5): the platform the --fix build uses (K5 ruling a3: --platform, else the
            --project's active platform, else Win32), no longer a fixed win64 }
          var LibPlatform: string:= EffectiveIndexPlatform(AArgs.CheckPlatform, AArgs.ProjectPath);
          ChooseLibrarySections(Manifest, AArgs, LibPlatform);
          for var D in TDbSelect.Resolve(Manifest, LibPlatform, LibRes, True) do
            if IsLibrarySectionDb(LibDbs, D) and TFile.Exists(D) then
            begin
              LibPath:= D;
              Break;
            end;
        finally
          LibRes.Free;
        end;
      except
        on E: Exception do
        begin
          LibPath:= '';
          Writeln(ErrOutput, Format('drag-lint: note: cycles --plan: no platform library (%s: %s)', [E.ClassName, E.Message]));
        end;
      end;
    if (LibPath <> '') and not SameText(ExpandFileName(LibPath), ExpandFileName(AArgs.DbPath)) then
    begin
      var LibOk: Boolean;
      Result:= OpenReadOnlyStore(LibPath, LibOk);
      if not LibOk then Result:= nil;
      Writeln(ErrOutput, 'drag-lint: note: cycles --plan reads class ancestry from ' +
        (if Result <> nil then LibPath else '(none: ' + LibPath + ' did not open)'));
    end
    { v210 TAILS21B (N39): no library named anywhere used to say nothing, and recipe R3 then refused every group whose
      hub reads an ancestor member, so the run fell back to the planner in silence }
    else if (LibPath = '') and (Length(AArgs.LibraryDbs) = 0) then
      Writeln(ErrOutput, 'drag-lint: note: cycles --plan reads no platform library (no drag-lint.json names one, ' +
        'no --library-db): members a class inherits from a library ancestor stay unknown, so recipe R3 (hub surface) ' +
        'refuses a group that reads one and the planner''s plan is used instead; pass --library-db <lib.sqlite>');
  end;

  { The symbols in A's INTERFACE section that are declared in unit B -- what forces the
    interface edge A->B (--causes, --f2047). First reference per name, in reference
    order. Best-effort: the index can miss refs like set types. }
  function IntfEdgeSymbols(const A, B: string): TArray<TIntfEdgeSym>;
  var
    Afid : Int64                        ;
    APath: string                       ;
    ImplL: Integer                      ;
    Seen : TDictionary<string, Boolean> ;
    One  : TIntfEdgeSym                 ;
  begin
    Result:= nil;
    if not UnitFid.TryGetValue(A, Afid) then Exit;
    APath:= '';
    UnitFile.TryGetValue(A, APath);
    ImplL:= MaxInt;
    if TFile.Exists(APath) then
    begin
      var LS:= TStringList.Create;
      try
        TSourceFile.LoadLines(LS, APath);
        for var kk:= 0 to LS.Count - 1 do
          if SameText(Trim(LS[kk]), 'implementation') then
          begin
            ImplL:= kk + 1;
            Break;
          end;
      finally
        LS.Free;
      end;
    end;
    Seen:= TDictionary<string, Boolean>.Create;
    try
      for var R in Store.GetReferencesFromFile(Afid) do
      begin
        if R.StartLine >= ImplL then Continue; { interface only }
        if Seen.ContainsKey(LowerCase(R.NameText)) then Continue;
        for var Sym in Store.FindSymbolsByExactName(R.NameText) do
          if SameText(UnitNameOfFile(Store.GetFilePath(Sym.FileId)), B) then
          begin
            One.Name:= R.NameText;
            One.Line:= R.StartLine;
            One.Kind:= Sym.Kind.ToText;
            Result:= Result + [One];
            Seen.AddOrSetValue(LowerCase(R.NameText), True);
            Break;
          end;
      end; // for
    finally Seen.Free; end; // try
  end;

  { N-09 `cycles --f2047 [--unit <stem>]`: only the cycles made ENTIRELY of interface uses
    edges -- the ones dcc rejects with F2047 -- each with the symbols forcing its edges and
    the next commands. --unit takes the name from dcc's message; a unit in no such cycle is
    exit 0 with a note (the index may be stale). }
  function ReportF2047: Integer;
  var
    Groups : TList<TArray<string>>;
    Want   : string               ;
    Shown  : Integer              ;
    PlanCmd: string               ;
    JArrF  : TJSONArray           ;
  begin
    Result:= 0;
    Want:= LowerCase(Trim(AArgs.GhostUnit));
    if EndsText('.pas', Want) then Want:= ChangeFileExt(Want, '');
    PlanCmd:= Format('drag-lint cycles --db "%s" --plan', [AArgs.DbPath]);
    Shown:= 0;
    JArrF:= nil;
    Groups:= ComputeInterfaceSccs(CycGraph);
    try
      if SameText(AArgs.Format, 'json') then JArrF:= TJSONArray.Create;
      for var Comp in Groups do
      begin
        if (Want <> '') and (IndexStr(Want, Comp) < 0) then Continue;
        Inc(Shown);
        var FixUnit: string:= if Want <> '' then Want else Comp[0];
        var FixCmd: string:= Format('drag-lint cycles --db "%s" --fix --project "%s" --unit %s',
          [AArgs.DbPath, (if AArgs.ProjectPath <> '' then AArgs.ProjectPath else '<X.dproj>'), FixUnit]);
        var JO    : TJSONObject:= nil;
        var JEdges: TJSONArray := nil;
        if JArrF <> nil then
        begin
          JO:= TJSONObject.Create;
          JArrF.AddElement(JO);
          var JUnits:= TJSONArray.Create;
          JO.AddPair('units', JUnits);
          for var U in Comp do JUnits.Add(U);
          JEdges:= TJSONArray.Create;
          JO.AddPair('edges', JEdges);
        end
        else
        begin
          if Shown = 1 then
            Writeln('F2047: interface-only cycle(s) -- dcc rejects each with "Circular unit reference":');
          Writeln(Format('  [%d units] %s', [Length(Comp), string.Join(' <-> ', Comp)]));
        end;
        for var A in Comp do
          for var B in Comp do
          begin
            if (A = B) or not IntfEdges.ContainsKey(A + '->' + B) then Continue;
            var Syms:= IntfEdgeSymbols(A, B);
            if JEdges <> nil then
            begin
              var JE:= TJSONObject.Create;
              JEdges.AddElement(JE);
              JE.AddPair('from', A);
              JE.AddPair('to', B);
              var JSyms:= TJSONArray.Create;
              JE.AddPair('symbols', JSyms);
              for var S in Syms do
              begin
                var JS:= TJSONObject.Create;
                JSyms.AddElement(JS);
                JS.AddPair('name', S.Name);
                JS.AddPair('line', TJSONNumber.Create(S.Line));
                JS.AddPair('kind', S.Kind);
              end;
            end
            else if Length(Syms) = 0 then
              Writeln(Format('      %s''s INTERFACE uses %s: no specific symbol resolved (index gap -- inspect it by hand)', [A, B]))
            else
            begin
              Writeln(Format('      %s''s INTERFACE uses %s via:', [A, B]));
              for var S in Syms do
                Writeln(Format('          line %d: %s  [%s]', [S.Line, S.Name, S.Kind]));
            end;
          end;
        if JO <> nil then
        begin
          JO.AddPair('plan', PlanCmd);
          JO.AddPair('fix', FixCmd);
        end
        else
        begin
          Writeln('      next: ' + PlanCmd);
          Writeln('            ' + FixCmd);
        end;
      end; // for
      if JArrF <> nil then WriteCycles(AArgs, JArrF)
      else if Shown = 0 then
      begin
        if Want <> '' then
          Writeln(Format('%s is in no interface-only cycle (the index may be stale: reindex)', [AArgs.GhostUnit]))
        else
          Writeln('F2047: no interface-only cycle -- dcc reports no circular unit reference for this index.');
      end;
    finally
      JArrF.Free;
      Groups.Free;
    end; // try
  end;
var
  FixCode: Integer       ; { cycles --fix: RunCycleFix's exit code; -1 = not a --fix run }
  Only   : Integer       ; { 2.9 W3-6: the 1-based group --unit names; 0 = every group }

  { Is group pIndex (1-based) left out because --unit names another one? }
  function Skipped(pIndex: Integer): Boolean;
  begin
    Result:= (Only > 0) and (pIndex <> Only);
  end;

begin
  FixCode:= -1;
  Only:= 0;
  if NoDbResolved(AArgs.DbPath, 'cycles') then Exit(2);
  var OwnLibAnswer: Boolean:= AArgs.Plan or AArgs.Fix or (AArgs.Causes and SameText(AArgs.Format, 'json'));
  if LibraryDbArgRefused(AArgs, {AMissingToo=}not OwnLibAnswer) then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'cycles', AArgs.DbPath) then Exit(2);

  { E18 T15b: the graph and the Tarjan pass live in DRagLint.Report.CyclePlan (BuildCycleGraph,
    ComputeSccs), shared with the per-file circular-uses finding of `lint <file>` }
  CycGraph := BuildCycleGraph(Store);
  Adj      := CycGraph.Adj;
  IntfEdges:= CycGraph.IntfEdges;
  UnitFile := CycGraph.UnitFile;
  UnitFid  := CycGraph.UnitFid;
  Sccs     := nil;
  try
    Sccs:= ComputeSccs(CycGraph);
    CopyUnits:= CycleCopyUnits(Store);

    if AArgs.F2047 then
    begin
      if AArgs.Plan or AArgs.Fix then
      begin
        Writeln(ErrOutput, 'ERROR: cycles --f2047 does not combine with --plan or --fix -- it prints those commands per cycle');
        Exit(2);
      end;
      Exit(ReportF2047);
    end;

    { --hub-surface (spec 2026-11-08-hub-scc-phased P2): recipe R3 in place of the planner. Phase P6 (lane v151 I10,
      after the Loader apply built with 0 errors): the --plan dry run asks R3 first WITHOUT the switch, for a group R3
      predicts to break; --no-hub-surface gives the planner's plan. Since 1.51.1 (lane v1511 CYC, T06) --fix
      --hub-surface runs R3 through the compile gate. Since 1.52 (owner ruling B9b, lane v152 HUB) the same default
      holds for writing (--plan --apply), --fix and the --causes --format json fix object: R3 for a group it breaks
      (R3DefaultGroup), the planner for every other group; --no-hub-surface = the planner everywhere. }
    if AArgs.HubSurface and AArgs.NoHubSurface then
    begin
      Writeln(ErrOutput, 'ERROR: cycles --hub-surface and --no-hub-surface exclude each other');
      Exit(2);
    end;
    if AArgs.HubSurface then
    begin
      { lane 149 CYA (P6 prep): --plan dry run = the planner with R3 asked first per group; --causes --format json = R3's
        fix object without the planner for a group R3 plans; --apply = R3 writes one group (below) }
      var HubJson:= SameText(AArgs.Format, 'json');
      { lane v1511 CYC (T06): --fix --hub-surface = R3 through the compile gate (DRagLint.CLI.CycleFix.RunHubSurfaceFix) }
      if (not AArgs.Fix) and ((HubJson and (AArgs.Plan or not AArgs.Causes)) or ((not HubJson) and not AArgs.Plan)) then  // dl:ok boolean-expression-complexity@b7e3 -- one dispatch condition over the verb flags (re-reviewed v1511 CYC: --fix now passes)
      begin
        Writeln(ErrOutput, 'ERROR: cycles --hub-surface needs --plan (text; --apply writes one group), --causes --format json or --fix (R3 through the compile gate)');
        Exit(2);
      end;
    end;
    { 1.52 (owner ruling B9b, lane v152 HUB): --plan --apply without a switch writes R3 for a group R3 predicts to
      break (R3DefaultGroup, the group --fix takes); any other group: the old default, nothing written }
    var HubApplyGroup:= 0;
    var HubApplyLib: ISymbolStore:= nil;
    var HubLibFailed:= False;
    var HubLibMessage:= '';
    if AArgs.Plan and AArgs.Apply and not AArgs.NoHubSurface then
    begin
      { lane 149 CYA: the platform library types an ancestor's member (`frmMain.Invalidate`); without it that member stays refused }
      HubApplyLib:= OpenPlanLibrary(HubLibFailed, HubLibMessage);
      if not AArgs.HubSurface then
        HubApplyGroup:= R3DefaultGroup(Store, HubApplyLib, Sccs, CycGraph, (if AArgs.FixCycleGiven then AArgs.FixCycle else 0), AArgs.GhostUnit);
    end;
    if (AArgs.HubSurface or (HubApplyGroup > 0)) and AArgs.Plan and AArgs.Apply then
    begin
      var HubOpts:= Default(THubSurfaceOptions);
      HubOpts.Apply     := AArgs.Apply;
      HubOpts.NoBackup  := AArgs.NoBackup;
      HubOpts.CycleIndex:= if AArgs.FixCycleGiven then AArgs.FixCycle else HubApplyGroup;
      HubOpts.UnitStem  := LowerCase(AArgs.GhostUnit);
      HubOpts.LibraryStore:= HubApplyLib;
      if HubLibFailed then Writeln(ErrOutput, 'drag-lint: note: cycles --hub-surface: ', HubLibMessage, ' -- ancestor members stay refused');
      var HubLines:= TStringList.Create;
      try
        Result:= RunHubSurface(Store, Sccs, CycGraph, HubOpts, HubLines);
        WriteCyclePlan(AArgs, HubLines.ToStringArray);
      finally
        HubLines.Free;
      end;
      Exit;
    end;

    { 2.9 W3-6: --unit narrows the list, --causes, --plan and the graph to the group that holds the unit, as it does for
      --fix (which refuses an unknown unit itself). The groups keep their numbers: the printed commands name them. }
    if (Trim(AArgs.GhostUnit) <> '') and not AArgs.Fix then
    begin
      Only:= GroupOfUnit(Sccs, Trim(AArgs.GhostUnit));
      if Only = 0 then
      begin
        Writeln(ErrOutput, Format('drag-lint: note: cycles: unit %s is in no circular group (the index may be stale: reindex)', [AArgs.GhostUnit]));
        if SameText(AArgs.Format, 'json') then
        begin
          JArr:= TJSONArray.Create;
          try
            WriteCycles(AArgs, JArr);
          finally
            JArr.Free;
          end;
        end
        else if AArgs.Plan then WriteCyclePlan(AArgs, [])
        else if not SameText(AArgs.Format, 'dot') and (AArgs.RenderDir = '') then Writeln(CCycleNone);
        Exit(0);
      end;
    end;

    { 2.9 W42C: the planner and the causes know a unit by name; with two files of one name they would pick one by order }
    if (AArgs.Plan or AArgs.Causes) and not AArgs.Fix then
    begin
      var Twins:= CycleNamesakeText(Store, Sccs, (if Trim(AArgs.GhostUnit) <> '' then Only else 0), {AEveryGroup=}True);
      if Twins <> '' then
      begin
        Writeln(ErrOutput, 'ERROR: cycles: ', Twins, ' -- not planned; index the project alone (index --project <x.dproj> --db <db> --rebuild)');
        Exit(2);
      end;
    end;

    if AArgs.Plan or AArgs.Fix then
    begin
      { mechanical markdown refactoring playbook -- DRagLint.Report.CyclePlan; --fix = its dry-run verdict }
      var Graph: TCycleGraph;
      Graph.Adj      := Adj;
      Graph.IntfEdges:= IntfEdges;
      Graph.UnitFile := UnitFile;
      Graph.UnitFid  := UnitFid;
      { E18 T6 / T13: the platform library for recipe R2 (OpenPlanLibrary) }
      var LibFailed: Boolean;
      var LibMessage: string;
      var LibStore: ISymbolStore:= OpenPlanLibrary(LibFailed, LibMessage);
      if LibFailed then
      begin
        if AArgs.Fix then
        begin
          { E18 final review M1: --fix --format json answers with a cycle-fix/1 error document }
          var ErrOpts:= Default(TCycleFixOptions);
          ErrOpts.Json:= SameText(AArgs.Format, 'json');
          ReportCycleFixError(ErrOpts, LibMessage);
        end
        else Writeln('ERROR: ', LibMessage);
        Exit(2);
      end;
      if AArgs.Fix then
      begin
        var FixOpts:= Default(TCycleFixOptions);
        FixOpts.Project  := AArgs.ProjectPath;
        FixOpts.Db       := AArgs.DbPath;
        FixOpts.Platform := AArgs.CheckPlatform;
        FixOpts.Apply    := AArgs.Apply;
        FixOpts.NoBackup := AArgs.NoBackup;
        FixOpts.NoReindex:= AArgs.NoReindex;
        FixOpts.NoCompile:= AArgs.NoCompile;
        FixOpts.ShadowOut:= AArgs.ShadowOut;
    FixOpts.RsVars   := AArgs.CycleRsVars;
    FixOpts.BuildTimeout:= AArgs.CycleBuildTimeout;
        FixOpts.CycleIndex:= AArgs.FixCycle;
        FixOpts.CycleGiven:= AArgs.FixCycleGiven;
        FixOpts.UnitStem := AArgs.GhostUnit;
        FixOpts.Part     := AArgs.FixPart;
        FixOpts.LibraryDbs:= AArgs.LibraryDbs;
        FixOpts.RulesDir  := AArgs.RulesDir;
        FixOpts.Json     := SameText(AArgs.Format, 'json');
        FixOpts.HubSurface:= AArgs.HubSurface;
        FixOpts.NoHubSurface:= AArgs.NoHubSurface;
        { 2.3 INT23E: a group made only of conditional library copies is "not fixable here" (2.2 CYCTAG);
          --fix sees the project's groups only, in the order and numbering the text report gives them }
        var FixSccs:= TList<TArray<string>>.Create;
        try
          for var Group in Sccs do
            if not IsCopyOnlyGroup(Group, CopyUnits) then FixSccs.Add(Group);
          FixCode:= RunCycleFix(FixOpts, Store, FixSccs, Graph, LibStore);
        finally
          FixSccs.Free;
        end;
      end
      else
      begin
        var PlanLines:= TStringList.Create;
        try
          var OnlyGroup: Integer:= Only;
          var GroupHook: TCycleGroupHook:= nil;
          if not AArgs.NoHubSurface or (OnlyGroup > 0) then
          begin
            var AskHub:= not AArgs.NoHubSurface;
            var HubAsked:= AArgs.HubSurface;  // False = the 1.51 default: only a group R3 predicts to break, no refusal note
            GroupHook:= function(pIndex: Integer; const pOut: TStrings): Boolean
              begin
                if (OnlyGroup > 0) and (pIndex <> OnlyGroup) then Exit(True); { not the group of --unit: no lines, no planning }
                Result:= AskHub and HubSurfaceGroupLines(Store, LibStore, Sccs[pIndex - 1], pIndex, Graph, pOut, HubAsked);
              end;
          end;
          RenderCyclePlaybook(Store, AArgs.DbPath, Sccs, Graph, PlanLines, LibStore, AArgs.ProjectPath, GroupHook, AArgs.NoHubSurface);
          WriteCyclePlan(AArgs, PlanLines.ToStringArray);
        finally
          PlanLines.Free;
        end; // try
      end;
    end // if
    else if SameText(AArgs.Format, 'dot') or (AArgs.RenderDir <> '') then
    begin
      { 1.69 SHOW-GRAPH: each cycle is a ring (a cluster). Owner 2026-12-13 (Q1): ONLY the edge(s) the fix plan breaks
        are red and labelled "fix breaks this"; every other cycle edge is plain. 1.69.1 SHOWGRAPH-R3: "the fix plan" is
        what --plan / --fix take by default -- every edge recipe R3 removes in a group R3 breaks (HubSurfaceCutEdges);
        in any other group, and everywhere under --no-hub-surface, the planner's: the cut edge of an
        implementation-only group (Part B, View.Edge), or the interface uses entries Part A moves or removes. }
      var PlanLibFailed: Boolean;
      var PlanLibMessage: string;
      var PlanLib: ISymbolStore:= OpenPlanLibrary(PlanLibFailed, PlanLibMessage);
      if PlanLibFailed then
      begin
        Writeln(ErrOutput, 'ERROR: ', PlanLibMessage);
        Exit(2);
      end;
      var AskR3:= not AArgs.NoHubSurface;
      var Chosen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      var G: TDotGraph:= TDotGraph.Create('DragLintCycles');
      try
        var PlanGraph: TCycleGraph:= CycGraph;
        VisitCyclePlans(Store, AArgs.DbPath, Sccs, PlanGraph, PlanLib,
          function(const pView: TCyclePlanView; const pRender: TFunc<TArray<string>>): Boolean
          begin
            if AskR3 then
            begin
              var R3Edges:= HubSurfaceCutEdges(Store, PlanLib, Sccs[pView.CycleIndex - 1], pView.CycleIndex, PlanGraph);
              for var R3Edge in R3Edges do Chosen.AddOrSetValue(R3Edge, True);
              if Length(R3Edges) > 0 then Exit(True);
            end;
            if pView.Edge <> '' then Chosen.AddOrSetValue(LowerCase(pView.Edge), True);
            for var U in pView.UseDecisions do
              if SameText(U.Section, 'interface') and (SameText(U.Action, 'move') or SameText(U.Action, 'remove')) then
                Chosen.AddOrSetValue(LowerCase(ChangeFileExt(ExtractFileName(U.FilePath), '') + '->' + U.UnitName), True);
            Result:= True;
          end, Only);
        for i:= 0 to Sccs.Count - 1 do
        begin
          if Skipped(i + 1) then Continue;
          var Comp:= Sccs[i];
          G.AddCluster(Format('cycle %d (%d units)', [i + 1, Length(Comp)]), Comp);
          for var A in Comp do
          begin
            var NeighborsL: TList<string>;
            if not Adj.TryGetValue(A, NeighborsL) then Continue;
            for var B in NeighborsL do
            begin
              var InComp:= False;
              for var C in Comp do if C = B then InComp:= True;
              if (A = B) or not InComp then Continue;
              var IsCut:= Chosen.ContainsKey(LowerCase(A + '->' + B));
              G.AddEdge(A, B, '', (if IsCut then 'fix breaks this' else ''), IsCut);
            end;
          end;
        end;
        if AArgs.RenderDir <> '' then FixCode:= RenderGraphBundle(G.Render, AArgs.RenderDir, 'Circular Uses')
        else if AArgs.Output <> '' then
        begin
          WriteOutputFile(AArgs.Output, G.Render);
          Writeln('Wrote ', AArgs.Output);
        end
        else Write(G.Render);
      finally
        G.Free;
        Chosen.Free;
      end;
    end    else if SameText(AArgs.Format, 'json') then
    begin
      JArr:= TJSONArray.Create;
      try
        for i:= 0 to Sccs.Count - 1 do
        begin
          var Comp:= Sccs[i];
          var JO      := TJSONObject.Create;
          var JMembers:= TJSONArray .Create;
          var HasIntf:= False;
          for var A in Comp do
          for var B in Comp do
              if (A <> B) and IntfEdges.ContainsKey(A + '->' + B) then HasIntf:= True;
          for var A in Comp do JMembers.Add(A);
          JO.AddPair('units', JMembers);
          JO.AddPair('size', TJSONNumber.Create(Length(Comp)));
          JO.AddPair('interface_cycle', TJSONBool.Create(HasIntf));
          { 2.2 CYCTAG: only a copy-only group carries the key, so a project's JSON stays byte-identical }
          if IsCopyOnlyGroup(Comp, CopyUnits) then JO.AddPair('copy_only', TJSONBool.Create(True));
          { --hub (spec 2026-11-08-hub-scc-phased P1): the hub analysis of the group, read-only }
          if AArgs.Hub then AddCycleHubJson(AnalyseCycleHubs(Store, Comp, CycGraph), JO);
          JArr.AddElement(JO);
        end;
        if AArgs.Causes then
        begin
          { E18 T4: per-edge surfaces (TEdgeSurface) -- only on request, so the default call stays fast }
          var EdgeGraph: TCycleGraph;
          EdgeGraph.Adj      := Adj;
          EdgeGraph.IntfEdges:= IntfEdges;
          EdgeGraph.UnitFile := UnitFile;
          EdgeGraph.UnitFid  := UnitFid;
          EdgeGraph.Reads    := NewCycleReadMemo(Store);  { lane 150 CY3: the three planners below share the store reads }
          AddCycleEdgeSurfaces(Store, Sccs, EdgeGraph, JArr, Only);
          { E18 T13: the fix object per group -- the planner's verdict, edges and the exact commands }
          { a library that cannot be opened must not change the rest of the --causes output: the fix
            objects say so instead (E18 T13 fix round) }
          var JsonLibFailed: Boolean;
          var JsonLibMessage: string;
          var HintIn: TCycleFixHintInput;
          HintIn.Store:= Store;
          HintIn.DbPath:= AArgs.DbPath;
          HintIn.Sccs:= Sccs;
          HintIn.Graph:= EdgeGraph;
          HintIn.LibStore:= OpenPlanLibrary(JsonLibFailed, JsonLibMessage);
          HintIn.FixProject:= AArgs.ProjectPath;
          HintIn.FixNoHubSurface:= AArgs.NoHubSurface;  { 1.52.3: the hint names the planner the run used }
          HintIn.Unavailable:= (if JsonLibFailed then 'library unavailable: ' + (if JsonLibMessage <> '' then JsonLibMessage else 'the platform library could not be opened') else '');
          HintIn.FixHook:= nil;
          HintIn.Only:= Only;
          { 1.52 (owner ruling B9b): R3's fix object by default for a group R3 breaks; --hub-surface also for one it
            cannot break; --no-hub-surface = the planner's object for every group }
          if not AArgs.NoHubSurface then
            HintIn.FixHook:= HubSurfaceFixHook(Store, HintIn.LibStore, Sccs, EdgeGraph, AArgs.DbPath, AArgs.HubSurface);
          AddCycleFixHints(HintIn, JArr);
        end;
        for i:= JArr.Count downto 1 do
          if Skipped(i) then JArr.Remove(i - 1).Free;
        WriteCycles(AArgs, JArr);
      finally
        JArr.Free;
      end; // try
    end // if
    else
    begin
      if Sccs.Count = 0 then Writeln(CCycleNone)
      else
      begin
        { 2.2 CYCTAG: the project's cycles first, then the groups made only of library copies under their own heading }
        var Order: TArray<Integer>:= nil;
        for var K:= 0 to Sccs.Count - 1 do
          if not IsCopyOnlyGroup(Sccs[K], CopyUnits) then Order:= Order + [K];
        var ProjectGroups:= Length(Order);
        for var K:= 0 to Sccs.Count - 1 do
          if IsCopyOnlyGroup(Sccs[K], CopyUnits) then Order:= Order + [K];
        { 2.3 INT23E: no project cycle reads as none, even when library-copy groups follow under their heading }
        Writeln(if ProjectGroups = 0 then CCycleNone else CycleCountLine(ProjectGroups, Sccs.Count - ProjectGroups));
        for var OrderIdx:= 0 to High(Order) do
        begin
          i:= Order[OrderIdx];
          if Skipped(i + 1) then Continue;
          if (OrderIdx = ProjectGroups) and (ProjectGroups < Sccs.Count) then Writeln(CCycleCopyHeading);
          var Comp:= Sccs[i];
          var HasIntf:= False;
          for var A in Comp do
          for var B in Comp do
              if (A <> B) and IntfEdges.ContainsKey(A + '->' + B) then HasIntf:= True;
          Writeln(Format(CCycleGroupFmt, [Length(Comp), string.Join(' <-> ', Comp), (if HasIntf then CCycleTagInterface else CCycleTagImplOnly)]));

          { --edges: list the actual uses edges inside the cycle, with section
            and layering, so you see exactly which line to move/cut. }
          if AArgs.Edges then
          begin
            for var A in Comp do
            begin
              var NeighborsL: TList<string>;
              if not Adj.TryGetValue(A, NeighborsL) then Continue;
              for var B in NeighborsL do
              begin
                { only edges that stay inside this cycle }
                var InComp:= False;
                for var C in Comp do if C = B then InComp:= True;
                if not InComp then Continue;

                var Sect: string;
                Sect:= if IntfEdges.ContainsKey(A + '->' + B) then 'interface  <-- move-to-implementation candidate' else 'implementation';

                var PathA, PathB, Lay: string;
                UnitFile.TryGetValue(A, PathA);
                UnitFile.TryGetValue(B, PathB);
                Lay:= '';
                if (LayerOf(PathA) = 'COMMON') and ((LayerOf(PathB) = 'CLIENT') or (LayerOf(PathB) = 'SERVER')) then
                  Lay:= Format('   [LAYERING: %s -> %s, inverted]', [LayerOf(PathA), LayerOf(PathB)]);

                Writeln(Format('      %s uses %s  [%s]%s', [A, B, Sect, Lay]));
              end; // for
            end; // for
          end; // if

          { --causes: for each INTERFACE edge A->B, pinpoint the exact symbols in
            A's interface that reference B -- the things to move/extract to break
            the dependency. (Best-effort: the index can miss refs like set types,
            so treat as a starting point, not exhaustive.) }
          if AArgs.Causes then
          begin
            for var A in Comp do
            for var B in Comp do
              begin
                if (A = B) or not IntfEdges.ContainsKey(A + '->' + B) then Continue;
                if not UnitFid.ContainsKey(A) then Continue;
                var Syms:= IntfEdgeSymbols(A, B);
                if Length(Syms) > 0 then Writeln(Format('      * %s''s INTERFACE needs %s via:', [A, B]));
                for var S in Syms do
                  Writeln(Format('          line %d: %s  [%s]  -> move/extract this', [S.Line, S.Name, S.Kind]));
                if Length(Syms) = 0 then
                  Writeln(Format('      * %s -> %s interface dep: no specific symbol ' + 'resolved (index gap -- inspect %s''s interface uses of %s by hand)', [A, B, A, B]));
              end; // for
          end; // if

          { --hub (spec 2026-11-08-hub-scc-phased P1): the units whose removal leaves the
            group acyclic, with the edges, weights and surfaces on each side. Read-only. }
          if AArgs.Hub then
            for var HubLine in CycleHubLines(AnalyseCycleHubs(Store, Comp, CycGraph)) do Writeln(HubLine);
        end; // for
        if not (AArgs.Edges or AArgs.Causes or AArgs.Hub) then Writeln(CCycleEdgesHint);
      end; // else
    end; // else
    Result:= if FixCode >= 0 then FixCode else 0;
  finally
    FreeCycleGraph(CycGraph);
    Sccs.Free;
  end; // try
end; // begin

// v0.43: drag-lint uses-audit <unit.pas> --db <sqlite> [--format json|text] [--json]
// Index-based PROPOSAL of uses-clause cleanups for one unit:
//   - units in the INTERFACE uses that are only referenced from the
//     implementation section -> "move to implementation"
//   - units that are not referenced at all -> "appears unused"
// Only audits project units that are in the index (never RTL/library uses).
// These are CANDIDATES: the rewriter (uses-fix) compiler-verifies each before
// applying, because the tree-sitter index can miss some references.
function DoUsesAudit(const AArgs: TArgs): Integer;
var
  Store  : ISymbolStore ;
  FileId : Int64        ;
  Auditor: TUsesAuditor ;
  JArr   : TJSONArray   ;
  nMove  : Integer      ;
  nUnused: Integer      ;
begin
  var IsJson: Boolean:= AArgs.AsJson or SameText(AArgs.Format, 'json'); { 2.8 JSON28: --json too }
  if AArgs.Target = '' then
  begin
    Writeln('Usage: drag-lint uses-audit <unit.pas> --db <sqlite> [--format json|text] [--json]');
    Exit(2);
  end;
  if NoDbResolved(AArgs.DbPath, 'uses-audit') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'uses-audit', AArgs.DbPath) then Exit(2);

  { The verdict routine lives in DRagLint.Lint.UsesAudit (gap-rules wave G8), shared with the
    uses-movable-to-implementation lint rule. }
  Auditor:= TUsesAuditor.Create(Store);
  try
    if not Auditor.TryFindFile(AArgs.Target, FileId) then
    begin
      Writeln('Not indexed (re-run "drag-lint index"): ', AArgs.Target);
      Exit(2);
    end;

    JArr:= TJSONArray.Create;
    nMove:= 0;
    nUnused:= 0;
    try
      for var Row in Auditor.Audit(FileId, AArgs.Target) do
      begin
        if Row.Verdict = USES_VERDICT_UNUSED then Inc(nUnused) else Inc(nMove);
        if IsJson then
        begin
          var JO:= TJSONObject.Create;
          JO.AddPair('unit', Row.UnitName);
          JO.AddPair('verdict', Row.Verdict);
          JO.AddPair('section', IfThen(Row.Section = uusInterface, 'interface', 'implementation'));
          JO.AddPair('line', TJSONNumber.Create(Row.StartLine));
          JArr.AddElement(JO);
        end
        else
        begin
          if Row.Verdict = USES_VERDICT_UNUSED then Writeln(Format('  line %d: %s  -- appears UNUSED (comment out?)', [Row.StartLine, Row.UnitName]))
          else Writeln(Format('  line %d: %s  -- in interface uses, only used by ' + 'implementation -> MOVE down', [Row.StartLine, Row.UnitName]));
        end;
      end; // for

      if IsJson then Writeln(JArr.ToJson)
      else
      begin
        if nMove + nUnused = 0 then Writeln('  No interface->implementation moves or unused units found.')
        else Writeln(Format('-- %d move candidate(s), %d unused candidate(s). ' + 'Candidates only -- verify by compiling before applying.', [nMove, nUnused]));
      end;
    finally
      JArr.Free;
    end; // try
    Result:= 0;
  finally
    Auditor.Free;
  end; // try
end; // begin

// set of error+fatal signatures (code|line|message) from a compile -- used to
// name the error an edit INTRODUCED. An edit is accepted only when its trial
// build exits 0, so a unit that does not compile is not changed.
function ErrorSignatures(const ARes: TCompileCheckResult): TArray<string>;
var
  F  : TCompilerFinding;
  L  : TList<string>   ;
  Sig: string          ;
begin
  L:= TList<string>.Create;
  try
    for F in ARes.Findings do
      if SameText(F.Severity, 'Error') or SameText(F.Severity, 'Fatal') then
      begin
        Sig:= Format('%s|%d|%s', [F.Code, F.LineNo, F.Message]);
        if not L.Contains(Sig) then L.Add(Sig);
      end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

const
  { said when a named entry was moved although lint may call it a dead import (W39-15) }
  NOT_REMOVED_HINT = 'moved, not removed: add --remove-unused to remove an entry the unit does not need at all';

procedure AddUnitFile(AUnits: TDictionary<string, TArray<Int64>>; const AStem: string; AFileId: Int64);
begin
  if AStem = '' then Exit;
  var Files: TArray<Int64>:= nil;
  AUnits.TryGetValue(AStem, Files);
  AUnits.AddOrSetValue(AStem, Files + [AFileId]);
end;

{ Does one of these files have an initialization or finalization section? A `uses` entry gives a name, not a folder, so
  with two units of one name either may be meant: the answer is True when ANY of them has one. A file without symbols
  cannot tell and counts as True: a possible side-effect unit is never removed. }
function AnyFileMayRunCode(const AStore: ISymbolStore; const AFileIds: TArray<Int64>): Boolean;
begin
  for var Fid: Int64 in AFileIds do
  begin
    var Syms: TArray<TSymbol>:= AStore.FindSymbolsByFile(AStore.GetFilePath(Fid));
    if Length(Syms) = 0 then Exit(True);
    for var Sym: TSymbol in Syms do
      if SameText(Sym.Kind.ToText, 'initialization') or SameText(Sym.Kind.ToText, 'finalization') then Exit(True);
  end;
  Result:= False;
end;

// v0.43: drag-lint uses-fix --project <dproj> --db <sqlite> [--remove-unused]
// PROJECT SWEEP (no <unit> target): a fast, index-only DRY-RUN report of every
// proposed uses-clause change across all indexed units -- move interface->impl
// and (with --remove-unused) unused units that have no init/final section. No
// compiling here: this is the report you review before applying per-unit (where
// each edit IS compiler-verified). Filtered to a directory with --in <dir>.
function DoUsesFixSweep(const AArgs: TArgs): Integer;
var
  Store           : ISymbolStore                       ;
  IndexedUnits    : TDictionary<string, TArray<Int64>> ; { by stem: every file of that name }
  NameCache       : TDictionary<string, TArray<string>>;
  RefIntf         : TDictionary<string, Boolean>       ;
  RefImpl         : TDictionary<string, Boolean>       ;
  TotalMove       : Integer                            ;
  TotalUnused     : Integer                            ;
  UnitsWithChanges: Integer                            ;
  RootFilter      : string                             ;

  function UnitStemOf(const APath: string): string;
  begin
    Result:= LowerCase(ChangeFileExt(ExtractFileName( StringReplace(APath, '/', '\', [rfReplaceAll])), ''));
  end;

  function UnitsDefining(const AName: string): TArray<string>;
  var
    Sm: TSymbol; Us: TList<string>; St: string;
  begin
    if NameCache.TryGetValue(AName, Result) then Exit;
    Us:= TList<string>.Create;
    try
      for Sm in Store.FindSymbolsByExactName(AName) do
      begin
        St:= UnitStemOf(Store.GetFilePath(Sm.FileId));
        if (St <> '') and not Us.Contains(St) then Us.Add(St);
      end;
      Result:= Us.ToArray;
    finally Us.Free; end;
    NameCache.AddOrSetValue(AName, Result);
  end;

  function HasInitSection(const AStem: string): Boolean;
  var
    Fids: TArray<Int64>;
  begin
    Result:= (not IndexedUnits.TryGetValue(AStem, Fids)) or AnyFileMayRunCode(Store, Fids);
  end;

var
  Fid        : Int64             ;
  Path       : string            ;
  ThisStem   : string            ;
  uStem      : string            ;
  U          : string            ;
  Lines      : TStringList       ;
  ImplLine   : Integer           ;
  i          : Integer           ;
  Refs       : TArray<TReference>;
  R          : TReference        ;
  UU         : TArray<TUnitUse>  ;
  Uo         : TUnitUse          ;
  HeaderShown: Boolean           ;
begin
  if NoDbResolved(AArgs.DbPath, 'uses-fix-sweep') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;
  RootFilter:= LowerCase(StringReplace(AArgs.InFile, '/', '\', [rfReplaceAll]));
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'uses-fix-sweep', AArgs.DbPath) then Exit(2);

  IndexedUnits:= TDictionary<string, TArray<Int64>>.Create;
  NameCache:= TDictionary<string, TArray<string>>.Create;
  RefIntf:= TDictionary<string, Boolean>.Create;
  RefImpl:= TDictionary<string, Boolean>.Create;
  Lines:= TStringList.Create;
  try
    for Fid in Store.GetUnitFileIds do AddUnitFile(IndexedUnits, UnitStemOf(Store.GetFilePath(Fid)), Fid);

    TotalMove:= 0;
    TotalUnused:= 0;
    UnitsWithChanges:= 0;
    Writeln('Project uses sweep (DRY-RUN, index proposal -- apply per-unit to verify):');
    Writeln(''                                                                         );

    for Fid in Store.GetAllFileIds do
    begin
      Path:= StringReplace(Store.GetFilePath(Fid), '/', '\', [rfReplaceAll]);
      if not SameText(ExtractFileExt(Path), '.pas') then Continue;
      if (RootFilter <> '') and (Pos(RootFilter, LowerCase(Path)) = 0) then Continue;
      ThisStem:= UnitStemOf(Path);

      ImplLine:= MaxInt;
      if TFile.Exists(Path) then
      begin
        try TSourceFile.LoadLines(Lines, Path); except Continue; end;  // dl:ok bare-except@75aa, try-except-swallowed@75aa -- REVIEWED 2026-12-25 LOCK27: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
        for i:= 0 to Lines.Count - 1 do
          if SameText(Trim(Lines[i]), 'implementation') then
          begin
            ImplLine:= i + 1;
            Break;
          end;
      end;

      RefIntf.Clear;
      RefImpl.Clear;
      Refs:= Store.GetReferencesFromFile(Fid);
      for R in Refs do
        for U in UnitsDefining(R.NameText) do
        begin
          if SameText(U, ThisStem) then Continue;
          if R.StartLine < ImplLine then RefIntf.AddOrSetValue(U, True)
          else RefImpl.AddOrSetValue(U, True);
        end;
      var Unseen: THiddenNames:= THiddenNames.OfIndexed(Store, Fid);
      for var Hidden: THiddenName in Unseen.Names + Unseen.LeftOut do
        for U in UnitsDefining(Hidden.Name) do
          if Hidden.Line < ImplLine then RefIntf.AddOrSetValue(U, True)
          else RefImpl.AddOrSetValue(U, True);

      HeaderShown:= False;
      UU:= Store.GetUnitUsesForFile(Fid);
      for Uo in UU do
      begin
        uStem:= LowerCase(Uo.UnitName);
        if not IndexedUnits.ContainsKey(uStem) then Continue;
        if SameText(uStem, ThisStem) then Continue;

        var Verdict: string:= '';
        if (Uo.Section = uusInterface) and (not RefIntf.ContainsKey(uStem)) and (RefImpl.ContainsKey(uStem)) then
        begin
          Verdict:= 'MOVE   ' + Uo.UnitName + ' -> implementation';
          Inc(TotalMove);
        end
        else if AArgs.RemoveUnused and (not RefIntf.ContainsKey(uStem)) and (not RefImpl.ContainsKey(uStem)) then
        begin
          if HasInitSection(uStem) then Continue; { side-effect unit, leave it }
          Verdict:= 'UNUSED ' + Uo.UnitName + ' (comment out)';
          Inc(TotalUnused);
        end;
        if Verdict = '' then Continue;

        if not HeaderShown then
        begin
          Writeln(Format('%s  (%s)', [ExtractFileName(Path), Path]));
          HeaderShown:= True;
          Inc(UnitsWithChanges);
        end;
        Writeln(Format('    line %4d: %s', [Uo.StartLine, Verdict]));
      end; // for
    end; // for

    Writeln('');
    Writeln(Format('== %d unit(s) with proposals: %d move(s), %d unused candidate(s). ==', [UnitsWithChanges, TotalMove, TotalUnused]));
    Writeln('Apply per unit (verified): drag-lint uses-fix <unit.pas> --project <dproj> --apply [--remove-unused]');
    Result:= 0;
  finally
    IndexedUnits.Free;
    NameCache.Free;
    RefIntf.Free;
    RefImpl.Free;
    Lines.Free;
  end; // try
end; // begin

// v0.43: drag-lint uses-fix <unit.pas> --project <dproj> --db <sqlite>
//        [--platform win32|win64] [--apply] [--remove-unused]
// Compiler-VERIFIED uses-clause cleanup for one unit:
//   * move: an interface-uses unit only referenced from the implementation is
//           moved down to the implementation uses (breaks interface cycles).
//   * remove (only with --remove-unused): a never-referenced unit is commented
//           out -- but ONLY if it has no initialization/finalization section
//           (those are side-effect/registration units; removing them compiles
//           clean but breaks runtime, which the compiler cannot see).
// Every edit is applied to a shadow + compiled; it is kept ONLY if it adds no
// new compiler error vs the baseline. Default is dry-run (prints a diff);
// --apply writes the file after a .bak backup.
//
// v1.10.2: --format json and --only <unit,...>, which exist together for one
// reason: an IDE cannot offer a REVIEWED fix without both. It needs a machine
// -readable list of candidates to put checkboxes against, and it needs a way to
// say "apply these three". Given only --apply, a fix button is all-or-nothing
// over changes the user has not seen individually, which is why the plugin has
// always exposed this verb as a report and nothing else.
type
  { One candidate the walk considered. NOT "one edit that will be made" -- the
    difference is the point. A candidate that failed compiler verification, or
    that the caller did not select, still appears here with a status and a
    reason, because a tab that silently omits them makes the user wonder why the
    unit they expected is missing and gives them nothing to act on. }
  TUsesFixItem = record
    UnitName: string ;
    Kind    : string ; { 'move' | 'remove' }
    Line    : Integer;
    { 'verified'   -- the edit compiled clean and is in the write set
      'skipped'    -- considered and rejected; Reason says why
      'deselected' -- excluded by --only, so never even compiled }
    Status  : string ;
    Reason  : string ;
  end;

function DoUsesFix(const AArgs: TArgs): Integer;
var
  Store       : ISymbolStore                       ;
  FileId      : Int64                              ;
  ThisStem    : string                             ;
  SrcPath     : string                             ;
  Plat        : string                             ;
  Proj        : string                             ;
  Orig        : TStringList                        ;
  Work        : TStringList                        ;
  UU          : TArray<TUnitUse>                   ;
  Refs        : TArray<TReference>                 ;
  RefIntf     : TDictionary<string, Boolean>       ;
  RefImpl     : TDictionary<string, Boolean>       ;
  IndexedUnits: TDictionary<string, TArray<Int64>> ; { by stem: every file of that name }
  NameCache   : TDictionary<string, TArray<string>>;
  ImplLine    : Integer                            ;
  i           : Integer                            ;
  Baseline    : TArray<string>                     ;
  nMove       : Integer                            ;
  nRemove     : Integer                            ;
  nSkip       : Integer                            ;
  SkippedInc  : TList<TUnitUse>                     ; { N-06: include rows, reported never edited }
  Items       : TList<TUsesFixItem>                ;
  WantJson    : Boolean                            ;
  LibStore    : ISymbolStore                       ; { forced candidates only; opened on first need }
  LibTried    : Boolean                            ;
  Hidden      : THiddenNames                       ; { names in IF directives and include files }
  Why1        : string                             ; { v156 USESFIX: TryEdit's reason for the entry in hand }
  SrcText     : string                             ; { the unit as found }
  SrcFmt      : TTextFileFormat                    ; { its encoding and BOM }

  { ALines as the bytes of this unit: its encoding, BOM, per-line line ends and last line end as found }
  function EncodedLines(ALines: TStrings): TBytes;
  begin
    Result:= SrcFmt.Encode(JoinKeepingLineBreaks(ALines, SrcText), SrcPath);
  end;

  function UnitStemOf(const APath: string): string;
  begin
    Result:= LowerCase(ChangeFileExt(ExtractFileName( StringReplace(APath, '/', '\', [rfReplaceAll])), ''));
  end;

  function UnitsDefining(const AName: string): TArray<string>;
  var
    Sm: TSymbol; Us: TList<string>; St: string;
  begin
    if NameCache.TryGetValue(AName, Result) then Exit;
    Us:= TList<string>.Create;
    try
      for Sm in Store.FindSymbolsByExactName(AName) do
      begin
        St:= UnitStemOf(Store.GetFilePath(Sm.FileId));
        if (St <> '') and not Us.Contains(St) then Us.Add(St);
      end;
      Result:= Us.ToArray;
    finally Us.Free; end;
    NameCache.AddOrSetValue(AName, Result);
  end;

{ does unit U (by stem) have an initialization/finalization section? if we
    cannot tell, assume YES (never auto-remove a possible side-effect unit). }
  function HasInitSection(const AStem: string): Boolean;
  var
    Fids: TArray<Int64>;
  begin
    Result:= (not IndexedUnits.TryGetValue(AStem, Fids)) or AnyFileMayRunCode(Store, Fids);
  end;

{ v156 USESFIX: the entry shapes CommentEntry's one-unit-per-line test cannot take -- the LAST
    entry of a clause (`Unit;`) and an entry that shares its line with `uses` or with other
    entries (`uses A, Unit;`). Before this, both were refused BEFORE any compile and reported as
    "did not verify", so a sole `uses AppMain;` could never move. The unit is taken out of the
    line as a whole token with one adjoining comma; a clause left without entries is commented
    out with its `uses`. Returns False, Work untouched, when the line carries a comment, a
    directive or a quoted path (no safe token edit), or the unit is not a whole token on it. }
  function RemoveSharedEntry(AEntryLine: Integer; const AUnitName: string): Boolean;
  const
    MARK_OPEN = '   { drag-lint:';
    MARK_FMT  = '   { drag-lint: moved/removed %s }';
    MARK_LINE = '   { drag-lint: moved/removed }';
    COMMENT_OPENERS: array[0..3] of string = ('{', '//', '(*', '''');
  var
    Head: string ;
    Tail: string ;
    P   : Integer;
    E   : Integer;
    Pre : string ;
    Post: string ;

    function IsNamePart(const AText: string; AIndex: Integer): Boolean;
    begin
      Result:= InRange(AIndex, 1, Length(AText)) and CharInSet(AText[AIndex], ['a'..'z', '0'..'9', '_', '.']);
    end;

    function HasComment(const AText: string): Boolean;
    begin
      Result:= False;
      for var Opener in COMMENT_OPENERS do
        if AText.Contains(Opener) then Exit(True);
    end;

    { comment a whole line out, keeping its indentation }
    procedure CommentLine(ALine: Integer);
    var
      Q: Integer;
    begin
      Q:= 1;
      while (Q <= Length(Work[ALine])) and (Work[ALine][Q] = ' ') do Inc(Q);
      Work[ALine]:= Copy(Work[ALine], 1, Q - 1) + '// ' + Copy(Work[ALine], Q, MaxInt) + MARK_LINE;
    end;

    { the unit as a WHOLE token of AText: AFirst = its first char, AAfter = the char after it }
    function FindToken(const AText: string; out AFirst, AAfter: Integer): Boolean;
    var
      LowText: string ;
      Tok    : string ;
      From   : Integer;
    begin
      LowText:= LowerCase(AText);
      Tok:= LowerCase(AUnitName);
      From:= 1;
      repeat
        AFirst:= PosEx(Tok, LowText, From);
        AAfter:= AFirst + Length(Tok);
        From:= AFirst + 1;
      until (AFirst = 0) or ((not IsNamePart(LowText, AFirst - 1)) and (not IsNamePart(LowText, AAfter)));
      Result:= AFirst > 0;
    end;

    { `Unit;` on its own line: the clause's `;` moves up to the entry before it, or the
      clause goes altogether when this was its only entry. }
    function CloseClauseAbove: Boolean;
    var
      J    : Integer;
      Prev : string ;
      PrevT: string ;
    begin
      J:= AEntryLine - 1;
      while (J >= 0) and (Trim(Work[J]) = '') do Dec(J);
      if (J < 0) or HasComment(Work[J]) then Exit(False);
      Prev:= Work[J];
      PrevT:= Trim(Prev);
      Result:= True;
      if SameText(PrevT, 'uses') then CommentLine(J)
      else if PrevT.EndsWith(',') then Work[J]:= Copy(Prev, 1, LastDelimiter(',', Prev) - 1) + ';'
      else if IsNamePart(LowerCase(PrevT), Length(PrevT)) then Work[J]:= TrimRight(Prev) + ';' { leading-comma list }
      else Result:= False;
      if Result then CommentLine(AEntryLine);
    end;

  begin
    Result:= False;
    if not InRange(AEntryLine, 0, Work.Count - 1) then Exit;
    { an earlier edit of this run may have marked the line already: the marker is ours, not a comment to fear }
    Head:= Work[AEntryLine];
    Tail:= '';
    P:= Pos(MARK_OPEN, Head);
    if P > 0 then
    begin
      Tail:= Copy(Head, P, MaxInt);
      Head:= Copy(Head, 1, P - 1);
    end;
    { no token on the line = the index line is stale, or the clause is written another way }
    if HasComment(Head) or not FindToken(Head, P, E) then Exit;

    Pre := TrimRight(Copy(Head, 1, P - 1));
    Post:= TrimLeft(Copy(Head, E, MaxInt));
    Tail:= Tail + Format(MARK_FMT, [AUnitName]);

    if Post.StartsWith(',') then { first or middle entry: the unit and the comma after it go }
    begin
      Work[AEntryLine]:= Copy(Head, 1, P - 1) + TrimLeft(Post.Substring(1)) + Tail;
      Result:= True;
    end
    else if (Post <> '') and not Post.StartsWith(';') then Result:= False
    else if Pre.EndsWith(',') then { last entry of a shared line: the comma before it goes, `;` stays }
    begin
      Work[AEntryLine]:= TrimRight(Copy(Pre, 1, Length(Pre) - 1)) + Post + Tail;
      Result:= True;
    end
    else if Post = '' then Result:= False { a bare `Unit` line is CommentEntry's own shape }
    else if SameText(Trim(Pre), 'uses') then { `uses Unit;` -- the whole clause is this line }
    begin
      CommentLine(AEntryLine);
      Result:= True;
    end
    else if Trim(Pre) = '' then Result:= CloseClauseAbove;
  end; // function

{ comment out the unit on AEntryLine and repair a dangling comma so the list
    stays valid. Returns False if the line isn't a clean single-unit entry and
    RemoveSharedEntry cannot take the unit out of it either. }
  function CommentEntry(AEntryLine: Integer; const AUnitName: string): Boolean;
  var
    raw : string ;
    Body: string ;
    P   : Integer;
  begin
    Result:= False;
    if (AEntryLine < 0) or (AEntryLine >= Work.Count) then Exit;
    raw:= Work[AEntryLine];
    Body:= Trim(raw);
    { strip a leading/trailing comma to test that the line holds ONLY this unit }
    var Core:= Body;
    if Core.StartsWith(',') then Core:= Trim(Core.Substring(1));
    if Core.EndsWith(',') then Core:= Trim(Core.Substring(0, Core.Length - 1));
    if not SameText(Core, AUnitName) then Exit(RemoveSharedEntry(AEntryLine, AUnitName)); { not a clean one-per-line entry }

    var hadTrailingComma:= Body.EndsWith  (',');
    var hadLeadingComma := Body.StartsWith(',');

    { comment the line, preserving indentation }
    P:= 1;
    while (P <= Length(raw)) and (raw[P] = ' ') do Inc(P);
    Work[AEntryLine]:= Copy(raw, 1, P - 1) + '// ' + Copy(raw, P, MaxInt) + '   { drag-lint: moved/removed }';

    { repair commas: if this entry had NO trailing comma (it was the last), the
      previous real entry's trailing comma now dangles before ';' -> strip it.
      If it had NO leading comma (it was the first) in a leading-comma list, the
      next entry's leading comma now dangles after 'uses' -> strip it. }
    if not hadTrailingComma then
    begin
      var J:= AEntryLine - 1;
      while (J >= 0) and (Trim(Work[J]) = '') do Dec(J);
      if (J >= 0) then
      begin
        var sj:= Work[J];
        if Trim(sj).EndsWith(',') then
        begin
          var Q:= Length(sj);
          while (Q > 0) and (sj[Q] <> ',') do Dec(Q);
          if Q > 0 then
          begin
            Delete(sj, Q, 1);
            Work[J]:= sj;
          end;
        end;
      end;
    end;
    if not hadLeadingComma then
    begin
      var J:= AEntryLine + 1;
      while (J < Work.Count) and (Trim(Work[J]) = '') do Inc(J);
      if (J < Work.Count) then
      begin
        var sj:= Work[J];
        if Trim(sj).StartsWith(',') then
        begin
          var Q:= Pos(',', sj);
          if Q > 0 then
          begin
            Delete(sj, Q, 1);
            Work[J]:= sj;
          end;
        end;
      end;
    end;
    Result:= True;
  end; // function

{ add AUnitName to the implementation uses as the FIRST entry. Inserting at
    the front with a trailing comma is valid for BOTH leading-comma and
    trailing-comma list styles (the original first entry never has a leading
    comma). Creates the block right after `implementation` if none exists. }
  procedure AddToImplUses(const AUnitName: string);
  var
    K       : Integer;
    usesLine: Integer;
    P       : Integer;
    T       : string ;
  begin
    usesLine:= -1;
    for K:= ImplLine - 1 to Work.Count - 1 do
    begin
      T:= LowerCase(Trim(Work[K]));
      if (T = 'uses') or T.StartsWith('uses ') then
      begin
        usesLine:= K;
        Break;
      end;
    end;

    if usesLine < 0 then
    begin
      for K:= 0 to Work.Count - 1 do
        if SameText(Trim(Work[K]), 'implementation') then
        begin
          Work.Insert(K + 1, 'uses');
          Work.Insert(K + 2, '  ' + AUnitName + ';   { drag-lint: moved here }');
          Break;
        end;
      Exit;
    end;

    if SameText(Trim(Work[usesLine]), 'uses') then { 'uses' on its own line -> new entry on the next line }
      Work.Insert(usesLine + 1, '  ' + AUnitName + ',   { drag-lint: moved here }')
    else
    begin
      { 'uses Foo, Bar;' inline -> inject right after the keyword }
      var S:= Work[usesLine];
      P:= Pos('uses', LowerCase(S));
      System.Insert(' ' + AUnitName + ',', S, P + 4);
      Work[usesLine]:= S;
    end;
  end; // procedure

{ try one edit on a fresh copy, compile it, accept into Work only if it adds
    no new error vs the baseline. AKind: 'move' | 'remove'. AWhy says which half
    refused it (v156 USESFIX): the entry SHAPE, before any compile, or the VERIFY,
    with the compiler message that decided it; empty when the edit was accepted. }
  { Why no trial build can answer for the unit: an IF directive names something of it, or an include file was not found; '' = it
    can. The library is open only when the caller named the unit. }
  function AskedForInDirective(const AUnitName: string): string;
  begin
    Result:= Hidden.UnreadIn(1, MaxInt);
    if Result <> '' then Exit(Format('include file %s was not found, and it can name something of the unit', [Result]));
    if LibStore = nil then Exit;
    for var One: THiddenName in Hidden.Names do
      for var S: TSymbol in LibStore.FindSymbolsByExactName(One.Name) do
        if SameText(UnitStemOf(LibStore.GetFilePath(S.FileId)), AUnitName) then
          Exit(Format('line %d asks for %s in a directive or an include file, and the compiler is silent when it is gone', [One.Line, One.Name]));
    for var One: THiddenName in Hidden.LeftOut do
      for var S: TSymbol in LibStore.FindSymbolsByExactName(One.Name) do
        if SameText(UnitStemOf(LibStore.GetFilePath(S.FileId)), AUnitName) then
          Exit(Format('line %d uses %s in a branch this build leaves out, and the trial build cannot see it', [One.Line, One.Name]));
  end;

  function TryEdit(const AUnitName: string; AEntryLine: Integer; const AKind: string; out AWhy: string): Boolean;
  const
    USESFIX_GUID_CHARS = 8; { hex chars of the GUID kept in the per-edit shadow dir name }
  var
    Trial    : TStringList        ;
    ShadowDir: string             ;
    Res      : TCompileCheckResult;
    AfterSig : TArray<string>     ;
    sg       : string             ;
    NewErr   : Boolean            ;
  begin
    Result:= False;
    AWhy:= AskedForInDirective(AUnitName);
    if AWhy <> '' then Exit;
    Trial:= TStringList.Create;
    try
      Trial.Assign(Work);
      { editing helpers operate on Work, so swap temporarily }
      var Saved:= Work;
      Work:= Trial;
      try
        if not CommentEntry(AEntryLine, AUnitName) then
        begin
          AWhy:= Format('not a clean entry: line %d carries a comment or is not a plain uses entry -- nothing was compiled', [AEntryLine + 1]);
          Exit;
        end;
        if AKind = 'move' then AddToImplUses(AUnitName);
      finally
        Work:= Saved;
      end;

      { 1.52.1 SMALLS: a per-process, per-edit shadow dir (pid + guid), removed after the compile --
        the old fixed %TEMP%\draglint_usesfix made two concurrent uses-fix runs overwrite each other's
        copy of the unit (EFCreateError / a verdict on the other run's text). }
      ShadowDir:= TPath.Combine(TPath.GetTempPath, Format('draglint_usesfix_%d_%s', [GetCurrentProcessId, Copy(TGUID.NewGuid.ToString, 2, USESFIX_GUID_CHARS)]));
      CreateFolderIfMissing(ShadowDir);
      try
        TFile.WriteAllBytes(TPath.Combine(ShadowDir, ExtractFileName(SrcPath)), EncodedLines(Trial));
        Res:= CompileUnitInContext(SrcPath, Proj, Plat, ShadowDir);
      finally
        try
          TDirectory.Delete(ShadowDir, True);
        except
          on E: Exception do { best-effort scratch cleanup: a locked file must not change the verdict, but is told }
            Writeln(ErrOutput, 'NOTE: uses-fix: could not remove ', ShadowDir, ': ', E.Message);
        end;
      end;



      AfterSig:= ErrorSignatures(Res);

      NewErr:= False;
      for sg in AfterSig do
      begin
        var Found:= False;
        var B: string;
        for B in Baseline do if B = sg then
        begin
          Found:= True;
          Break;
        end;
        if not Found then
        begin
          NewErr:= True;
          AWhy:= Format('%s did not verify: new compile error %s', [AKind, sg]);
          Break;
        end;
      end;

      { FAIL CLOSED (2.12): a trial build that failed proves nothing about the edit, also when each of its errors was there
        before. dcc stops at a Fatal, an error elsewhere hides those that follow, and a message can be lost on the way here;
        "no new error" was then taken for "it compiles". Only exit code 0 accepts an edit. }
      if (not NewErr) and (Res.ExitCode <> 0) then
      begin
        var Said: string:= Format('exit code %d', [Res.ExitCode]);
        for var Ft: TCompilerFinding in Res.Findings do
          if SameText(Ft.Severity, 'Error') then
          begin
            Said:= Ft.Code + ' ' + Ft.Message;
            if Ft.Code.StartsWith('F', True) then Break; { the Fatal says what stopped the compiler }
          end;
        AWhy:= Format('%s did not verify: the unit does not compile, with or without the change, so nothing can be proved -- %s', [AKind, Said]);
        Exit; { Result stays False -> skipped }
      end;

      if not NewErr then
      begin
        Work.Assign(Trial); { accept }
        Result:= True;
      end;
    finally
      Trial.Free;
    end; // try
  end; // function

  procedure PrintDiff;
  var
    K: Integer;
  begin
    { show only the lines we touched (they carry a drag-lint marker) + 1 line of
      context, so an inserted line doesn't make every following line look changed }
    Writeln('--- ', SrcPath, ' (proposed uses-clause changes) ---');
    for K:= 0 to Work.Count - 1 do
      if Pos('{ drag-lint:', Work[K]) > 0 then
      begin
        if (K > 0) and (Pos('{ drag-lint:', Work[K - 1]) = 0) then Writeln(Format('  %4d: %s', [K, Work[K - 1]]));
        Writeln(Format('  %4d: %s', [K + 1, Work[K]]));
      end;
  end;

  { --only: is this candidate in the caller's selection? No selection means
    everything, so the flag's absence cannot change behaviour. }
  function Selected(const AUnitName: string): Boolean;
  begin
    if Length(AArgs.OnlySections) = 0 then Exit(True);
    for var Sel in AArgs.OnlySections do
      if SameText(AUnitName, Sel) then Exit(True);
    Result:= False;
  end;

  procedure AddItem(const AUnitName, AKind: string; ALine: Integer;
                    const AStatus, AReason: string);
  var
    It: TUsesFixItem;
  begin
    It.UnitName:= AUnitName;
    It.Kind    := AKind    ;
    It.Line    := ALine    ;
    It.Status  := AStatus  ;
    It.Reason  := AReason  ;
    Items.Add(It);
  end;

  { Has the index-driven pass already reported this unit? }
  function ItemListed(const AUnitName: string): Boolean;
  begin
    for var It in Items do
      if SameText(It.UnitName, AUnitName) then Exit(True);
    Result:= False;
  end;

  { Does a FORCED candidate have an initialization/finalization section?
    Returns False when no store can say -- the caller then leaves the unit
    alone. A project unit is asked of the project store (HasInitSection, which
    already answers True when unsure); anything else of the library store:
    --library-db, else the platform library the manifest resolves -- the same
    store unused-unit-in-uses asks, so the fix and the finding agree. }
  function ForcedInitKnown(const AUnitName: string; out AHasInit: Boolean): Boolean;
  var
    Why: string;
    Us : TSymbol;
    Ch : TSymbol;
  begin
    AHasInit:= True;
    if IndexedUnits.ContainsKey(LowerCase(AUnitName)) then
    begin
      AHasInit:= HasInitSection(LowerCase(AUnitName));
      Exit(True);
    end;
    if not LibTried then
    begin
      LibTried:= True;
      LibStore:= OpenLibraryStoreIfCurrent(LintLibraryDb(AArgs), Why);
      if (LibStore = nil) and (Why <> '') then Writeln(ErrOutput, 'uses-fix: ', Why);
    end;
    Result:= False;
    if LibStore = nil then Exit;
    for Us in LibStore.FindSymbolsByExactName(AUnitName) do
    begin
      if Us.Kind <> skUnit then Continue;
      AHasInit:= False;
      for Ch in LibStore.FindAllChildSymbols(Us.Id) do
        if (Ch.Kind = skInitialization) or (Ch.Kind = skFinalization) then
        begin
          AHasInit:= True;
          Break;
        end;
      Exit(True);
    end;
  end;

  { The whole report as one object. Emitted from the SAME item list the text
    path prints and --apply writes from, so the three cannot disagree about what
    was considered. }
  function ItemsToJson: string;
  var
    JRoot: TJSONObject;
    JArr : TJSONArray ;
    JCnt : TJSONObject;
    JSel : TJSONArray ;
  begin
    JRoot:= TJSONObject.Create;
    try
      JRoot.AddPair('schema'  , 'uses-fix/1');
      JRoot.AddPair('unit'    , SrcPath     );
      JRoot.AddPair('project' , Proj        );
      JRoot.AddPair('platform', Plat        );
      { THE OUTCOME, NOT THE FLAG. `--apply` on a unit with nothing to change
        writes no file and no .bak, so reporting the flag verbatim told the
        caller its unit had been rewritten when it had not -- and offered a
        revert for a backup that does not exist. }
      var DidWrite: Boolean:= AArgs.Apply and ((nMove + nRemove) > 0);
      JRoot.AddPair('applied' , TJSONBool.Create(DidWrite));
      JRoot.AddPair('removeUnused', TJSONBool.Create(AArgs.RemoveUnused));
      { N-06: entries inside an include -- never candidates, always listed. }
      var JInc: TJSONArray:= TJSONArray.Create;
      for var SI in SkippedInc do
      begin
        var JO: TJSONObject:= TJSONObject.Create;
        JO.AddPair('unit'        , SI.UnitName);
        JO.AddPair('include'     , SI.OriginPath);
        JO.AddPair('include_line', TJSONNumber.Create(SI.StartLine));
        JO.AddPair('host_line'   , TJSONNumber.Create(SI.IncludeLine));
        JO.AddPair('reason'      , IncludeUsesRefusal('uses-fix', SI, SrcPath));
        JInc.AddElement(JO);
      end;
      JRoot.AddPair('skipped_include', JInc);
      JRoot.AddPair('skipped_include_count', TJSONNumber.Create(SkippedInc.Count));
      { The single most important thing this verb has to say, and the JSON path
        was the ONLY caller that never saw it -- exactly backwards, since it is
        the one putting a button in front of a human. }
      if DidWrite then
      begin
        JRoot.AddPair('backup', NewestBackup(SrcPath));
        JRoot.AddPair('warning',
          'The per-unit verify is BEST-EFFORT, not a faithful full-build check: ' +
          'dcc can reuse a stale .dcu or abort on an RTL dependency, masking a ' +
          'real error. Do a full project build to confirm; revert from the ' +
          'backup if it fails.');
      end;

      if Length(AArgs.OnlySections) > 0 then
      begin
        JSel:= TJSONArray.Create;
        for var Sel in AArgs.OnlySections do JSel.Add(Sel);
        JRoot.AddPair('selection', JSel);

        { Names the caller asked for that matched no candidate. Reported rather
          than dropped: a typo is otherwise indistinguishable from a unit that
          simply needed no change. }
        var JUn: TJSONArray:= TJSONArray.Create;
        for var Sel in AArgs.OnlySections do
        begin
          var Seen: Boolean:= False;
          for var It in Items do
            if SameText(It.UnitName, Sel) then
            begin
              Seen:= True;
              Break;
            end;
          if not Seen then JUn.Add(Sel);
        end;
        JRoot.AddPair('unmatched', JUn);
      end;

      JArr:= TJSONArray.Create;
      for var It in Items do
      begin
        var JIt: TJSONObject:= TJSONObject.Create;
        JIt.AddPair('unit'  , It.UnitName);
        JIt.AddPair('kind'  , It.Kind    );
        JIt.AddPair('line'  , TJSONNumber.Create(It.Line));
        JIt.AddPair('status', It.Status  );
        JIt.AddPair('reason', It.Reason  );
        JArr.AddElement(JIt);
      end;
      JRoot.AddPair('items', JArr);

      JCnt:= TJSONObject.Create;
      JCnt.AddPair('move'  , TJSONNumber.Create(nMove  ));
      JCnt.AddPair('remove', TJSONNumber.Create(nRemove));
      JCnt.AddPair('skip'  , TJSONNumber.Create(nSkip  ));
      { Counted so `counts` sums to items.length and a caller can render
        "3 of 7 selected" without walking the array. Without it the object was
        asymmetric with the status set its own items use. }
      var nDeselected: Integer:= 0;
      for var It in Items do
        if SameText(It.Status, 'deselected') then Inc(nDeselected);
      JCnt.AddPair('deselected', TJSONNumber.Create(nDeselected));
      JRoot.AddPair('counts', JCnt);

      Result:= JsonDocText(JRoot);
    finally
      JRoot.Free;
    end;
  end;

var
  Uo          : TUnitUse      ;
  uStem       : string        ;
  R           : TReference    ;
  UnitsForName: TArray<string>;
  U           : string        ;
begin
  { no <unit> target -> project-wide dry-run report (fast, index-only) }
  if AArgs.Target = '' then
  begin
    { THE SWEEP FORM HONOURS NEITHER NEW FLAG, so it says so rather than
      swallowing them. A flag listed in --help for a verb, silently doing
      nothing on one of that verb's two forms, is the exact shape of defect this
      repo keeps finding: the run looks like an answer.
      The sweep is a project-wide REPORT with no per-unit write, so --only has
      nothing to select and there is no apply for it to narrow; the tab consumes
      the per-unit form. Naming the limitation is enough -- inventing a second
      JSON shape here would be scope nobody asked for. }
    if Length(AArgs.OnlySections) > 0 then
      Writeln(ErrOutput, 'note: --only applies to `uses-fix <unit.pas>`, not to the sweep form -- ignored.');
    if SameText(AArgs.Format, 'json') then
      Writeln(ErrOutput, 'note: --format json applies to `uses-fix <unit.pas>`, not to the sweep form -- text follows.');
    Exit(DoUsesFixSweep(AArgs));
  end;

  if AArgs.ProjectPath = '' then
  begin
    Writeln('Usage: drag-lint uses-fix <unit.pas> --project <dproj> --db <sqlite> ' + '[--platform win32|win64] [--apply] [--remove-unused] [--only <unit,...>] [--format json|text]');
    Writeln('   or: drag-lint uses-fix --project <dproj> --db <sqlite> [--in <dir>] [--remove-unused]   (sweep report)');
    Exit   (2                                                                                                          );
  end;
  if NoDbResolved(AArgs.DbPath, 'uses-fix') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;
  Proj:= AArgs.ProjectPath;
  Plat:= AArgs.CheckPlatform;
  WantJson:= SameText(AArgs.Format, 'json');
  LibTried:= False;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'uses-fix', AArgs.DbPath) then Exit(2);

  RefIntf     := TDictionary<string, Boolean>.Create;
  RefImpl     := TDictionary<string, Boolean>.Create;
  IndexedUnits:= TDictionary<string, TArray<Int64>>.Create;
  NameCache:= TDictionary<string, TArray<string>>.Create;
  Orig:= TStringList.Create;
  Work:= TStringList.Create;
  Items:= TList<TUsesFixItem>.Create;
  SkippedInc:= TList<TUnitUse>.Create; { N-06 }
  try
    for var Fid2 in Store.GetUnitFileIds do AddUnitFile(IndexedUnits, UnitStemOf(Store.GetFilePath(Fid2)), Fid2);
    { 2.9 WRITEPATH29: the file is the one the caller named, never "some indexed unit of that name". The path comes back
      with backslashes only: a mixed one ('C:/x\y.pas') breaks ExtractFileName -> wrong shadow filename -> the verify
      would compile the REAL file instead of the edit (a false pass). }
    var Target: TWriteTarget:= ResolveWriteTarget(Store, AArgs.Target);
    if Target.Error <> '' then
    begin
      Writeln(Target.Error);
      Exit(2);
    end;
    FileId  := Target.FileId;
    SrcPath := Target.Path;
    ThisStem:= UnitStemOf(SrcPath);
    SrcFmt:= TTextFileFormat.ReadFile(SrcPath, SrcText);
    SplitKeepingLineBreaks(SrcText, Orig);
    Work.Assign      (Orig   );

    { implementation line + outgoing-ref sections (uses-audit logic) }
    ImplLine:= MaxInt;
    for i:= 0 to Orig.Count - 1 do
      if SameText(Trim(Orig[i]), 'implementation') then
      begin
        ImplLine:= i + 1;
        Break;
      end;

    Refs:= Store.GetReferencesFromFile(FileId);
    for R in Refs do
    begin
      UnitsForName:= UnitsDefining(R.NameText);
      for U in UnitsForName do
      begin
        if SameText(U, ThisStem) then Continue;
        if R.StartLine < ImplLine then RefIntf.AddOrSetValue(U, True)
        else RefImpl.AddOrSetValue(U, True);
      end;
    end;
    { 2.11: the compiler is silent when a name in an IF directive goes, so no trial build shows that the unit is needed }
    Hidden:= THiddenNames.OfIndexed(Store, FileId);
    for var One: THiddenName in Hidden.Names + Hidden.LeftOut do
      for U in UnitsDefining(One.Name) do
        if One.Line < ImplLine then RefIntf.AddOrSetValue(U, True)
        else RefImpl.AddOrSetValue(U, True);

    { baseline compile: tells an error the edit made from one that was there before }
    Baseline:= ErrorSignatures(CompileUnitInContext(SrcPath, Proj, Plat, ''));

    nMove:= 0;
    nRemove:= 0;
    nSkip:= 0;
    UU:= Store.GetUnitUsesForFile(FileId);
    for Uo in UU do
    begin
      uStem:= LowerCase(Uo.UnitName);
      if SameText(uStem, ThisStem) then Continue;
      { N-06: an entry inside an include is never edited (the .inc may be
        shared, and its coordinates are not this file's) -- reported, skipped. }
      if Uo.FromInclude then
      begin
        SkippedInc.Add(Uo);
        if not WantJson then
          Writeln(Format('  skipped: %s -- used from include %s:%d ({$I} at %s:%d); uses-fix edits only the unit''s own uses clause.',
            [Uo.UnitName, ExtractFileName(Uo.OriginPath), Uo.StartLine, ExtractFileName(SrcPath), Uo.IncludeLine]));
        Continue;
      end;
      if not IndexedUnits.ContainsKey(uStem) then Continue;

      { CANDIDACY IS DECIDED FROM THE INDEX; ONLY VERIFICATION COMPILES.
        That split is what lets --only skip the expensive half without changing
        the answer: a deselected unit is still REPORTED as a candidate (so the
        IDE can show it unticked), it simply never reaches TryEdit. }

      { MOVE: interface entry, not referenced from the interface section }
      if (Uo.Section = uusInterface) and (not RefIntf.ContainsKey(uStem)) and (RefImpl.ContainsKey(uStem)) then
      begin
        if not Selected(Uo.UnitName) then
        begin
          AddItem(Uo.UnitName, 'move', Uo.StartLine, 'deselected', 'not in --only');
          if not WantJson then Writeln(Format('  -      %s  (deselected by --only)', [Uo.UnitName]));
        end
        else if TryEdit(Uo.UnitName, Uo.StartLine - 1, 'move', Why1) then
        begin
          Inc(nMove);
          AddItem(Uo.UnitName, 'move', Uo.StartLine, 'verified', '');
          if not WantJson then Writeln(Format('  MOVED  %s  interface -> implementation (line %d)', [Uo.UnitName, Uo.StartLine]));
        end
        else
        begin
          Inc(nSkip);
          AddItem(Uo.UnitName, 'move', Uo.StartLine, 'skipped', Why1);
          if not WantJson then Writeln(Format('  skip   %s  (%s)', [Uo.UnitName, Why1]));
        end;
      end
      { REMOVE: never referenced, only with --remove-unused, and only if it has
        no init/final section (side-effect units stay) }
      else if AArgs.RemoveUnused and (not RefIntf.ContainsKey(uStem)) and (not RefImpl.ContainsKey(uStem)) then
      begin
        if HasInitSection(uStem) then
        begin
          Inc(nSkip);
          AddItem(Uo.UnitName, 'remove', Uo.StartLine, 'skipped',
                  'unreferenced but has init/final -- possible side-effect unit, NOT removed');
          if not WantJson then Writeln(Format('  skip   %s  (unreferenced but has init/final -- ' + 'possible side-effect unit, NOT removed)', [Uo.UnitName]));
        end
        else if not Selected(Uo.UnitName) then
        begin
          AddItem(Uo.UnitName, 'remove', Uo.StartLine, 'deselected', 'not in --only');
          if not WantJson then Writeln(Format('  -      %s  (deselected by --only)', [Uo.UnitName]));
        end
        else if TryEdit(Uo.UnitName, Uo.StartLine - 1, 'remove', Why1) then
        begin
          Inc(nRemove);
          AddItem(Uo.UnitName, 'remove', Uo.StartLine, 'verified', '');
          if not WantJson then Writeln(Format('  REMOVE %s  commented out (line %d)', [Uo.UnitName, Uo.StartLine]));
        end
        else
        begin
          Inc(nSkip);
          AddItem(Uo.UnitName, 'remove', Uo.StartLine, 'skipped', Why1);
          if not WantJson then Writeln(Format('  skip   %s  (%s)', [Uo.UnitName, Why1]));
        end;
      end; // if
    end; // for

    { FORCED CANDIDATES (2026-10-13). The pass above decides candidacy from the
      PROJECT index, and a library unit -- RTL, VCL, DevExpress -- is never a
      file in it, so `lint` reported 21 unused-unit-in-uses findings on ORM3's
      BASICS.PAS while this verb offered one, and the IDE's per-finding
      "Fix it" (which passes --only <Unit>) came back `unmatched` for nearly
      every row. A unit the caller NAMED that is in this file's uses clause but
      got no candidate above is decided by compiling instead:
        no init/final section -> REMOVE (needs --remove-unused), else MOVE
                                 when it is an interface entry;
        HAS one               -> MOVE only: moving keeps the section running,
                                 removing could build clean and fail at runtime;
        cannot tell           -> skipped, never touched.
      Every edit still goes through TryEdit, so nothing is written that adds a
      compile error. Pinned by DLTester DLT.Ps2511.UsesFixForcedLibraryUnit. }
    if Length(AArgs.OnlySections) > 0 then
      for Uo in UU do
      begin
        if SameText(LowerCase(Uo.UnitName), ThisStem) then Continue;
        if Uo.FromInclude then Continue; { N-06: reported as skipped_include above }
        if not Selected(Uo.UnitName) or ItemListed(Uo.UnitName) then Continue;
        var IsIntf: Boolean:= Uo.Section = uusInterface;
        var FKind : string := if IsIntf then 'move' else 'remove';
        Why1:= ''; { TryEdit may not be reached for this unit }
        var HasInit: Boolean;
        if not ForcedInitKnown(Uo.UnitName, HasInit) then
        begin
          Inc(nSkip);
          AddItem(Uo.UnitName, FKind, Uo.StartLine, 'skipped',
                  'not in the project index, and no library index says whether it has an initialization section -- not touched');
          if not WantJson then Writeln(Format('  skip   %s  (initialization section unknown -- not touched)', [Uo.UnitName]));
          Continue;
        end;
        if (not HasInit) and AArgs.RemoveUnused and TryEdit(Uo.UnitName, Uo.StartLine - 1, 'remove', Why1) then
        begin
          Inc(nRemove);
          AddItem(Uo.UnitName, 'remove', Uo.StartLine, 'verified', '');
          if not WantJson then Writeln(Format('  REMOVE %s  commented out (line %d)', [Uo.UnitName, Uo.StartLine]));
        end
        else if IsIntf and TryEdit(Uo.UnitName, Uo.StartLine - 1, 'move', Why1) then
        begin
          Inc(nMove);
          AddItem(Uo.UnitName, 'move', Uo.StartLine, 'verified',
                  if HasInit then 'has an initialization section: moved, not removed' else if AArgs.RemoveUnused then '' else NOT_REMOVED_HINT);
          if not WantJson then Writeln(Format('  MOVED  %s  interface -> implementation (line %d)%s',
            [Uo.UnitName, Uo.StartLine, if HasInit or AArgs.RemoveUnused then '' else '  -- ' + NOT_REMOVED_HINT]));
        end
        else
        begin
          Inc(nSkip);
          var Why: string;
          var NeedsFlag: string:= if (not HasInit) and (not AArgs.RemoveUnused) then ' (removal needs --remove-unused)' else '';
          if HasInit and not IsIntf then Why:= 'has an initialization section and is already in the implementation -- not removed'
          else if HasInit then Why:= 'has an initialization section, and moving it to the implementation did not verify'
          else if IsIntf then Why:= 'neither removing it nor moving it to the implementation verified / not a clean entry' + NeedsFlag
          else Why:= 'removing it did not verify / not a clean entry' + NeedsFlag;
          if Why1 <> '' then Why:= Why + ' -- ' + Why1; { which half refused the last attempt }
          AddItem(Uo.UnitName, FKind, Uo.StartLine, 'skipped', Why);
          if not WantJson then Writeln(Format('  skip   %s  (%s)', [Uo.UnitName, Why]));
        end;
      end; // for

    { A JSON caller gets a document in EVERY outcome, including this one. An
      empty stdout would force the IDE to distinguish "nothing to do" from "the
      engine failed" by exit code alone, and a tab that renders nothing on both
      is how a broken query looks like a clean unit. }
    if (SkippedInc.Count > 0) and not WantJson then
      Writeln(Format('-- %d include entr%s skipped (uses-in-include).', [SkippedInc.Count, if SkippedInc.Count = 1 then 'y' else 'ies']));
    if (nMove + nRemove) = 0 then
    begin
      if WantJson then Writeln(ItemsToJson) else Writeln('  Nothing to change.');
      Exit(0);
    end;

    if AArgs.Apply then
    begin
      RequireWritable([SrcPath]);
      var Backup: string:= KeepBackupOf(SrcPath);
      TFile.WriteAllBytes(SrcPath, EncodedLines(Work));
      if WantJson then Writeln(ItemsToJson)
      else
      begin
        Writeln(Format('-- APPLIED %d move(s), %d remove(s) to %s (backup: %s)', [nMove, nRemove, ExtractFileName(SrcPath), ExtractFileName(Backup)]));
        Writeln(NotCompiledLine('only the unit was compiled, not the project', [Backup]));
        Writeln('** WARNING: the per-unit verify is BEST-EFFORT, not a faithful'    );
        Writeln('   full-build check (dcc can reuse a stale .dcu or abort on an RTL');
        Writeln('   dependency, masking a real error). You MUST do a full project'  );
        Writeln('   build to confirm; revert from the backup if it fails.'          );
      end;
    end // if
    else if WantJson then Writeln(ItemsToJson)
    else
    begin
      PrintDiff;
      Writeln(Format('-- DRY-RUN: %d move(s), %d remove(s) (best-effort verify -- ' + 'a full project build is required to confirm).', [nMove, nRemove]));
    end;
    Result:= 0;
  finally
    RefIntf.Free;
    RefImpl.Free;
    IndexedUnits.Free;
    NameCache.Free;
    Orig.Free;
    Work.Free;
    Items.Free;
    SkippedInc.Free;
  end; // try
end; // begin

end.
