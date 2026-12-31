unit DRagLint.CLI.DocVerbs;

/// <summary>The verbs that write or check comments: document, doc-drift, allow, exceptions-sync.</summary>
/// <remarks>Cut out of DRagLint.CLI.pas in 2.7 without a change of the code. A unit of this group uses only the ones before it: Support, QueryVerbs, IndexRun, LintRun, UsesVerbs, DocVerbs, OtherVerbs.</remarks>

interface

uses
  DRagLint.CLI.Common,
  DRagLint.CLI.RuleScope; { TLineJudge }

/// <summary>Runs the verb `document-all`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoDocumentAll(const AArgs: TArgs): Integer;

/// <summary>drag-lint doc-forget --scope &lt;file|dir&gt; (--project &lt;Tag&gt;
/// [--rename &lt;Tag&gt;=&lt;New&gt;] | --untagged | --list-tags) [--apply|--no-backup].
/// The reaping command for inbound-fact project tags.</summary>
/// <param name="AArgs">Consumes DocForgetScope, ProjectPath (read as a TAG
/// name), DocForgetRename, DocForgetUntagged, DocForgetList, Apply, NoBackup.</param>
/// <returns>0 on success (dry run or applied); 2 on a usage error or a missing
/// scope.</returns>
/// <remarks>
/// Text-only: no index is opened, because a tag names a project that may no
/// longer HAVE an index -- a retired or renamed project is exactly when this is
/// needed. Rewrites only lines inside managed fences via
/// DRagLint.Doc.ProjectTags.ForgetTags, and writes a `.bak` beside each changed file unless
/// --no-backup. ANSI in, ANSI out, line endings preserved byte for byte.
/// </remarks>
function DoDocForget(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `document-describe-in-remarks`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoDocumentDescribeInRemarks(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `document`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoDocument(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `exceptions-sync`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoExceptionsSync(const AArgs: TArgs): Integer;

/// <summary>ADF Task 6: drag-lint doc-drift --qname X --db PATH [--json] --
/// diagnostic dump of the TDocDrift engine's findings for ONE symbol. Resolves
/// the qname, scans its on-disk DocInsight comment live, runs the deterministic
/// doc-vs-code diff, and prints one line per finding. With --json each line is a
/// compact object {kind, detail, fixable, line}; without --json it is a readable
/// 'kind[FIXABLE] detail (line N)' line. The verb exists to exercise the engine
/// through the exe (tests/autodoc/DLTester DLT.Doc1.DriftEngine); the missing-doc /
/// doc-drift LINT rules + --fix are separate tasks that consume the same engine.</summary>
/// <param name="AArgs">Parsed CLI args; QName is the symbol, DbPath the index,
/// AsJson selects the JSON-per-line format, --library-db the library index the
/// exception check asks (default: the project's platform library).</param>
/// <returns>0 on success (findings printed, or none), 1 when the symbol is not
/// found / has no doc-comment, 2 on usage error / missing or stale db.</returns>
function DoDocDrift(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `allow`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoAllow(const AArgs: TArgs): Integer;

/// <summary>The question of `rules disable --scope line`: has the line a finding of the rule?</summary>
/// <param name="AArgs">The command line; the config, index and rule folders of it hold for the lint run.</param>
/// <returns>The same answer that `allow` acts on.</returns>
function LineJudgeFor(const AArgs: TArgs): TLineJudge;

/// <summary>Runs the verb `doc-facts-self-test`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoDocFactsSelfTest(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.Core.Model
  , DRagLint.CLI.RenewHint
  , DRagLint.Core.BackupFile
  , DRagLint.CLI.WriteTarget { which file a unit argument / a qualified name writes }
  , DRagLint.Core.JsonFile { JsonDocText }
  , Winapi.Windows
  , DRagLint.Core.Encoding { EnsureUtf8Bytes -- ApplyLineMarkers reads a file the way the rules did }
  , DRagLint.Lint.FormMarker
  , DRagLint.Lint.MarkerHash { MarkerVerdict / ExpectedHash -- ApplyLineMarkers: versioned routine-metric markers (v1511 Y4) }
  , System.SysUtils
  , System.Classes
  , System.IOUtils
  , DRagLint.CLI.LibraryReady { library-first resolve: readiness probe + platform choice (plan 2026-10-28) }
  , System.JSON
  , System.StrUtils
  , System.DateUtils
  , System.RegularExpressions
  , System.Generics.Collections
  , System.SyncObjs { TEvent -- the resolve-stage heartbeat's interruptible wait }
  , System.Math
  , Data.DB
  , FireDAC.Comp.Client
  { DRagLint.Core.Model moved to the INTERFACE uses (for DRAGLINT_VERSION); it
    must not be listed twice. }
  , DRagLint.Core.Interfaces
  , DRagLint.Storage.SQLite
  , DRagLint.Core.DirWalk { CreateFolderIfMissing }
  , DRagLint.FieldRepo.DfmWrite { TDfmwOutput }
  , DRagLint.Refactor.LastChange { undo-change }
  , DRagLint.Lint.Config  // dl:unit DRagLint.Lint.Config accepted -- default_exceptions_unit belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Lint.RuleCatalog
  , DRagLint.Lint.Linter
  , DRagLint.Lint.ExceptionUnitWriter { exceptions-sync: the managed block in the exceptions unit }
  , DRagLint.Project.OwnRoots
  , DRagLint.Refactor.TextEdit
  , DRagLint.Doc.Facts
  , DRagLint.Doc.Document
  , DRagLint.Doc.Drift
  , DRagLint.Doc.Batch
  , DRagLint.Doc.Strip
  , DRagLint.Doc.Harvest
  , DRagLint.Doc.SymbolFacts
  , DRagLint.Doc.SharedFacts { TSharedFacts.ProjectTag / MigrateLegacyPure }
  , DRagLint.Doc.ProjectTags { ForgetTags / ListTags -- doc-forget }
  , DRagLint.Index.Manifest
  , DRagLint.Index.Freshness { ProbeIndexFreshness -- the 2026-08-13 staleness ruling }
  , DRagLint.Lint.ReviewMarker { dl:ok reviewed-marker parse/hash/insert }
  , DRagLint.Ai.Remarks { v220 AIDESC3: document --qname X --describe-in-remarks <bundle> } // dl:unit DRagLint.Ai.Remarks accepted -- AI_REMARKS_FLAG names the flag its writer serves
  , DRagLint.CLI.DocExamples { 2.9 DOCEX29: document --check-examples }
  , DRagLint.CLI.LintRun { IfdefProjectFile }
  , DRagLint.CLI.ConsumerDbs { ResolveConsumerDbs + platform detection + project index auto-create (v1511 SPLIT) }
  , DRagLint.CLI.Support  // dl:unit DRagLint.CLI.Support accepted -- indexer_fp_key belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.IndexRun;  // dl:unit DRagLint.CLI.IndexRun accepted -- fp_config_json, fp_limb_config, fp_limb_platform belong to the interface of that unit; this unit only reads or sets them there

function OpenExtraStores(const AArgs: TArgs): TArray<ISymbolStore>;
begin
  SetLength(Result, 0);

  { EXPLICIT --db ONLY. This used to call ResolveConsumerDbs, which AUTO-RESOLVES
    the whole manifest when no --db is given -- so a run the user scoped to ONE
    project quietly fanned its name-based fact queries across every index on the
    machine, the per-platform LIBRARY database included. The comment above always
    said "every --db the user passed"; the code did not.

    Measured on YADF 2026-08-13. Documenting YADF.Tokens under YADFOT.dproj wrote

        Used in units: dxXMLWriter, FireDAC.Comp.QBE, Spring.Data.ExpressionParser,
                       System.Bindings.Evaluator, System.JSON, XPTestedUnitParser, ...

    into the shared source, where the project itself renders four real units --
    and NONE of those names exist in YADFOT's own index (0 hits each, 15 files).
    They came entirely from this fan-out. The 'Used in units:' bucket
    (Doc.Facts.pas:1947) has NO ambiguity gate at all, unlike its CalledFrom
    sibling at :1669, so any same-named symbol anywhere in the library index
    contributed its unit name.

    This is the true source of the "junk facts" (dxRibbon, TestCachedUpdates.dpr)
    recorded on 2026-08-13 as "stale TEXT from the union-DB era, which the
    per-project split already prevents from recurring". They were not stale text.
    They REGENERATE, and the per-project split never touched them, because the
    fan-out re-opens the other databases on every run.

    Passing several --db explicitly still fans out -- that is the deliberate
    cross-project case (an ORM3 COMMON reference) and it is unchanged. What is
    gone is fanning out when the user asked for one project. }
  Result:= OpenExtraStoresExcept(AArgs, AArgs.DbPath);
end;

// ADP1 T2: reads the docs.accessor_trivial_max_lines threshold for the batch
// doc verbs (document --unit / --project, document-all), mirroring
// LoadDocMaxReturnCases/LoadDocMaxCallers exactly (same manifest discovery).
// UNLIKE those two knobs, this filter is ON BY DEFAULT: the fallback here AND
// TDocSettings.Defaults both resolve an absent/unloadable manifest to 2 (NOT
// a disabled state), so a Get*/Set* method with a <=2-line impl body is
// skipped in batch modes even with no manifest at all. Best-effort: any load
// failure (missing files, malformed JSON) falls back to 2.
function LoadDocAccessorMaxLines: Integer;
var
  DocManifest: TIndexManifest;
begin
  Result:= 2;
  try
    DocManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    Result:= DocManifest.Docs.AccessorTrivialMaxLines;
  except  // dl:ok bare-except@8ecc -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    Result:= 2;
  end;
end;

{ ---------------------------------------------------------------------------
  DOC-APPLY DAMAGE GUARD

  Filed 2026-09-08 from DataCopy: `document --unit --apply --no-backup` DELETED
  two method declarations from a class. Each lost declaration had been replaced
  by a duplicated `/// </remarks>`, so the unit still PARSED and nothing
  shouted; it was caught only by a later lint run reporting doc-orphan-block and
  a class-surface diff against the committed revision. One step later and the
  deletion would have been committed, and `--no-backup` had removed the only
  local way back.

  THE ROOT CAUSE IS NOT KNOWN AND THIS DOES NOT FIX IT. Two faithful attempts
  to reproduce it failed. This is the consumer's own suggested remedy, chosen
  precisely because it is independent of the cause: turn a silent code deletion
  into a refusal.

  THE INVARIANT. On the non-strip document path the writer manages `///` blocks
  and nothing else -- measured before this was written: plain `//` comments,
  brace comments, blank lines and code all survive an ordinary run untouched.
  (Written without a literal brace pair on purpose: a closing brace inside a
  brace comment TERMINATES it, which broke this very build once already.)
  So "every line that is not a `///` comment survives, in order" is a COMPLETE
  description of a legal doc write, with no false positives from comment style.
  A declaration line is not a `///` line, so consuming one is caught by
  construction rather than by enumerating failure shapes.

  NOT APPLIED TO THE STRIP PATH (DoDocumentStripQName). Stripping removes doc
  blocks, which is a different contract; holding it to this invariant would
  refuse its ordinary work.
  --------------------------------------------------------------------------- }

const
  { TEST SEAM. The defect has no reproducer, so without a way to force the
    damage the guard could only ever be observed NOT firing -- and a guard never
    seen fire is a guard that may be incapable of firing. Set to 1, this appends
    one synthetic edit that deletes a CODE line, which is the shape reported.
    DAMAGE_BANNER deletes a banner (four-slash) line instead.
    Undocumented in --help on purpose: a test hook, not a feature. }
  DOC_SELFTEST_DAMAGE_ENV = 'DRAGLINT_DOC_SELFTEST_DAMAGE';
  DAMAGE_BANNER           = 'banner';

{ 2.16: --apply ends with 1 when a declaration keeps its comment because the engine refused to rewrite it; it was 0. A preview is 0. }
function RefusedDeclExit(const AArgs: TArgs; ARefused: Integer): Integer;
begin
  Result:= Ord(AArgs.Apply and (ARefused > 0));
end;

{ 2.16: undo-change knows a documentation change too. The hint goes to stderr: stdout may be a JSON document. }
procedure KeepDocsForUndo(const ABefore: TArray<TDfmwOutput>; ATouched: Integer);
begin
  if (ATouched = 0) or (ABefore = nil) then Exit;
  KeepForUndo(ABefore);
  Writeln(ErrOutput, 'drag-lint: note: take it back with: drag-lint undo-change --in "', ABefore[0].FileName, '"');
end;

function ApplyKept(const AEdits: TArray<TTextEdit>; AWriteBackups: Boolean): Integer;
begin
  var Files: TArray<string>:= nil;
  for var Edit: TTextEdit in AEdits do Files:= Files + [Edit.FilePath];
  var Before: TArray<TDfmwOutput>:= FilesBefore(Files);
  Result:= TTextEditApplier.Apply(AEdits, AWriteBackups);
  KeepDocsForUndo(Before, Result);
end;

/// <summary>Applies doc edits and refuses -- restoring every touched file
/// byte-for-byte -- if the write changed any line that is not a
/// <c>///</c> comment.</summary>
/// <param name="AEdits">The doc writer's edits.</param>
/// <param name="AWriteBackups">As TTextEditApplier.Apply.</param>
/// <param name="ASkipped">As TTextEditApplier.Apply: edits refused by their own
/// stale-anchor guard.</param>
/// <param name="AViolation">Empty when the write was legal; otherwise a
/// human-readable refusal naming the file.</param>
/// <returns>Files touched, or 0 when the write was refused.</returns>
/// <remarks>Snapshots the ORIGINAL BYTES in memory rather than trusting the
/// .bak, because the reported incident ran with --no-backup -- the mode in
/// which the damage is unrecoverable is exactly the mode that must be
/// protected.</remarks>
function ApplyDocEditsGuarded(const AEdits: TArray<TTextEdit>; AWriteBackups: Boolean;
  out ASkipped: Integer; out AViolation: string): Integer;
var
  Edits   : TArray<TTextEdit>;
  Paths   : TStringList;
  Snapshot: TDictionary<string, TBytes>;
  E       : TTextEdit;
  P       : string;
  I       : Integer;
begin
  Result    := 0;
  ASkipped  := 0;
  AViolation:= '';
  Edits     := AEdits;
  if Length(Edits) = 0 then Exit;

  Paths   := TStringList.Create;
  Snapshot:= TDictionary<string, TBytes>.Create;
  try
    Paths.Sorted    := True;
    Paths.Duplicates:= dupIgnore;
    for E in Edits do
      if (E.FilePath <> '') and TFile.Exists(E.FilePath) then Paths.Add(E.FilePath);
    for P in Paths do Snapshot.AddOrSetValue(P, TSourceFile.ReadAllBytes(P));

    { The seam. Appended AFTER the snapshot so the restore is measured against
      the real pre-write bytes. }
    var Damage: string:= GetEnvironmentVariable(DOC_SELFTEST_DAMAGE_ENV);
    if MatchText(Damage, ['1', DAMAGE_BANNER]) and (Paths.Count > 0) then
    begin
      var Victim: TStringList:= TStringList.Create;
      try
        Victim.Text:= TSourceFile.DecodeText(Snapshot[Paths[0]], Paths[0]);
        for I:= 0 to Victim.Count - 1 do
          if (if Damage = DAMAGE_BANNER then IsBannerSlashLine(Victim[I])
              else StartsText('function', TrimLeft(Victim[I])) or StartsText('procedure', TrimLeft(Victim[I]))) then
          begin
            E:= Default(TTextEdit);
            E.FilePath:= Paths[0];
            E.Kind    := tekDeleteLines;
            E.Line    := I + 1;
            E.EndLine := I + 1;
            Edits     := Edits + [E];
            Break;
          end;
      finally
        Victim.Free;
      end;
    end;

    var Kept: TArray<TDfmwOutput>:= FilesBefore(Paths.ToStringArray);
    Result:= TTextEditApplier.Apply(Edits, AWriteBackups, ASkipped);

    for P in Paths do
    begin
      if not TFile.Exists(P) then
      begin
        AViolation:= Format('%s: the file is GONE after the write', [P]);
        Break;
      end;
      if DocCodeSkeleton(TSourceFile.ReadAllText(P)) <>
         DocCodeSkeleton(TSourceFile.DecodeText(Snapshot[P], P)) then
      begin
        AViolation:= Format('%s: the write would change a line that is not a /// comment', [P]);
        Break;
      end;
    end;

    { ALL-OR-NOTHING. A batch run edits many files, and a per-file restore would
      leave the run half-applied -- which is a worse state to hand back than
      either extreme, because nothing downstream can tell which half is which. }
    if AViolation <> '' then
    begin
      var Before: TBytes;
      for P in Paths do
        if Snapshot.TryGetValue(P, Before) then TFile.WriteAllBytes(P, Before);
      Result:= 0;
    end
    else KeepDocsForUndo(Kept, Result);
  finally
    Snapshot.Free;
    Paths.Free;
  end;
end;

/// <summary>Prints the refusal and returns the CLI exit code for it.</summary>
function ReportDocDamageRefusal(const AViolation: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: doc apply REFUSED -- ' + AViolation);
  Writeln(ErrOutput, '  Every touched file was restored byte-for-byte; nothing was written.');
  Writeln(ErrOutput, '  `document` manages /// blocks only, so a change to any other line is a defect,');
  Writeln(ErrOutput, '  not a formatting difference. Please report it with the unit that triggered it, at');
  Writeln(ErrOutput, '  https://github.com/Alexl-git/Delphi-RAG-Lint/issues');
  Result:= 3;
end;

// AutoDocument (whole-unit batch): drag-lint document --unit <file.pas>
//   [--apply|--json|--no-backup|--include-accessors] [--db PATH]
// Documents every PUBLIC (interface-section) decl in the unit via TDocBatch.
// Facts-only default: decls that would produce only an all-TODO comment (no
// facts, no prior doc) are skipped. ADP1 T2: TRIVIAL Get*/Set* property
// accessors (impl body <= docs.accessor_trivial_max_lines, default 2) are
// also skipped by default; --include-accessors opts back in. Dry-run (edit
// preview) unless --apply. Exit 0 on ok (even when 0 decls changed), 2 on
// usage/db error.
// v(ADP3 T2): --strip and --stubs are mutually exclusive -- opposite intents
// (one REMOVES engine-generated doc output, the other ADDS more of it).
// Returns 0 when there is no conflict; else prints a usage message and
// returns 2 (every call site should Exit with a non-zero result).
function CheckDocStripStubsConflict(const AArgs: TArgs): Integer;
begin
  Result:= 0;
  if AArgs.DocStrip and AArgs.DocStubs then
  begin
    Writeln('ERROR: --strip and --stubs are mutually exclusive (--strip removes drag-lint-generated doc output; --stubs adds more of it).');
    Result:= 2;
  end
  else if AArgs.DocOnlyStale and (AArgs.DocStrip or AArgs.DocStubs) then
  begin
    Writeln('ERROR: --only-stale refreshes existing managed blocks only; it cannot be combined with --strip or --stubs.');
    Result:= 2;
  end;
end;

{ A doc verb's project reindex keeps the platform and the build config the database was built with (the
  IDE passes --platform, a user --build-config; the .dproj marker may name others). What the command line
  names itself wins; a database that records none, or cannot be opened, changes nothing. }
procedure KeepStoredBuild(var AIndexArgs: TArgs; const ADbPath: string);
begin
  var Ok: Boolean;
  var Store: ISymbolStore:= OpenReadOnlyStore(ADbPath, Ok, True);
  if not Ok then Exit;
  var Stored: string:= Store.GetMetaValue(INDEXER_FP_KEY);
  var Cfg: string:= FingerprintLimbValue(Stored, FP_LIMB_CONFIG);
  if AIndexArgs.CheckPlatform = '' then AIndexArgs.CheckPlatform:= FingerprintLimbValue(Stored, FP_LIMB_PLATFORM);
  if (AIndexArgs.BuildConfig = '') and (Cfg <> FP_CONFIG_JSON) then AIndexArgs.BuildConfig:= Cfg;
end;

// v(PHASE A2 + ruling D-2): the doc verbs' recovery step when the applier's
// stale-anchor guard refused an edit.
//
// TTextEditApplier now verifies that the declaration a doc block is about to be
// written above is STILL at the coordinate the store gave (see
// DRagLint.Doc.Document.StampAnchor). A refusal means exactly one thing: the
// index and the file have diverged. Ruling D-2 says that is not something to
// report and stop on -- "suspected stale index => REINDEX, immediately... this
// would not take long, but insures a precise result" -- so the verb reindexes
// and recomputes ONCE before giving up.
//
// Scope: the project when one was named, otherwise the target FILE alone
// (152b DOCU2; it was the file's directory, a folder walk into a project DB).
// Not the whole `--all` manifest -- D-2's scope is the PROJECT, and a --unit
// run has no project, only the file whose coordinates went stale.
//
// Returns False when the reindex itself failed, in which case the caller must
// stop: retrying against an index that could not be rebuilt would just refuse
// again, and the one thing that must never happen is a write at a coordinate
// nothing has verified.
function ReindexAfterStaleAnchor(const AArgs: TArgs; const AFilePath: string): Boolean;
var
  IndexArgs: TArgs;
begin
  { 1.52 FINDOC2: EmitStatusLine -- stdout on the text path, stderr under --json. }
  EmitStatusLine(AArgs, 'doc: the index disagrees with the file on where a declaration is -- reindexing and retrying once (ruling D-2).');
  IndexArgs         := AArgs;
  IndexArgs.IndexAll:= False;
  if AArgs.ProjectPath <> '' then
  begin
    IndexArgs.Path:= '';    // ProjectPath drives the closure
    KeepStoredBuild(IndexArgs, AArgs.DbPath); { 1.53.1: a doc verb's reindex never flips the DB's build }
  end
  // 152b DOCU2: the ONE stale file, never its folder. `index <dir> --db
  // <projectDb>` is the widening the index verb refuses (exit 2), so the folder
  // form made this recovery fail on every project DB, and on an unstamped DB it
  // walked every loose .pas beside the unit into the index. A single-file index
  // is the endorsed incremental move: it cannot widen a scope and it leaves the
  // scan_type stamp alone. ExpandFileName: a bare `--unit foo.pas` is cwd-relative.
  else
  begin
    IndexArgs.Path:= ExpandFileName(AFilePath);
    IndexArgs.CheckPlatform:= ''; { the DB's stored build decides (TOneFilePlan) }
    IndexArgs.BuildConfig  := '';
  end;
  Result:= DoIndexForDoc(AArgs, IndexArgs) = 0;
  if not Result then
    EmitStatusLine(AArgs, 'doc: the reindex FAILED. Nothing was written at the unverified coordinate(s).');
end;

// Reports edits the stale-anchor guard dropped even after the D-2 retry. The
// message names the remedy, because the state it describes is recoverable and a
// bare count is not actionable. Returns the verb's exit code.
function ReportStaleAnchorRefusal(ASkipped: Integer): Integer;
begin
  Writeln(Format('doc: REFUSED %d edit(s) -- the declaration is not at the line the index reports, and a reindex did not reconcile them. ' +
                 'NOTHING was written for those sites. Re-index this scope and re-run; if it persists, the file changed under the run.',
                 [ASkipped]));
  Result:= 1;
end;

{ 152b DOCU: the files the last fact build READ (Doc.Facts.SourceFilesRead) that
  changed since AStore indexed them, AOwnFile excluded. A declaration's facts are
  mined from its callees' bodies at their INDEXED line ranges, read from the file
  as it is now; once an earlier `document --apply` rewrote a callee's file, that
  range covers other text and the exception tags cite the wrong routines (INT2
  BKL O3: Core.Model). The documented file itself is left out on purpose: its
  staleness is ruling D-2's case -- the applier's anchor guard refuses, the verb
  reindexes and retries (ReindexAfterStaleAnchor). }
function StaleFactSources(const AStore: ISymbolStore; const AOwnFile: string): TArray<string>;
begin
  Result:= nil;
  var Read: TArray<string>:= SourceFilesRead;
  if Length(Read) = 0 then Exit;
  for var P: string in ChangedFilePaths(AStore) do
    if not SameText(ExpandFileName(P), ExpandFileName(AOwnFile)) then
      for var R: string in Read do
        if SameText(ExpandFileName(P), ExpandFileName(R)) then
        begin
          Result:= Result + [P];
          Break;
        end;
end;

{ 152b DOCU: refuses a document run whose facts were read from stale files
  (StaleFactSources). Refuse, not reindex: a --unit run has no project to
  refresh, and a folder index into a project DB widens it; nothing is rendered or
  written, so the run's output is either the post-reindex answer or none.
  Returns the verb's exit code, 1. }
function ReportStaleFactSources(const AStale: TArray<string>; const ADbPath: string): Integer;
const
  MAX_NAMED = 3; { files named in the message; the count covers the rest }
begin
  var Named: string:= '';
  for var I: Integer:= 0 to Min(High(AStale), MAX_NAMED - 1) do
    Named:= Named + (if Named = '' then '' else ', ') + AStale[I];
  Writeln(ErrOutput, Format('doc: REFUSED -- %d file(s) this run reads facts from changed since it was indexed (%s). ' +
    'Their line numbers no longer match the text, so exception and call facts would cite the wrong routines. ' +
    'NOTHING was rendered or written. Reindex first: drag-lint %s',
    [Length(AStale), Named, RenewIndexArgs(ADbPath)]));
  Result:= 1;
end;

{ v151 DOCU5 (owner ruling OQ5): the stamp (mtime + size) of a file says "unchanged"
  but the facts the index stored for it disagree with the text (DocFilesDisagreeingWithSource:
  a same-size edit with the mtime put back, a restore, a sync tool). Such a file is invisible
  to ChangedFilePaths, so neither the stale-fact refusal nor the stale-anchor retry sees it.
  Rescan BOTH sides -- the documented file and every file its facts were read from -- with
  --force-reparse (the stamp fast path would skip them), say so on stderr as a WARN, and
  re-open AStore so the caller runs on the fresh rows. Returns True when it rescanned;
  False (nothing touched) when every stamp-clean file agrees with its source.
  1.53.1: a rescan that FAILED (the one-file index refused: a define changed since the project was
  indexed) leaves rows known to be wrong, so ARefused comes back True under --apply and the caller exits
  1 with nothing written; a dry run only WARNs. --strip reads no facts and is never refused. }
function RescanTamperedFacts(const AArgs: TArgs; var AStore: ISymbolStore; const AOwnFile: string; out ARefused: Boolean): Boolean;
begin
  Result:= False;
  ARefused:= False;
  var Files: TArray<string>:= nil;
  if AOwnFile <> '' then Files:= [AOwnFile];
  for var R: string in SourceFilesRead do
    if (AOwnFile = '') or not SameText(ExpandFileName(R), ExpandFileName(AOwnFile)) then Files:= Files + [R];
  var Bad: TArray<string>:= DocFilesDisagreeingWithSource(AStore, Files);
  if Length(Bad) = 0 then Exit;
  if AOwnFile = '' then Files:= Bad; { batch run: no single documented file -- rescan just the files that disagree }
  var Named: string:= '';
  for var I: Integer:= 0 to Min(High(Bad), 2) do
    Named:= Named + (if Named = '' then '' else ', ') + Bad[I];
  Writeln(ErrOutput, Format('doc: WARN -- %d file(s) (%s) look unchanged by timestamp and size, but the facts stored for them ' +
    'disagree with the source text. Rescanning %d file(s) (the documented file and the files its facts were read from), then running.',
    [Length(Bad), Named, Length(Files)]));
  { 1.52 FINDOC: DoIndexForDoc keeps the in-process indexer's stdout lines out
    of a --json document (DOCAPPLY FOUND: 60 such lines on a TableTools copy);
    the WARN above and any failure stay on stderr. }
  for var F: string in Files do
  begin
    if not TFile.Exists(F) then Continue;
    var IndexArgs: TArgs:= AArgs;
    IndexArgs.IndexAll     := False;
    IndexArgs.ForceReparse := True;
    IndexArgs.Path         := ExpandFileName(F);
    { one file, never the closure: with ProjectPath left set, `document --project` force-reparsed the WHOLE
      project once per file that disagreed }
    IndexArgs.ProjectPath  := '';
    IndexArgs.CheckPlatform:= ''; { the DB's stored build decides (TOneFilePlan) }
    IndexArgs.BuildConfig  := '';
    if DoIndexForDoc(AArgs, IndexArgs) = 0 then Continue;
    ARefused:= AArgs.Apply and not AArgs.DocStrip;
    Writeln(ErrOutput, Format('doc: %s -- the rescan of %s FAILED; the facts stored for it do not match the source.%s',
      [(if ARefused then 'REFUSED' else 'WARN'), F, (if ARefused then ' NOTHING was written. Reindex first: drag-lint ' +
       RenewIndexArgs(AArgs.DbPath) else '')]));
  end;
  var Ok: Boolean;
  var Fresh: ISymbolStore:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if Ok then AStore:= Fresh;
  Result:= True;
end;

// v(ADP3 T3d2 D6): shared strip-reporting path for the three call sites that
// each independently built the same '--strip' JSON object / 'stripped: N
// tags, M blocks...' text (DoDocumentUnit, ReportDocBatch,
// DoDocumentStripQName -- T2 added the third copy). AIdKeys/AIdVals supply
// the JSON object's leading identifying pair(s), in order (['unit'] +
// [AArgs.DocUnit] for a single file; [AScope] + [AScopeVal] for a batch;
// ['qname','file'] + [QName,Path] for a --qname strip). ALocSuffix is the
// text-mode ' in <path>' clause, already carrying its own leading space --
// pass '' for a batch report, which names no single file. Callers apply the
// edits themselves (via TTextEditApplier.Apply) BEFORE calling this and pass
// the resulting AApplied flag in; this function only reports, it never
// writes. Byte-identical to the three blocks it replaces -- the exact-count
// assertions in tests\autodoc cover it.
// ASkippedCount >= 0 adds skippedCount and skippedFiles to the JSON, also when nothing was skipped.
// Only DoDocumentStripQName passes it; since 2.9 always 0, because a name that lies in several files
// is refused before. The two keys stay for programs that read them.
function ReportStrip(const AArgs: TArgs; const AIdKeys, AIdVals: TArray<string>;
  ATagsRemoved, ABlocksRemoved: Integer; const AEdits: TArray<TTextEdit>;
  AApplied: Boolean; const ALocSuffix: string;
  ASkippedCount: Integer = -1; const ASkippedFiles: TArray<string> = nil): Integer;
var
  O         : TJSONObject;
  I         : Integer    ;
  SkippedArr: TJSONArray ;
  S         : string     ;
begin
  if AArgs.AsJson then
  begin
    O:= TJSONObject.Create;
    try
      for I:= 0 to High(AIdKeys) do O.AddPair(AIdKeys[I], AIdVals[I]);
      O.AddPair('tagsRemoved', TJSONNumber.Create(ATagsRemoved));
      O.AddPair('blocksRemoved', TJSONNumber.Create(ABlocksRemoved));
      O.AddPair('edits', TJSONNumber.Create(Length(AEdits)));
      O.AddPair('applied', TJSONBool.Create(AApplied));
      if ASkippedCount >= 0 then
      begin
        O.AddPair('skippedCount', TJSONNumber.Create(ASkippedCount));
        SkippedArr:= TJSONArray.Create;
        for S in ASkippedFiles do SkippedArr.Add(S);
        O.AddPair('skippedFiles', SkippedArr);
      end;
      Writeln(O.ToJson);
    finally
      O.Free;
    end;
    Exit(0);
  end;

  if Length(AEdits) = 0 then Writeln(Format('stripped: 0 tags, 0 blocks%s (nothing to strip)', [ALocSuffix]))
  else if not AArgs.Apply then
  begin
    Writeln(TTextEditApplier.RenderDryRun(AEdits));
    Writeln(Format('stripped: %d tags, %d blocks%s -- pass --apply to write', [ATagsRemoved, ABlocksRemoved, ALocSuffix]));
  end
  else Writeln(Format('stripped: %d tags, %d blocks%s%s', [ATagsRemoved, ABlocksRemoved, ALocSuffix, IfThen(AArgs.NoBackup, '', ' (.bak written)')]));
  Result:= 0;
end;

{ 2.2 DOCREFRESH: names the declarations --only-stale did not (fully) write, so a
  withheld change is visible, never silent. Text output only (--json carries
  onlyStaleWithheld). }
procedure ReportOnlyStaleWithheld(const AArgs: TArgs; AWithheld: Integer);
begin
  if AArgs.DocOnlyStale and (AWithheld > 0) then
    Writeln(Format('doc: %d decl(s) withheld by --only-stale -- their full merge also changes text outside a managed ' +
      'block (or adds / removes one); run without --only-stale to preview it', [AWithheld]));
end;

function DoDocumentUnit(const AArgs: TArgs): Integer;
var
  Store  : ISymbolStore     ;
  Ok     : Boolean          ;
  Opts   : TDocBatchOptions ;
  Res    : TDocBatchResult  ;
  O      : TJSONObject      ;
  Applied: Boolean          ;
begin
  Result:= CheckDocStripStubsConflict(AArgs);
  if Result <> 0 then Exit;

  // v(ADP3 T3d2 D7): --strip's engine path (TDocBatch.DocumentUnit's own
  // Strip branch, which routes straight to TDocStripper.StripFile) never
  // queries the store -- it is a raw line scan over AArgs.DocUnit, independent
  // of the index. Requiring a valid --db before reaching it blunted the
  // feature's own raw-line motivation (a unit need not even be indexed to be
  // stripped). Short-circuit here, before the DB-exists check and the store
  // open below -- Store is passed through unopened (nil), exactly as unused
  // as it always was on this branch.
  if AArgs.DocStrip then
  begin
    Opts:= Default(TDocBatchOptions);
    { exclude_paths, the OTHER half of ownership -- see TDocBatchOptions.IsExcluded. }
    Opts.IsExcluded:= DocExcludePredicate(AArgs);
    Opts.Strip:= True;
    Res:= TDocBatch.DocumentUnit(Store, AArgs.DocUnit, Opts);
    Applied:= AArgs.Apply and (Length(Res.Edits) > 0);
    if Applied then ApplyKept(Res.Edits, not AArgs.NoBackup);
    Exit(ReportStrip(AArgs, ['unit'], [AArgs.DocUnit], Res.TagsRemoved, Res.BlocksRemoved,
      Res.Edits, Applied, ' in ' + AArgs.DocUnit));
  end;

  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  if DocIndexUnfinished(AArgs, Store) then Exit(1);
  TSharedFacts.ProjectTag:= ProjectTagFor(Store, AArgs.DbPath, AArgs); { D27: the index's recorded project, not its file name }

  Opts:= Default(TDocBatchOptions);
  { exclude_paths, the OTHER half of ownership -- see TDocBatchOptions.IsExcluded. }
  Opts.IsExcluded:= DocExcludePredicate(AArgs);
  Opts.DocumentThirdParty:= AArgs.DocumentThirdParty; { 1.52 FINDOC: ownRoots for --unit }
  Opts.OwnAnchorDir:= AnchorDirForDb(AArgs.DbPath);
  // --stubs flips the facts-only default: on = keep pure all-TODO creates too.
  Opts.Stubs:= AArgs.DocStubs;
  Opts.IncludeSeeAlso:= AArgs.DocSeeAlso; // ADF T4: --seealso opts in <seealso> crefs.
  Opts.IncludeSince:= AArgs.DocSince;
  Opts.BaseDir:= AArgs.DocBaseDir; // ADF T5: --since opts in the git <since> date.
  Opts.ExtraStores:= OpenExtraStores(AArgs); // multi-db: other resolved --db's searched for callers.
  Opts.MaxReturnCases:= LoadDocMaxReturnCases; // Task 10: manifest docs.max_return_cases cap (default 20 on any load failure).
  Opts.MaxCallers:= LoadDocMaxCallers; // ADP1 T1: manifest docs.max_callers cap (default 5 on any load failure).
  Opts.AccessorTrivialMaxLines:= LoadDocAccessorMaxLines; // ADP1 T2: manifest docs.accessor_trivial_max_lines threshold (default 2, filter ON, on any load failure).
  Opts.ComplexityMin:= LoadDocComplexityMin; // ADP2 T3: manifest docs.complexity_min threshold for the 'Complexity:' line (default 10 on any load failure).
  Opts.Handles:= LoadDocHandlesOptions; // gap 3: manifest docs.dialog_routines / docs.max_handles for the 'Catches:' line.
  Opts.IncludeAccessors:= AArgs.DocIncludeAccessors; // ADP1 T2: --include-accessors disables the trivial-accessor skip for this run.
  Opts.OnlyStale:= AArgs.DocOnlyStale; // 2.2 DOCREFRESH
  { 2.9 WRITEPATH29: the store answers for a namesake with equal bytes too, and the edits would go to THAT file }
  var Target: TWriteTarget:= ResolveWriteTarget(Store, AArgs.DocUnit);
  if Target.Error <> '' then
  begin
    Writeln(ErrOutput, 'document: ' + Target.Error);
    Exit(2);
  end;
  ResetSourceFilesRead; // 152b DOCU: record what the facts read, then refuse on stale text
  Res:= TDocBatch.DocumentUnit(Store, AArgs.DocUnit, Opts);
  var Refused: Boolean;
  if RescanTamperedFacts(AArgs, Store, AArgs.DocUnit, Refused) then // v151 DOCU5 (OQ5)
  begin
    if Refused then Exit(1);
    ResetSourceFilesRead;
    Res:= TDocBatch.DocumentUnit(Store, AArgs.DocUnit, Opts);
  end;
  var StaleSrc: TArray<string>:= StaleFactSources(Store, AArgs.DocUnit);
  if Length(StaleSrc) > 0 then Exit(ReportStaleFactSources(StaleSrc, AArgs.DbPath));

  Applied:= AArgs.Apply and (Length(Res.Edits) > 0);
  if Applied then
  begin
    var Skipped: Integer:= 0;
    var DocViol : string;
    ApplyDocEditsGuarded(Res.Edits, not AArgs.NoBackup, Skipped, DocViol);
    if DocViol <> '' then Exit(ReportDocDamageRefusal(DocViol));
    // v(PHASE A2 + D-2): a refusal means the index and the file disagree.
    // Reindex, recompute from the fresh coordinates, and apply once more.
    if Skipped > 0 then
    begin
      Store:= nil; // release the read-only handle before the indexer writes
      if not ReindexAfterStaleAnchor(AArgs, AArgs.DocUnit) then Exit(1);
      Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
      if not Ok then Exit(2);
      { 152b DF O16d: the run-level Doc.Facts / ComputeCoveredBy memos are keyed by
        store pointer, and the reopened store may reuse the freed one's address. }
      ClearDocFactsMemos;
      Res:= TDocBatch.DocumentUnit(Store, AArgs.DocUnit, Opts);
      Skipped:= 0;
      if Length(Res.Edits) > 0 then
      begin
        var DocViol2: string;
        ApplyDocEditsGuarded(Res.Edits, not AArgs.NoBackup, Skipped, DocViol2);
        if DocViol2 <> '' then Exit(ReportDocDamageRefusal(DocViol2));
      end;
      if Skipped > 0 then Exit(ReportStaleAnchorRefusal(Skipped));
    end;
  end;

  if AArgs.AsJson then
  begin
    O:= TJSONObject.Create;
    try
      O.AddPair('unit', AArgs.DocUnit);
      O.AddPair('declCount', TJSONNumber.Create(Res.DeclCount));
      O.AddPair('docCount' , TJSONNumber.Create(Res.DocCount ));
      O.AddPair('edits'    , TJSONNumber.Create(Length(Res.Edits)));
      O.AddPair('applied'  , TJSONBool.Create(Applied));
      O.AddPair('accessorsSkipped', TJSONNumber.Create(Res.AccessorsSkipped)); // ADP1 T2
      O.AddPair('refused', TJSONNumber.Create(Res.Refused)); // E-DOC-REFUSE
      if AArgs.DocOnlyStale then O.AddPair('onlyStaleWithheld', TJSONNumber.Create(Res.OnlyStaleWithheld)); // 2.2 DOCREFRESH
      Writeln(O.ToJson);
    finally
      O.Free;
    end;
    Exit(RefusedDeclExit(AArgs, Res.Refused));
  end;

  if Length(Res.Edits) = 0 then Writeln(Format('doc: %d public decl(s), nothing to document', [Res.DeclCount]))
  else if not AArgs.Apply then
  begin
    Writeln(TTextEditApplier.RenderDryRun(Res.Edits));
    Writeln(Format('doc: %d/%d decl(s), %d edit(s) -- pass --apply to write', [Res.DocCount, Res.DeclCount, Length(Res.Edits)]));
  end
  else Writeln(Format('doc: %d/%d decl(s) documented, %d edit(s) applied%s', [Res.DocCount, Res.DeclCount, Length(Res.Edits), IfThen(AArgs.NoBackup, '', ' (.bak written)')]));
  // ADP1 T2: report the trivial-accessor skip count (0 = filter found nothing to
  // skip, or --include-accessors disabled it -- either way, nothing to print).
  if Res.AccessorsSkipped > 0 then Writeln(Format('doc: %d trivial accessor(s) skipped (pass --include-accessors to include)', [Res.AccessorsSkipped]));
  if Res.Refused > 0 then Writeln(Format('doc: %d declaration(s) REFUSED -- left untouched, their blocks name facts this --db cannot see (see stderr)', [Res.Refused]));
  ReportOnlyStaleWithheld(AArgs, Res.OnlyStaleWithheld);
  Result:= RefusedDeclExit(AArgs, Res.Refused);
end; // function

// Shared apply/report path for the multi-file AutoDocument batch results
// (document --project / document-all). AScope names the source in --json
// ('project' | 'all'); AScopeVal is the .dpr/.dproj path or '' for document-all.
// Applies the aggregated per-file edits (TTextEditApplier groups+sorts per file)
// unless dry-run, then prints the summary or the --json aggregate. Exit 0.
// 1.52 FINDOC2 (DOCAPPLY FOUND 3 / FINDOC item 5): AStaleSrc = StaleFactSources
// of the run -- files the facts were read from that changed since indexing
// (e.g. another project's apply to a shared unit). Their indexed line ranges
// cover other text, so the facts cite the wrong routines. --apply REFUSES
// (ReportStaleFactSources, nothing written, as --unit / --qname do); a dry run
// REPORTS it -- a WARN on stderr naming the files, the preview still rendered,
// and the --json key staleFactSources -- because a preview writes nothing and
// is how the user sees what the run would do. --apply --reindex reindexes
// first, so it never sees a stale source.
function ReportDocBatch(const AArgs: TArgs; const ARes: TDocBatchResult;
  const AScope, AScopeVal: string; const AStaleSrc: TArray<string>): Integer;
const
  MAX_NAMED = 3; { files named in the WARN; the count covers the rest }
var
  O      : TJSONObject;
  Applied: Boolean    ;
begin
  if Length(AStaleSrc) > 0 then
  begin
    if AArgs.Apply then Exit(ReportStaleFactSources(AStaleSrc, AArgs.DbPath));
    var Named: string:= '';
    for var I: Integer:= 0 to Min(High(AStaleSrc), MAX_NAMED - 1) do
      Named:= Named + (if Named = '' then '' else ', ') + AStaleSrc[I];
    Writeln(ErrOutput, Format('doc: WARN -- %d file(s) this run reads facts from changed since it was indexed (%s). ' +
      'This PREVIEW may cite the wrong routines; --apply refuses until the index is fresh: ' +
      'drag-lint %s (or --apply --reindex).',
      [Length(AStaleSrc), Named, RenewIndexArgs(AArgs.DbPath)]));
  end;
  Applied:= AArgs.Apply and (Length(ARes.Edits) > 0);
  // v(PHASE A2): the batch paths compute every edit from ONE snapshot, so a
  // stale-anchor refusal here does not mean "an earlier edit in this run moved
  // the target" (the single-symbol paths' case, which they recover from by
  // reindexing and recomputing). It means the DB was already stale before the
  // run started, and the edit set in hand is built on those same wrong
  // coordinates -- re-applying it after a reindex would refuse identically.
  // So this path fails LOUDLY and names the flag that reconciles the two, which
  // this verb already has: --reindex brackets the run with an index pass.
  var BatchSkipped: Integer:= 0;
  if Applied then
  begin
    var DocViolB: string;
    ApplyDocEditsGuarded(ARes.Edits, not AArgs.NoBackup, BatchSkipped, DocViolB);
    if DocViolB <> '' then Exit(ReportDocDamageRefusal(DocViolB));
  end;

  // v(ADP3 T2): --strip has its own reporting shape (tags/blocks REMOVED),
  // shared by document --project and document-all. v(ADP3 T3d2 D6): routed
  // through the shared ReportStrip -- no location suffix (AScope/AScopeVal
  // name the batch, not a single file).
  if AArgs.DocStrip then
  begin
    Result:= ReportStrip(AArgs, [AScope], [AScopeVal], ARes.TagsRemoved, ARes.BlocksRemoved, ARes.Edits, Applied, '');
    if BatchSkipped = 0 then Exit;
    Writeln(ErrOutput, Format('doc: REFUSED %d edit(s) -- see the lines above; those files keep their text.', [BatchSkipped]));
    Exit(1);
  end;

  if AArgs.AsJson then
  begin
    O:= TJSONObject.Create;
    try
      O.AddPair(AScope, AScopeVal);
      O.AddPair('declCount', TJSONNumber.Create(ARes.DeclCount));
      O.AddPair('docCount' , TJSONNumber.Create(ARes.DocCount ));
      O.AddPair('edits'    , TJSONNumber.Create(Length(ARes.Edits)));
      O.AddPair('applied'  , TJSONBool.Create(Applied));
      O.AddPair('accessorsSkipped', TJSONNumber.Create(ARes.AccessorsSkipped)); // ADP1 T2
      O.AddPair('refused', TJSONNumber.Create(ARes.Refused)); // E-DOC-REFUSE
      // v(PHASE A2): ADDITIVE key. A --json consumer must be able to learn that
      // some sites were refused -- without it the text path reports a refusal
      // and the machine path silently claims success. 0 on every healthy run.
      O.AddPair('staleAnchorsRefused', TJSONNumber.Create(BatchSkipped));
      O.AddPair('staleFactSources', TJSONNumber.Create(Length(AStaleSrc))); // 1.52 FINDOC2: ADDITIVE, 0 on a fresh index
      if AArgs.DocOnlyStale then O.AddPair('onlyStaleWithheld', TJSONNumber.Create(ARes.OnlyStaleWithheld)); // 2.2 DOCREFRESH
      Writeln(O.ToJson);
    finally
      O.Free;
    end;
    if BatchSkipped > 0 then Exit(1);
    Exit(RefusedDeclExit(AArgs, ARes.Refused));
  end;

  if Length(ARes.Edits) = 0 then Writeln(Format('doc: %d public decl(s), nothing to document', [ARes.DeclCount]))
  else if not AArgs.Apply then
  begin
    Writeln(TTextEditApplier.RenderDryRun(ARes.Edits));
    Writeln(Format('doc: %d/%d decl(s), %d edit(s) -- pass --apply to write', [ARes.DocCount, ARes.DeclCount, Length(ARes.Edits)]));
  end
  else Writeln(Format('doc: %d/%d decl(s) documented, %d edit(s) applied%s', [ARes.DocCount, ARes.DeclCount, Length(ARes.Edits), IfThen(AArgs.NoBackup, '', ' (.bak written)')]));
  // ADP1 T2: report the trivial-accessor skip count (shared by document --project / document-all).
  if ARes.AccessorsSkipped > 0 then Writeln(Format('doc: %d trivial accessor(s) skipped (pass --include-accessors to include)', [ARes.AccessorsSkipped]));
  if ARes.Refused > 0 then Writeln(Format('doc: %d declaration(s) REFUSED -- left untouched, their blocks name facts this --db cannot see (see stderr)', [ARes.Refused]));
  ReportOnlyStaleWithheld(AArgs, ARes.OnlyStaleWithheld);
  Result:= RefusedDeclExit(AArgs, ARes.Refused);
  // v(PHASE A2): reported LAST so the counts above still print -- a refusal is
  // partial, not total: the sites whose anchors verified were written.
  if BatchSkipped > 0 then
  begin
    Writeln(Format('doc: REFUSED %d edit(s) -- the declaration is not at the line the index reports. NOTHING was written for those sites. ' +
                   'Re-run with --reindex (it brackets the run with an index pass), or index this scope and re-run.', [BatchSkipped]));
    Result:= 1;
  end;
end; // function

// AutoDocument (project-wide batch): drag-lint document --project <p.dpr/.dproj>
//   [--stubs|--apply|--json|--no-backup|--include-accessors|--reindex] [--db PATH]
// Documents every public decl across the project's compile closure via
// TDocBatch.DocumentProject. Facts-only default; --stubs opts in the all-TODO
// creates. ADP1 T2: trivial Get*/Set* accessors are skipped by default
// (--include-accessors opts back in; see DoDocumentUnit). Dry-run unless
// --apply. Exit 0 on ok, 2 on usage/db error.
// ADP1: --reindex brackets document with index: index (INCREMENTAL: mtime/sha)
// -> document --apply (shifts lines) -> index (re-freshen) to fix the stale-
// index-after-document trap (hover/refs correct immediately after). Only active
// when --apply and --reindex are both given (dry-run --reindex is a no-op).
function DoDocumentProject(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore    ;
  Ok   : Boolean         ;
  Opts : TDocBatchOptions;
  Res  : TDocBatchResult ;
begin
  if not TFile.Exists(AArgs.ProjectPath) then
  begin
    Writeln(Format('Project file not found: %s', [AArgs.ProjectPath]));
    Exit(2);
  end;

  // v(ADP3 T3d2 D7, folded-in minor 4): --strip's engine path never queries
  // the store here either -- TDocBatch.DocumentProject resolves its file
  // list via TClosureResolver.Resolve (takes no AStore at all) and then
  // routes every file through TDocBatch.DocumentUnit's own Store-free Strip
  // branch (see DoDocumentUnit's short-circuit above for the traced proof).
  // The --reindex pre/post steps below are independent of this check --
  // DoIndex takes AArgs, never the Store variable -- so they stay fully
  // active either way; skipping just the DB-exists check and the store open
  // does not require touching them. (The first review round declined this
  // specific extension, citing a --reindex interaction as the obstacle;
  // re-examined and that interaction does not exist -- the two are
  // independent, so the extension is safe and is applied here.)
  if (not AArgs.DocStrip) and (not FileExists(AArgs.DbPath)) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;

  // ADP1: Step 1 (if --reindex + --apply): reindex BEFORE document to ensure
  // --apply works on current line numbers. INCREMENTAL index auto-detects
  // stale/absent files, skips up-to-date, re-parses only those changed.
  // 1.52 FINDOC2: the notes go through EmitNoteLine / EmitStatusLine and the
  // indexer through DoIndexForDoc, so --json stdout stays ONE document.
  if AArgs.DocReindex and AArgs.Apply then
  begin
    EmitNoteLine(AArgs, 'Reindexing (INCREMENTAL): detecting stale/absent files...');
    // Use a copy of AArgs for the index call. ProjectPath is preserved so
    // DoIndex can resolve the project's compilation closure folders.
    var IndexArgs: TArgs := AArgs;
    IndexArgs.IndexAll := False;  // incremental (default)
    IndexArgs.Path := '';  // clear Path; let ProjectPath drive the resolution
    KeepStoredBuild(IndexArgs, AArgs.DbPath);
    var IndexResult := DoIndexForDoc(AArgs, IndexArgs);
    if IndexResult <> 0 then
    begin
      EmitStatusLine(AArgs, 'Reindex before document failed.');
      Exit(IndexResult);
    end;
  end;

  if not AArgs.DocStrip then
  begin
    Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
    if not Ok then Exit(2);
    if DocIndexUnfinished(AArgs, Store) then Exit(1);
    TSharedFacts.ProjectTag:= ProjectTagFor(Store, AArgs.DbPath, AArgs); { D27: the index's recorded project, not its file name }
  end;

  Opts:= Default(TDocBatchOptions);
  { exclude_paths, the OTHER half of ownership -- see TDocBatchOptions.IsExcluded. }
  Opts.IsExcluded:= DocExcludePredicate(AArgs);
  Opts.Stubs:= AArgs.DocStubs;
  Opts.Strip:= AArgs.DocStrip; // v(ADP3 T2): --strip removes engine output instead.
  Opts.IncludeSeeAlso:= AArgs.DocSeeAlso; // ADF T4: --seealso opts in <seealso> crefs.
  Opts.IncludeSince:= AArgs.DocSince;
  Opts.BaseDir:= AArgs.DocBaseDir; // ADF T5: --since opts in the git <since> date.
  Opts.ExtraStores:= OpenExtraStores(AArgs); // multi-db: other resolved --db's searched for callers.
  Opts.MaxReturnCases:= LoadDocMaxReturnCases; // Task 10: manifest docs.max_return_cases cap (default 20 on any load failure).
  Opts.MaxCallers:= LoadDocMaxCallers; // ADP1 T1: manifest docs.max_callers cap (default 5 on any load failure).
  Opts.AccessorTrivialMaxLines:= LoadDocAccessorMaxLines; // ADP1 T2: manifest docs.accessor_trivial_max_lines threshold (default 2, filter ON, on any load failure).
  Opts.ComplexityMin:= LoadDocComplexityMin; // ADP2 T3: manifest docs.complexity_min threshold for the 'Complexity:' line (default 10 on any load failure).
  Opts.Handles:= LoadDocHandlesOptions; // gap 3: manifest docs.dialog_routines / docs.max_handles for the 'Catches:' line.
  Opts.IncludeAccessors:= AArgs.DocIncludeAccessors; // ADP1 T2: --include-accessors disables the trivial-accessor skip for this run.
  Opts.DocumentThirdParty:= AArgs.DocumentThirdParty; // restore the pre-fix whole-closure behaviour, including vendored source.
  Opts.OnlyStale:= AArgs.DocOnlyStale; // 2.2 DOCREFRESH

  // Step 2: document --apply (shifts lines, which makes index stale)
  ResetSourceFilesRead; // v151 DOCU5 (OQ5)
  Res:= TDocBatch.DocumentProject(Store, AArgs.ProjectPath, Opts);
  var Refused: Boolean;
  if RescanTamperedFacts(AArgs, Store, '', Refused) then
  begin
    if Refused then Exit(1);
    ResetSourceFilesRead;
    Res:= TDocBatch.DocumentProject(Store, AArgs.ProjectPath, Opts);
  end;
  var StaleSrc: TArray<string>:= nil; // 1.52 FINDOC2: see ReportDocBatch
  if not AArgs.DocStrip then StaleSrc:= StaleFactSources(Store, '');
  Result:= ReportDocBatch(AArgs, Res, 'project', AArgs.ProjectPath, StaleSrc);

  // ADP1: Step 3 (if --reindex + --apply): reindex AFTER document to re-freshen
  // the index after the line-shifting edits. The index is now consistent with the
  // source files, so hover/lint/LSP work correctly immediately after.
  { 1 = some declarations were refused, the others are written: their lines moved too }
  if AArgs.DocReindex and AArgs.Apply and (Result in [0, 1]) then
  begin
    EmitNoteLine(AArgs, 'Reindexing (INCREMENTAL): refreshing after line-shift edits...');
    var IndexArgs: TArgs := AArgs;
    IndexArgs.IndexAll := False;  // incremental
    IndexArgs.Path := '';  // clear Path; let ProjectPath drive the resolution
    KeepStoredBuild(IndexArgs, AArgs.DbPath);
    var IndexResult := DoIndexForDoc(AArgs, IndexArgs);
    if IndexResult <> 0 then
    begin
      EmitStatusLine(AArgs, 'Reindex after document failed.');
      Exit(IndexResult);
    end;
  end;
end; // function

// AutoDocument (whole-index batch): drag-lint document-all
//   [--stubs|--apply|--json|--no-backup|--include-accessors] [--db PATH]
// Documents every public decl in EVERY indexed unit (no project scope) via
// TDocBatch.DocumentAll. Facts-only default; --stubs opts in the all-TODO
// creates. ADP1 T2: trivial Get*/Set* accessors are skipped by default
// (--include-accessors opts back in; see DoDocumentUnit). Dry-run unless
// --apply. Exit 0 on ok, 2 on usage/db error.
function DoDocumentAll(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore    ;
  Ok   : Boolean         ;
  Opts : TDocBatchOptions;
  Res  : TDocBatchResult ;
begin
  Result:= CheckDocStripStubsConflict(AArgs); // v(ADP3 T2)
  if Result <> 0 then Exit;

  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  if DocIndexUnfinished(AArgs, Store) then Exit(1);
  TSharedFacts.ProjectTag:= ProjectTagFor(Store, AArgs.DbPath, AArgs); { D27: the index's recorded project, not its file name }

  Opts:= Default(TDocBatchOptions);
  { exclude_paths, the OTHER half of ownership -- see TDocBatchOptions.IsExcluded. }
  Opts.IsExcluded:= DocExcludePredicate(AArgs);
  Opts.DocumentThirdParty:= AArgs.DocumentThirdParty; { 1.52 FINDOC: ownRoots for document-all }
  Opts.OwnAnchorDir:= AnchorDirForDb(AArgs.DbPath);
  Opts.Stubs:= AArgs.DocStubs;
  Opts.Strip:= AArgs.DocStrip; // v(ADP3 T2): --strip removes engine output instead.
  Opts.IncludeSeeAlso:= AArgs.DocSeeAlso; // ADF T4: --seealso opts in <seealso> crefs.
  Opts.IncludeSince:= AArgs.DocSince;
  Opts.BaseDir:= AArgs.DocBaseDir; // ADF T5: --since opts in the git <since> date.
  Opts.ExtraStores:= OpenExtraStores(AArgs); // multi-db: other resolved --db's searched for callers.
  Opts.MaxReturnCases:= LoadDocMaxReturnCases; // Task 10: manifest docs.max_return_cases cap (default 20 on any load failure).
  Opts.MaxCallers:= LoadDocMaxCallers; // ADP1 T1: manifest docs.max_callers cap (default 5 on any load failure).
  Opts.AccessorTrivialMaxLines:= LoadDocAccessorMaxLines; // ADP1 T2: manifest docs.accessor_trivial_max_lines threshold (default 2, filter ON, on any load failure).
  Opts.ComplexityMin:= LoadDocComplexityMin; // ADP2 T3: manifest docs.complexity_min threshold for the 'Complexity:' line (default 10 on any load failure).
  Opts.Handles:= LoadDocHandlesOptions; // gap 3: manifest docs.dialog_routines / docs.max_handles for the 'Catches:' line.
  Opts.IncludeAccessors:= AArgs.DocIncludeAccessors; // ADP1 T2: --include-accessors disables the trivial-accessor skip for this run.
  Opts.OnlyStale:= AArgs.DocOnlyStale; // 2.2 DOCREFRESH
  TSharedFacts.MigrateLegacyPure:= AArgs.DocMigratePure; // 2026-09-23: --migrate-pure regenerates a stored legacy `Pure` line.
  ResetSourceFilesRead; // v151 DOCU5 (OQ5)
  Res:= TDocBatch.DocumentAll(Store, Opts);
  var Refused: Boolean;
  if RescanTamperedFacts(AArgs, Store, '', Refused) then
  begin
    if Refused then Exit(1);
    ResetSourceFilesRead;
    Res:= TDocBatch.DocumentAll(Store, Opts);
  end;
  // 1.52 FINDOC2: see ReportDocBatch. --strip reads no facts, so nothing is stale.
  var StaleSrc: TArray<string>:= nil;
  if not AArgs.DocStrip then StaleSrc:= StaleFactSources(Store, '');
  Result:= ReportDocBatch(AArgs, Res, 'scope', 'all', StaleSrc);
end; // function

// v(ADP3 T2): `document --qname X --strip` -- strips the doc region(s)
// immediately above X's own declaration line(s) (TDocStripper.
// StripSymbolRegion), leaving every other declaration's doc region in the
// same file untouched. v(ADP3 T3d2 D6): reports through the shared
// ReportStrip -- same shape as the batch-mode strip branches: 'stripped: N
// tags, M blocks in <file>'.
// v(ADP3 T3d2 D8): AArgs.QName can resolve to MORE than one TSymbol row -- an
// overloaded routine shares one qualified name across every overload. Using
// Syms[0] alone used to strip only the FIRST overload's region, silently
// leaving every other overload's markers on disk (`--apply` writes N blocks,
// `--strip` removed one -- a broken round-trip invariant). Fixed by stripping
// EVERY matching declaration's own region -- each is independently located by
// ITS OWN StartLine -- rather than refusing on ambiguity, the other
// acceptable fix the register offered: refusing would have left the user
// with no way to strip an overloaded routine via --qname at all, only the
// coarser --unit, and is unnecessary here -- confirmed against the real
// ORM3 index that FindSymbolsByQualifiedName never splits one declaration's
// interface half and implementation half into separate rows (both live on
// one row, in StartLine/EndLine and ImplStartLine/ImplEndLine), so
// Length(Syms) > 1 reliably means genuinely distinct declarations, never an
// artifact of how one declaration is stored.
// v(ADP3 T3d2 D8 review round 1, CRITICAL 1): the naive version of "strip
// every match" UNIONED every symbol's edits with no de-duplication. Two
// DIFFERENT declaration lines could resolve to the exact SAME physical doc
// region: StripSymbolRegion's gap window ([ADeclLine-2, ADeclLine-1]) did
// not verify the intervening line was blank, so for two overloads on
// CONSECUTIVE lines (the ordinary back-to-back overload idiom -- 311 such
// pairs measured in the real ORM3 index) an engine-owned block above the
// FIRST of the pair was claimed by BOTH rows, producing two IDENTICAL
// tekDeleteLines edits. TTextEditApplier.Apply has no overlap detection --
// applying the same delete twice removes whatever shifted up into the freed
// range on the second pass, i.e. the declaration itself. Fixed by
// de-duplicating on the RESOLVED REGION (StripSymbolRegion's new
// ARegionStartLine out param), not on the symbol or its StartLine: only the
// first symbol to reach a given region contributes its edits and counts:
// every later symbol resolving to the SAME region is skipped outright, so
// the same physical lines can never be queued for deletion twice.
// v(ADP3 T3j, register S1 + its review round 1): the past tense above is
// deliberate. StripSymbolRegion no longer carries its own copy of the window --
// it reads the SHARED DocRegionFitsDecl (DRagLint.Core.Model), the same
// predicate `document --apply`'s FindDocRegionAbove reads, and this function now
// supplies the file's symbol StartLines so that predicate's
// intervening-declaration guard is live rather than vacuous.
//
// That closes the SIBLING defect -- a doc block above a documented declaration X
// claimed by an UNDOCUMENTED declaration Y on the next line and deleted as if it
// were Y's -- and, as a side effect, makes the consecutive-overload collision
// described above unreachable too: for two overloads on consecutive lines N and
// N+1, evaluating the second finds the FIRST overload's own declaration line N
// inside the gap, so the region is refused, RegionLo comes back 0, and the
// symbol is skipped by the no-region-found Continue below rather than by the
// de-duplication.
//
// The de-duplication is KEPT: it is the applier's only protection against a
// duplicate delete, StripSymbolRegion is not its only conceivable source (two
// index rows sharing one StartLine would still collide), and on a code path
// that deletes lines from a user's source, belt AND braces is the right call.
// Both remain pinned -- run_doc_p3_strip_collision.ps1 for the collision,
// run_doc_p3_strip_wrongsymbol.ps1 for the wrong-symbol claim and for the
// apply/strip agreement table.
// A name that lies in several files never comes here: the caller refuses it (2.9, NamesakeRefusal).
function DoDocumentStripQName(const AArgs: TArgs; const AStore: ISymbolStore): Integer;
var
  Syms          : TArray<TSymbol>  ;
  Sym           : TSymbol          ;
  Path          : string           ;
  OneRes        : TStripResult     ;
  RegionLo      : Integer          ;
  RegionHi      : Integer          ;
  SeenLo        : TArray<Integer>  ; // v(ADP3 T3d2 D8 review, Critical 1): every region already accumulated, this file only
  SeenHi        : TArray<Integer>  ;
  AlreadySeen   : Boolean          ;
  K             : Integer          ;
  TagsSum       : Integer          ;
  BlocksSum     : Integer          ;
  AllEdits      : TArray<TTextEdit>;
  Applied       : Boolean          ;
  FileSyms      : TArray<TSymbol>  ; // v(ADP3 T3j review round 1): EVERY symbol in Path, for the shared attribution predicate
  SymStartLines : TArray<Integer>  ;
begin
  Syms:= AStore.FindSymbolsByQualifiedName(AArgs.QName);
  if Length(Syms) = 0 then
  begin
    Writeln(Format('symbol not found: %s', [AArgs.QName]));
    Exit(1);
  end;

  Path:= AStore.GetFilePath(Syms[0].FileId);
  if (Path = '') or (not TFile.Exists(Path)) then
  begin
    Writeln(Format('symbol not found: %s', [AArgs.QName]));
    Exit(1);
  end;

  // v(ADP3 T3j review round 1): every symbol's StartLine in Path, sorted
  // ascending -- byte-for-byte the same preparation TDocumenter.ExistingDocFor
  // does before calling FindDocRegionAbove, so `--strip` attributes a doc region
  // to a declaration by exactly the rule `--apply` used to claim it.
  //
  // It MUST be FindSymbolsByFile, not the Syms above. Syms holds only the
  // symbols sharing AArgs.QName, and the defect this closes is a doc block
  // above a DIFFERENTLY-NAMED neighbour (documented Alpha, undocumented Beta on
  // the next line). Alpha's StartLine is absent from Syms, so passing Syms would
  // leave the intervening-declaration test vacuous and reintroduce the very
  // defect -- while looking correct. The predicate needs EVERY declaration in
  // the file, which is what makes it agree with the write path.
  FileSyms:= AStore.FindSymbolsByFile(Path);
  SetLength(SymStartLines, Length(FileSyms));
  for K:= 0 to High(FileSyms) do SymStartLines[K]:= FileSyms[K].StartLine;
  TArray.Sort<Integer>(SymStartLines);

  // v(ADP3 T3j review round 2, folded 5): an EMPTY result here is not possible
  // by construction -- Syms is non-empty and every symbol in it lives in Path,
  // so Path must contain at least those declarations. If it ever IS empty, the
  // only plausible cause is a path-normalization or casing mismatch between
  // GetFilePath's spelling and FindSymbolsByFile's lookup, and the consequence
  // is that StripSymbolRegion silently falls back to its NARROWER blank-line
  // rule -- it still fails closed (it never deletes more), but a user would see
  // `--strip` quietly decline a block `--apply` had just written, with nothing
  // explaining why. Say so instead of degrading in silence.
  // Gated on text mode, matching this function's own `note:` line below and
  // DoDocumentUnit's AccessorsSkipped notice: a bare Writeln here would emit a
  // non-JSON line BEFORE ReportStrip's JSON object under --json, breaking every
  // consumer that pipes the whole stream through a parser -- including
  // run_doc_p3_strip_collision.ps1, which does exactly that. Caught in
  // self-review; the human sentence is text-mode-only, the same convention the
  // rest of this function follows.
  if (not AArgs.AsJson) and (Length(SymStartLines) = 0) then
    Writeln(Format('warning: no indexed symbols found for %s -- strip will use its narrower blank-line gap rule; reindex if a doc block is unexpectedly left in place.', [Path]));

  TagsSum       := 0;
  BlocksSum     := 0;
  AllEdits      := nil;
  SeenLo        := nil;
  SeenHi        := nil;
  for Sym in Syms do
  begin
    OneRes:= TDocStripper.StripSymbolRegion(Path, Sym.StartLine, RegionLo, RegionHi, SymStartLines);
    if RegionLo = 0 then Continue; // no doc region found above this decl at all

    // CRITICAL 1: skip a symbol whose (RegionLo, RegionHi) was already
    // processed by an earlier symbol in this same loop -- two different
    // StartLines resolving to the identical physical region is exactly the
    // consecutive-overload collision the review round found, and applying
    // its edits twice is what corrupted live source.
    AlreadySeen:= False;
    for K:= 0 to High(SeenLo) do
      if (SeenLo[K] = RegionLo) and (SeenHi[K] = RegionHi) then
      begin
        AlreadySeen:= True;
        Break;
      end;
    if AlreadySeen then Continue;
    SeenLo:= SeenLo + [RegionLo];
    SeenHi:= SeenHi + [RegionHi];

    Inc(TagsSum  , OneRes.TagsRemoved  );
    Inc(BlocksSum, OneRes.BlocksRemoved);
    AllEdits:= AllEdits + OneRes.Edits;
  end;

  Applied:= AArgs.Apply and (Length(AllEdits) > 0);
  if Applied then ApplyKept(AllEdits, not AArgs.NoBackup);

  Result:= ReportStrip(AArgs, ['qname', 'file'], [AArgs.QName, Path], TagsSum, BlocksSum,
    AllEdits, Applied, ' in ' + Path, {ASkippedCount=}0);
end; // function

function DoDocForget(const AArgs: TArgs): Integer;
var
  Opts   : TDocForgetOptions;
  Files  : TArray<string>;
  F      : string;
  Raw    : TBytes;
  Text   : string;
  NewText: string;
  Err    : string;
  Stats  : TDocForgetStats;
  Totals : TDocForgetStats;
  Changed: Integer;
begin
  if (AArgs.DocForgetScope = '') or not DocForgetFiles(AArgs.DocForgetScope, Files) then
  begin
    Writeln(ErrOutput, 'Usage: drag-lint doc-forget --scope <file.pas|dir> (--project <Tag> [--rename <Tag>=<New>] | --untagged | --list-tags) [--apply|--no-backup]');
    if AArgs.DocForgetScope <> '' then Writeln(ErrOutput, Format('ERROR: --scope not found: %s', [AArgs.DocForgetScope]));
    Exit(2);
  end;
  if AArgs.DocForgetList then
  begin
    DocForgetListTags(Files);
    Exit(0);
  end;
  Err:= DocForgetOptions(AArgs, Opts);
  if Err <> '' then
  begin
    Writeln(ErrOutput, Err);
    Exit(2);
  end;

  Totals := Default(TDocForgetStats);
  Changed:= 0;
  var Paths: TArray<string>:= nil;
  var Olds: TArray<TBytes>:= nil;
  var News: TArray<TBytes>:= nil;
  for F in Files do
  begin
    Raw    := TSourceFile.ReadAllBytes(F);
    var Fmt: TTextFileFormat:= TTextFileFormat.Decode(Raw, Text, F);
    if Fmt.Foreign <> '' then
    begin
      Writeln(ErrOutput, F, ': ', Fmt.Foreign);
      Continue;
    end;
    if Fmt.Loses then
    begin { a stray byte: the ANSI view keeps every byte }
      Fmt.Encoding:= TSourcePage.Machine;
      Fmt.Preamble:= nil;
      Fmt.Loses   := False;
      Text        := TSourcePage.ByteText(Raw);
    end;
    NewText:= DRagLint.Doc.ProjectTags.ForgetTags(Text, Opts, Stats);
    if NewText = Text then Continue;
    Inc(Changed);
    Inc(Totals.TagsRemoved   , Stats.TagsRemoved   );
    Inc(Totals.TagsRenamed   , Stats.TagsRenamed   );
    Inc(Totals.EntriesDropped, Stats.EntriesDropped);
    Inc(Totals.LinesDropped  , Stats.LinesDropped  );
    Writeln(Format('%s: %d tag(s) removed, %d renamed, %d entr(y/ies) dropped, %d line(s) dropped',
      [F, Stats.TagsRemoved, Stats.TagsRenamed, Stats.EntriesDropped, Stats.LinesDropped]));
    if AArgs.Apply then
    begin
      Paths:= Paths + [F];
      Olds := Olds + [Raw];
      News := News + [Fmt.Encode(NewText, F)];
    end;
  end;
  WriteFilesWhole(Paths, Olds, News, not AArgs.NoBackup);
  Writeln(Format('doc-forget: %d of %d file(s) %s; %d tag(s) removed, %d renamed, %d entr(y/ies) dropped, %d line(s) dropped',
    [Changed, Length(Files), if AArgs.Apply then 'rewritten' else 'would change -- pass --apply to write',
     Totals.TagsRemoved, Totals.TagsRenamed, Totals.EntriesDropped, Totals.LinesDropped]));
  Result:= 0;
end; // function

// v220 AIDESC3: `document --qname X --describe-in-remarks <bundle> [--apply] [--no-backup] [--db PATH]` -- writes or
// replaces the labelled <ai-description> element in X's doc block (DRagLint.Ai.Remarks). No model call; exit 0 written /
// dry run / unchanged, 1 nothing can be placed, 2 refused (layer off, unusable bundle, other symbol, not --qname).
function DoDocumentDescribeInRemarks(const AArgs: TArgs): Integer;
var
  Desc  : TAiBundleDescription;
  Err   : string;
  Edit  : TTextEdit;
  Path  : string;
  Source: string;
  Ok    : Boolean;
begin
  Result:= 2;
  Ok:= False;
  Edit:= Default(TTextEdit);
  if (AArgs.QName = '') or (AArgs.DocUnit <> '') or (AArgs.ProjectPath <> '') or AArgs.DocStrip then
    Err:= AI_REMARKS_FLAG + ' works on one symbol: drag-lint document --qname <Foo.TBar.Baz> ' + AI_REMARKS_FLAG +
      ' <bundle> [--apply] [--no-backup] [--db PATH] (not with --unit, --project or --strip)'
  else
    Err:= AiRemarksRefusal;
  if (Err = '') and ReadAiBundleDescription(ExpandFileName(AArgs.DocDescribeBundle), Desc, Err) and
    not AiRemarksTargetMatches(Desc.TargetQName, AArgs.QName) then
    Err:= Format('the bundle describes %s, not %s: describe a chart about %s', [Desc.TargetQName, AArgs.QName, AArgs.QName]);
  if (Err = '') and not FileExists(AArgs.DbPath) then
    Err:= 'database not found: ' + AArgs.DbPath;
  var Store: ISymbolStore:= nil;
  if Err = '' then
    Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if (Err <> '') or not Ok then
  begin
    if Err <> '' then Writeln(ErrOutput, 'document: ' + Err);
    Exit;
  end;
  Result:= 1;
  var Syms:= Store.FindSymbolsByQualifiedName(AArgs.QName);
  Path:= if Length(Syms) > 0 then Store.GetFilePath(Syms[0].FileId) else '';
  Err:= NamesakeRefusal(Store, AArgs.QName, Syms);
  if Err <> '' then
    Result:= 2
  else if (Path = '') or not TFile.Exists(Path) then
    Err:= 'symbol not found: ' + AArgs.QName
  else
  begin
    TTextFileFormat.Decode(TSourceFile.ReadAllBytes(Path), Source, Path);
    if not PlanAiRemarksEdit(Path, Source, Syms[0].StartLine, Desc, Edit, Err) and (Err = '') then
      Err:= 'nothing to place';
  end;
  if Err <> '' then
  begin
    Writeln(ErrOutput, 'document: ' + Err);
    Exit;
  end;
  Result:= 0;
  var Current:= string.Join(#13#10, Copy(Source.Replace(#13#10, #10).Split([#10]), Edit.Line - 1, Edit.EndLine - Edit.Line + 1));
  if Current = Edit.Text then
    Writeln(Format('describe-in-remarks: %s already holds this AI description (%s) -- unchanged', [AArgs.QName, Path]))
  else if not AArgs.Apply then
  begin
    Writeln(TTextEditApplier.RenderDryRun([Edit]));
    Writeln(Format('describe-in-remarks: AI lines for %s in %s -- pass --apply to write', [AArgs.QName, Path]));
  end
  else if ApplyKept([Edit], not AArgs.NoBackup) = 0 then
  begin
    Writeln(ErrOutput, 'document: ' + Path + ' changed while planning; reindex and run again');
    Result:= 1;
  end
  else
    Writeln(Format('describe-in-remarks: wrote the AI lines for %s in %s%s', [AArgs.QName, Path, IfThen(AArgs.NoBackup, '', ' (.bak written)')]));
end;

{ --unit takes a unit name as well as a path. Everything below works on a path, so the name becomes one here, once. A name the
  index cannot place is said, not answered with '0 public decl(s)'. False = refused, the message is out. }
function UnitNameToPath(var pArgs: TArgs): Boolean;
begin
  if not FileExists(pArgs.DbPath) then
  begin
    Writeln(ErrOutput, Format('document: %s is no file, and there is no index to look the name up in: %s', [pArgs.DocUnit, pArgs.DbPath]));
    Exit(False);
  end;
  var Store: ISymbolStore:= OpenReadOnlyStore(pArgs.DbPath, Result);
  if not Result then Exit;
  var Target: TWriteTarget:= ResolveWriteTarget(Store, pArgs.DocUnit);
  Result:= Target.Error = '';
  if Result then pArgs.DocUnit:= Target.Path
  else Writeln(ErrOutput, 'document: ' + Target.Error);
end;

function DoDocument(const AArgs: TArgs): Integer;
var
  Store  : ISymbolStore                         ;
  Res    : DRagLint.Doc.Document.TDocumentResult;
  Ok     : Boolean                              ;
  O      : TJSONObject                          ;
  Applied: Boolean                              ;
begin
  if (AArgs.DocUnit <> '') and (ExtractFilePath(AArgs.DocUnit.Replace('/', '\')) = '') and not FileExists(AArgs.DocUnit) then
  begin
    var Named: TArgs:= AArgs;
    if not UnitNameToPath(Named) then Exit(2);
    Exit(DoDocument(Named)); { the path holds a folder, so this happens once }
  end;
  if AArgs.DocCheckExamples then Exit(DoCheckExamples(AArgs, IfdefProjectFile(AArgs, AArgs.DbPath)));
  Result:= CheckDocStripStubsConflict(AArgs);
  if Result <> 0 then Exit;
  { 2.3 SMALL23A: document never opens a library index (OpenExtraStores reads extra --db only); say so instead of ignoring the flag silently. }
  if (Length(AArgs.LibraryDbs) > 0) and not ((Length(AArgs.LibraryDbs) = 1) and SameText(AArgs.LibraryDbs[0], 'none')) then
    Writeln(ErrOutput, 'document: WARNING: --library-db is ignored: document reads only the --db index(es) and never opens a library index ' +
      '(a call or type the project index cannot resolve is judged from that index alone; give a second --db to add another project index).');
  TSharedFacts.MigrateLegacyPure:= AArgs.DocMigratePure; { all three forms route through here }

  if AArgs.ProjectPath <> '' then Exit(DoDocumentProject(AArgs));
  if AArgs.DocUnit <> '' then Exit(DoDocumentUnit(AArgs));
  if AArgs.QName = '' then
  begin
    Writeln('Usage: drag-lint document (--qname X | --unit F | --project P) [--stubs|--strip|--only-stale|--apply|--json|--no-backup] [--db PATH]');
    Exit(2);
  end;
  if AArgs.DocOnlyStale then
  begin
    Writeln('ERROR: --only-stale is a batch refresh: use it with --unit, --project or document-all, not --qname.');
    Exit(2);
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  if DocIndexUnfinished(AArgs, Store) then Exit(1);
  TSharedFacts.ProjectTag:= ProjectTagFor(Store, AArgs.DbPath, AArgs); { D27: the index's recorded project, not its file name }

  { 2.9 WRITEPATH29: BuildFor documents every overload of the name; in two files they are two units, not overloads }
  var Several: string:= NamesakeRefusal(Store, AArgs.QName, Store.FindSymbolsByQualifiedName(AArgs.QName));
  if Several <> '' then
  begin
    Writeln(ErrOutput, 'document: ' + Several);
    Exit(2);
  end;

  if AArgs.DocStrip then Exit(DoDocumentStripQName(AArgs, Store)); // v(ADP3 T2)

  ResetSourceFilesRead; // 152b DOCU: see StaleFactSources
  Res:= DRagLint.Doc.Document.TDocumenter.BuildFor(Store, AArgs.QName, LoadDocHandlesOptions, AArgs.DocSeeAlso,
    AArgs.DocSince, AArgs.DocBaseDir, OpenExtraStores(AArgs), LoadDocMaxReturnCases, LoadDocMaxCallers,
    LoadDocComplexityMin); // gap 3: manifest docs.dialog_routines / max_handles for 'Catches:'. ADF T5: --since (git <since> date) + --base-dir repo root; multi-db: other resolved --db's searched for callers; Task 10: manifest docs.max_return_cases cap; ADP1 T1: manifest docs.max_callers cap; ADP2 T3: manifest docs.complexity_min threshold.

  var Refused: Boolean;
  if (Res.Action <> DRagLint.Doc.Document.daNotFound) and RescanTamperedFacts(AArgs, Store, Res.FilePath, Refused) then // v151 DOCU5 (OQ5)
  begin
    if Refused then Exit(1);
    ResetSourceFilesRead;
    Res:= DRagLint.Doc.Document.TDocumenter.BuildFor(Store, AArgs.QName, LoadDocHandlesOptions, AArgs.DocSeeAlso,
      AArgs.DocSince, AArgs.DocBaseDir, OpenExtraStores(AArgs), LoadDocMaxReturnCases, LoadDocMaxCallers,
      LoadDocComplexityMin);
  end;
  if Res.Action = DRagLint.Doc.Document.daNotFound then
  begin
    Writeln(Format('symbol not found: %s', [AArgs.QName]));
    Exit(1);
  end;
  { 152b DOCU: as DoDocumentUnit -- facts read from a callee file rewritten since indexing are refused. }
  var StaleQ: TArray<string>:= StaleFactSources(Store, Res.FilePath);
  if Length(StaleQ) > 0 then Exit(ReportStaleFactSources(StaleQ, AArgs.DbPath));

  Applied:= AArgs.Apply and (Length(Res.Edits) > 0);
  if Applied then
  begin
    var Skipped: Integer:= 0;
    var DocViolQ: string;
    ApplyDocEditsGuarded(Res.Edits, not AArgs.NoBackup, Skipped, DocViolQ);
    if DocViolQ <> '' then Exit(ReportDocDamageRefusal(DocViolQ));
    // v(PHASE A2 + D-2): THE filed case -- two --qname applies in a row against
    // one class, no reindex between them. See ReindexAfterStaleAnchor.
    if Skipped > 0 then
    begin
      Store:= nil; // release the read-only handle before the indexer writes
      if not ReindexAfterStaleAnchor(AArgs, Res.FilePath) then Exit(1);
      Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
      if not Ok then Exit(2);
      { 152b DF O16d: the run-level Doc.Facts / ComputeCoveredBy memos are keyed by
        store pointer, and the reopened store may reuse the freed one's address. }
      ClearDocFactsMemos;
      Res:= DRagLint.Doc.Document.TDocumenter.BuildFor(Store, AArgs.QName, LoadDocHandlesOptions, AArgs.DocSeeAlso,
        AArgs.DocSince, AArgs.DocBaseDir, OpenExtraStores(AArgs), LoadDocMaxReturnCases,
        LoadDocMaxCallers, LoadDocComplexityMin);
      Skipped:= 0;
      if Length(Res.Edits) > 0 then
      begin
        var DocViolQ2: string;
        ApplyDocEditsGuarded(Res.Edits, not AArgs.NoBackup, Skipped, DocViolQ2);
        if DocViolQ2 <> '' then Exit(ReportDocDamageRefusal(DocViolQ2));
      end;
      if Skipped > 0 then Exit(ReportStaleAnchorRefusal(Skipped));
    end;
  end;

  if AArgs.AsJson then
  begin
    O:= TJSONObject.Create;
    try
      O.AddPair('qname', Res.QName   );
      O.AddPair('file' , Res.FilePath);
      O.AddPair('line', TJSONNumber.Create(Res.Line));
      // daNotFound already returned above (text + exit 1) before this --json
      // block, so it can never reach here; the else is a defensive fallback for
      // an unexpected action value, NOT a reachable 'not_found' result.
      // v(ADP3 T3k, register D1) -- JSON CONTRACT NOTE for `document --json`.
      // 'action' gained a fifth value, "removed", for the case where the engine
      // DELETES a doc comment outright (an entirely engine-owned block whose
      // facts have all decayed) and reinserts nothing. That case previously
      // reported "extended", so a consumer reading --json could not tell a
      // repair from a removal, which are opposite outcomes for anyone deciding
      // whether a diff needs review. This is ADDITIVE in the same sense the
      // --strip fields are (see ReportStrip's contract note ~6734): no key is
      // removed or renamed and no other value changes meaning, but a consumer
      // that switches on 'action' and treats an unrecognized value as an error
      // WILL see the new one, so it is a contract change and is called that.
      // "edits":1 with "action":"removed" is the deletion shape.
      case Res.Action of
        DRagLint.Doc.Document.daCreated  : O.AddPair('action', 'created'  );
        DRagLint.Doc.Document.daExtended : O.AddPair('action', 'extended' );
        DRagLint.Doc.Document.daRemoved  : O.AddPair('action', 'removed'  );
        DRagLint.Doc.Document.daUnchanged: O.AddPair('action', 'unchanged');
        else O.AddPair('action', 'unknown' );
      end;
      if Res.Refused <> '' then O.AddPair('refused', Res.Refused); // E-DOC-REFUSE
      O.AddPair('edits', TJSONNumber.Create(Length(Res.Edits)));
      O.AddPair('applied', TJSONBool.Create(Applied));
      Writeln(O.ToJson);
    finally
      O.Free;
    end; // try
    Exit(RefusedDeclExit(AArgs, Ord(Res.Refused <> '')));
  end; // if

  if Res.Refused <> '' then Writeln('doc: ' + Res.Refused) // E-DOC-REFUSE: unchanged on purpose, not "up to date"
  else if Res.Action = DRagLint.Doc.Document.daUnchanged then Writeln('doc: up to date (no change)')
  else if not AArgs.Apply then
  begin
    Writeln(TTextEditApplier.RenderDryRun(Res.Edits));
    Writeln(Format('doc: %d edit(s) -- pass --apply to write', [Length(Res.Edits)]));
  end
  else Writeln(Format(
      'doc: %s -- %d edit(s) applied%s',
      // v(ADP3 T3k, register D1): the human sentence is built HERE, separately
      // from the --json 'action' a few lines above, so both had to learn the new
      // value -- asserting one proves nothing about the other, and the runner
      // pins both. The old two-way IfThen said 'extended' for everything that
      // was not 'created', which is precisely how a REMOVAL came to be announced
      // as a repair. A case expression, so a future member cannot silently
      // inherit 'extended' the way daRemoved did.
      [DocActionWord(Res.Action), Length(Res.Edits), IfThen(AArgs.NoBackup, '', ' (.bak written)')]));
  Result:= RefusedDeclExit(AArgs, Ord(Res.Refused <> ''));
end; // function

// v0.61: drag-lint lint-all [--db <index.sqlite>] [--project <.dproj>]
//   [--disable id,...] [--output <report.txt>] [--json]
// Batch lint runner: runs ALL per-file AST rules over every indexed .pas file,
// then all project-wide rules, and writes a consolidated report.
// --project scopes BOTH passes to that project's compile closure.
// Exit 1 if any findings, 0 if none, 2 on usage error (including a --project
// that resolves to no source files at all).
{ `exceptions-sync` -- materialise the project's derived exception classes.

  OWNER RULING 2026-08-30 (session 52), option (iii): this is a VERB, not a
  fix-it. The reasoning is the owner's and is better than the one the plan
  argued: "fix-it is an IDE command", and an IDE fix-it is per-finding,
  per-file, at a cursor. This reads the WHOLE project's harvested messages and
  writes ONE unit, which is not that shape. The call-site rewrite is the part
  that genuinely is a fix-it, and it stayed in `lint --fix`.

  It walks the project the way lint-all does -- same DB resolution, same config,
  same ownRoots scope, same exclude_paths -- and then runs NO rules:
  TLinter.HarvestFile parses and harvests, nothing else. Reusing DoLintAll
  instead would execute 114 tree-sitter queries and every AST check per file to
  produce findings this verb discards.

  DRY RUN IS THE DEFAULT. --apply is what writes, and both paths build the same
  TExcSyncPlan, so the preview cannot disagree with the write. }
function DoExceptionsSync(const AArgs: TArgs): Integer;
var
  Dbs      : TArray<string>              ;
  ProjectDb: string                      ;
  Store    : ISymbolStore                ;
  LibStore : ISymbolStore                ;
  Linter   : DRagLint.Lint.Linter.TLinter;
  Fid      : Int64                       ;
  PasPath  : string                      ;
  FilePaths: TArray<string>              ;
  UnitPath : string                      ;
  UnitPaths: TArray<string>              ; { every indexed file of the exceptions unit's name }
  UnitText : string                      ;
  UnitFmt  : TTextFileFormat             ; { encoding and BOM of UnitText }
  Plan     : TExcSyncPlan                ;
  All      : TArray<TExcEntry>           ;
  RootUnit : string                      ;
  Created  : Boolean                     ;
  I        : Integer                     ;
begin
  if not ExplicitDbsExist(AArgs, 'exceptions-sync') then Exit(2);
  Dbs:= ResolveConsumerDbs(AArgs);
  { The project store, never the platform library: this verb WRITES a unit
    from what it harvests, and the library's raise sites are the RTL's. }
  ProjectDb:= FirstProjectDb(AArgs, Dbs);
  if ProjectDb = '' then
  begin
    EmitStatusLine(AArgs, 'ERROR: no drag-lint index found. Pass --db <index.sqlite> or build the index first.');
    Exit(2);
  end;

  var Cfg: TLintConfig:= LoadLintConfig(AArgs);
  { The OFF switch, and it must be LOUD rather than a silent exit 0: a user who
    ran this expecting a unit and got nothing needs to be told it is the config
    and not a crash. Same reasoning as lint-all naming what it skipped. }
  if Cfg.ExceptionsUnit = '' then
  begin
    { --json still gets a DOCUMENT here. An early exit that prints prose in json
      mode is the shape that breaks a caller: it parses fine right up to the one
      case it most needs to detect. }
    if AArgs.AsJson or SameText(AArgs.Format, 'json') then
    begin
      var JOff: TJSONObject:= TJSONObject.Create;
      try
        JOff.AddPair('configured', TJSONBool.Create(False));
        JOff.AddPair('applied'   , TJSONBool.Create(False));
        JOff.AddPair('changed'   , TJSONBool.Create(False));
        JOff.AddPair('added'     , TJSONArray.Create);
        JOff.AddPair('reason', 'no "exceptions" block in the lint config -- the feature is off');
        Writeln(JsonDocText(JOff));
      finally
        JOff.Free;
      end;
      Exit(0);
    end;
    Writeln('exceptions-sync: this project has no "exceptions" block in its lint config, so the feature is off.');
    Writeln('exceptions-sync: add one to drag-lint-lint.json to opt in. An empty block is enough, and names');
    Writeln('exceptions-sync: the unit ' + DEFAULT_EXCEPTIONS_UNIT + ' by default.');
    Exit(0);
  end;

  { READ-ONLY (D24): exceptions-sync writes the exceptions UNIT, never the
    index. OpenReadOnlyStore notes freshness itself and replaces the silent
    Migrate with the actionable stale-schema message. }
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(ProjectDb, RoOk);
  if not RoOk then Exit(2);
  var LibDb: string:= ResolveLibraryDb(AArgs);
  var LibWhy: string;
  LibStore:= OpenLibraryStoreIfCurrent(LibDb, LibWhy); { nil on a stale schema -- see the helper }
  if LibWhy <> '' then EmitStatusLine(AArgs, 'WARNING: ' + LibWhy);

  var Own: TOwnRoots:= TOwnRoots.Load(LintAnchorDir(AArgs, ProjectDb));
  if Own.Error <> '' then
  begin
    EmitStatusLine(AArgs, 'ERROR: ' + Own.Error);
    Exit(2);
  end;

  { Same scope decisions as lint-all, in the same order: exclude_paths first,
    then ownership. A vendored tree's raise messages are not this project's
    exception classes, and generating classes for them would be the same
    category error as reporting lint findings on them. }
  FilePaths:= nil;
  UnitPath := '';
  UnitPaths:= nil;
  for Fid in Store.GetAllFileIds do
  begin
    PasPath:= Store.GetFilePath(Fid);
    if not (SameText(ExtractFileExt(PasPath), '.pas') or SameText(ExtractFileExt(PasPath), '.dpr')) then Continue;
    if not TFile.Exists(PasPath) then Continue;
    if Cfg.IsPathExcluded(PasPath) then Continue;
    if not Own.IsOurs(PasPath) then Continue;
    { the exceptions unit itself is a TARGET, never a source of raises }
    if SameText(TPath.GetFileNameWithoutExtension(PasPath), Cfg.ExceptionsUnit) then
      begin
        UnitPath := PasPath;
        UnitPaths:= UnitPaths + [PasPath];
        Continue;
      end;
    FilePaths:= FilePaths + [PasPath];
  end;
  if Length(UnitPaths) > 1 then
  begin
    { 2.9 WRITEPATH29: the last one read used to be written }
    EmitStatusLine(AArgs, Format('ERROR: exceptions-sync: the index holds %d units named %s: %s -- nothing written; run it on the ' +
      'project that owns one of them, or exclude the other (exclude_paths)', [Length(UnitPaths), Cfg.ExceptionsUnit, string.Join(', ', UnitPaths)]));
    Exit(2);
  end;

  Linter:= DRagLint.Lint.Linter.TLinter.Create(AArgs.RulesDir);
  try
    Linter.ExceptionsUnit:= Cfg.ExceptionsUnit;
    for I:= 0 to High(FilePaths) do Linter.HarvestFile(FilePaths[I]);

    Created := False;
    UnitText:= '';
    if UnitPath <> '' then UnitFmt:= TTextFileFormat.ReadFile(UnitPath, UnitText)
    else
    begin
      { No such unit in the index. Create it at the project's own root, so it
        compiles through the project-folder search path without anyone having to
        edit the .dproj. Announced, never silent: a generated file appearing in
        an unexpected folder is how this feature loses a day. }
      var Dest: string:= '';
      if Length(Own.Roots) > 0 then Dest:= Own.Roots[0];
      if Dest = '' then Dest:= LintAnchorDir(AArgs, ProjectDb);
      { LAST RESORT, and it is reached in practice: a folder-scoped index with
        no drag-lint-project.json has no ownRoots, and LintAnchorDir returns ''
        when it cannot name one -- TPath.Combine then raises 'Path is empty' and
        the whole verb dies with exit 3. The project's own source is the honest
        answer, so put the unit beside the first file we actually scanned. }
      if (Dest = '') and (Length(FilePaths) > 0) then Dest:= ExtractFileDir(FilePaths[0]);
      if Dest = '' then
      begin
        EmitStatusLine(AArgs, 'ERROR: cannot decide where to create ' + Cfg.ExceptionsUnit +
          '.pas -- the index has no ownRoots, no anchor directory and no scanned files.');
        Exit(2);
      end;
      UnitPath:= TPath.Combine(Dest, Cfg.ExceptionsUnit + '.pas');
      Created:= True;
    end;

    Plan.Existing:= ParseExceptionBlock(UnitText);
    PlanExceptionEntries(Plan.Existing, Linter.ExcSites, Linter.ExcCandidates,
      { Is this name already a real type anywhere the project can see? Point
        lookups, project index first and the library second, which is the order
        every other consumer uses. }
      function (AName: string): Boolean
      var Syms: TArray<TSymbol>;
      begin
        Result:= False;
        Syms:= Store.FindSymbolsByExactName(AName);
        if Length(Syms) > 0 then Exit(True);
        if LibStore <> nil then
        begin
          Syms:= LibStore.FindSymbolsByExactName(AName);
          if Length(Syms) > 0 then Exit(True);
        end;
      end,
      Plan);

    All:= Plan.Existing;
    for I:= 0 to High(Plan.Added) do All:= All + [Plan.Added[I]];

    { The ancestor's declaring unit, so a house base class living elsewhere needs
      no hand edit of a file this tool rewrites on every run. }
    RootUnit:= '';
    if (Cfg.ExceptionsRoot <> '') and (not SameText(Cfg.ExceptionsRoot, 'Exception')) then
    begin
      var RSyms: TArray<TSymbol>:= Store.FindSymbolsByExactName(Cfg.ExceptionsRoot);
      if (Length(RSyms) = 0) and (LibStore <> nil) then RSyms:= LibStore.FindSymbolsByExactName(Cfg.ExceptionsRoot);
      if Length(RSyms) > 0 then RootUnit:= TPath.GetFileNameWithoutExtension(Store.GetFilePath(RSyms[0].FileId));
    end;

    var Body: string:= RenderExceptionBlock(All, Cfg.ExceptionsRoot);
    if Created then Plan.NewText:= RenderNewExceptionUnit(Cfg.ExceptionsUnit, RootUnit, Body)
    else
    begin
      Plan.NewText:= SpliceExceptionBlock(UnitText, Body);
      { The ancestor is configurable, so an EXISTING exceptions unit may not yet
        use the unit that declares it -- and then every generated
        `class(<root>)` line fails to compile. The creation path already puts it
        in the uses; this is the same obligation on the far more common splice
        path. No-op when the root is declared in this very unit, which is why
        ORM3 did not expose it. }
      if (RootUnit <> '') and (not SameText(RootUnit, Cfg.ExceptionsUnit)) then
        Plan.NewText:= EnsureUsesEntry(Plan.NewText, RootUnit);
      Plan.NewText:= KeepLineBreaks(UnitText, Plan.NewText); { 2.9: both helpers join every line with CRLF }
    end;
    Plan.Changed:= Created or (Plan.NewText <> UnitText);

    { --json emits ONE document on stdout and nothing else. Every prose line
      below is routed through EmitStatusLine, which sends it to stderr in that
      mode -- the same discipline lint-all's banner already follows, and for the
      same reason: a status line printed beside the document makes it unparseable
      (docs\INBOX-lint-all-json-stdout-banner.md). }
    var WantJson: Boolean:= AArgs.AsJson or SameText(AArgs.Format, 'json');

    { An anonymous method, not a nested procedure: Delphi allows inline VAR
      inside a statement block but not an inline routine declaration. }
    var Report: TProc<string>:=
      procedure (AText: string)
      begin
        if WantJson then Writeln(ErrOutput, AText) else Writeln(AText);
      end;

    Report(Format('exceptions-sync: %d file(s) scanned, %d bare raise site(s), %d class(es) already declared.',
      [Length(FilePaths), Length(Linter.ExcSites), Length(Plan.Existing)]));
    if Plan.Covered > 0 then
      Report(Format('exceptions-sync: %d site(s) already covered by an existing class.', [Plan.Covered]));
    if Plan.Duplicate > 0 then
      Report(Format('exceptions-sync: %d site(s) repeat a message another site already names.', [Plan.Duplicate]));
    if Plan.Skipped > 0 then
      Report(Format('exceptions-sync: %d site(s) skipped -- no static message to name a class from.', [Plan.Skipped]));
    for I:= 0 to High(Plan.Added) do
      Report(Format('  + %s  // %s', [Plan.Added[I].Name, Plan.Added[I].RawMsg]));

    { WRITE FIRST, then report. The document states what HAPPENED, so `applied`
      must not be decided before the write it describes. }
    var DidWrite: Boolean:= False;
    if Plan.Changed and AArgs.Apply then
    begin
      CreateFolderIfMissing(ExtractFilePath(UnitPath));
      { a new unit whose messages the ANSI page cannot hold is UTF-8 with a BOM: the compiler reads it }
      if Created then
      begin
        var Page: TEncoding:= TSourcePage.OfFile(UnitPath, nil, spfEdit).Encoding; { the page of the project }
        var AsAnsi: Boolean:= TUnfitText.Reason(Plan.NewText, Page) = '';
        UnitFmt:= Default(TTextFileFormat);
        UnitFmt.Encoding:= if AsAnsi then Page else TEncoding.UTF8;
        UnitFmt.Preamble:= if AsAnsi then nil else TEncoding.UTF8.GetPreamble;
      end;
      TFile.WriteAllBytes(UnitPath, UnitFmt.Encode(Plan.NewText, UnitPath));
      DidWrite:= True;
    end;

    if WantJson then
    begin
      var JRoot: TJSONObject:= TJSONObject.Create;
      try
        JRoot.AddPair('unit', UnitPath);
        JRoot.AddPair('root', Cfg.ExceptionsRoot);
        JRoot.AddPair('created', TJSONBool.Create(Created and DidWrite));
        JRoot.AddPair('applied', TJSONBool.Create(DidWrite));
        JRoot.AddPair('changed', TJSONBool.Create(Plan.Changed));
        JRoot.AddPair('filesScanned', TJSONNumber.Create(Length(FilePaths)));
        JRoot.AddPair('sites'       , TJSONNumber.Create(Length(Linter.ExcSites)));
        JRoot.AddPair('existing'    , TJSONNumber.Create(Length(Plan.Existing)));
        JRoot.AddPair('covered'     , TJSONNumber.Create(Plan.Covered));
        JRoot.AddPair('duplicate'   , TJSONNumber.Create(Plan.Duplicate));
        JRoot.AddPair('skipped'     , TJSONNumber.Create(Plan.Skipped));
        var JAdd: TJSONArray:= TJSONArray.Create;
        for I:= 0 to High(Plan.Added) do
        begin
          var JE: TJSONObject:= TJSONObject.Create;
          JE.AddPair('name'   , Plan.Added[I].Name  );
          JE.AddPair('message', Plan.Added[I].RawMsg);
          JAdd.AddElement(JE);
        end;
        JRoot.AddPair('added', JAdd);
        Writeln(JsonDocText(JRoot));
      finally
        JRoot.Free;
      end;
      Exit(0);
    end;

    if not Plan.Changed then
    begin
      Writeln('exceptions-sync: 0 new classes -- ' + UnitPath + ' is already up to date.');
      Exit(0);
    end;
    if not DidWrite then
    begin
      Writeln(Format('exceptions-sync: DRY RUN -- %d class(es) would be added to %s. Nothing was written.',
        [Length(Plan.Added), UnitPath]));
      Writeln('exceptions-sync: re-run with --apply to write it.');
      Exit(0);
    end;
    if Created then Writeln('exceptions-sync: CREATED ' + UnitPath)
    else            Writeln('exceptions-sync: updated ' + UnitPath);
    Writeln(Format('exceptions-sync: %d class(es) added. The index is now stale for that file -- reindex before linting.',
      [Length(Plan.Added)]));
    Result:= 0;
  finally
    Linter.Free;
  end;
end;

{ The one document of doc-drift --json: each finding an object; a symbol without findings has an empty list. }
function DocDriftDocument(const pQName: string; const pFindings: TArray<TDocDriftFinding>): string;
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    Doc.AddPair('schema', 'drag-lint/doc-drift/1');
    Doc.AddPair('qname', pQName);
    var List: TJSONArray:= TJSONArray.Create;
    Doc.AddPair('findings', List);
    for var Finding: TDocDriftFinding in pFindings do
    begin
      var Item: TJSONObject:= TJSONObject.Create;
      List.AddElement(Item);
      Item.AddPair('kind'   , DocDriftKindStr(Finding.Kind));
      Item.AddPair('detail' , Finding.Detail);
      Item.AddPair('fixable', TJSONBool.Create(Finding.Fixable));
      Item.AddPair('line'   , TJSONNumber.Create(Finding.Line));
    end;
    Result:= Doc.ToJSON;
  finally
    Doc.Free;
  end;
end;

function DoDocDrift(const AArgs: TArgs): Integer;
var
  Store   : ISymbolStore              ;
  RoOk    : Boolean                   ;
  Sym     : TSymbol                   ;
  Doc     : TParsedDoc                ;
  Found   : Boolean                   ;
  HasDoc  : Boolean                   ;
  Findings: TArray<TDocDriftFinding>  ;
  F       : TDocDriftFinding          ;
begin
  if AArgs.QName = '' then
  begin
    Writeln('Usage: drag-lint doc-drift --qname X --db PATH [--json]');
    Exit(2);
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2); // stale schema: 2 like every bad --db -- 1 is reserved for an EMPTY answer
  TSharedFacts.ProjectTag:= ProjectTagFor(Store, AArgs.DbPath, AArgs); { D27: the index's recorded project, not its file name }

  Doc:= DRagLint.Doc.Document.TDocumenter.ExistingDocFor(Store, AArgs.QName, Sym, Found, HasDoc);
  if not Found then
  begin
    ReportNotFound(AArgs, Format('symbol not found: %s', [AArgs.QName]));
    Exit(1);
  end;
  if not HasDoc then
  begin
    ReportNotFound(AArgs, Format('no doc-comment on: %s', [AArgs.QName]));
    Exit(1);
  end;

  AttachDocDriftLibrary(AArgs);
  Findings:= TDocDrift.Analyze(Store, Sym, Doc);

  if AArgs.AsJson then
    Writeln(DocDriftDocument(AArgs.QName, Findings))
  else
    for F in Findings do
      Writeln(Format('%s%s %s (line %d)',
        [DocDriftKindStr(F.Kind), IfThen(F.Fixable, ' [FIXABLE]', ''), F.Detail, F.Line]));
  Result:= 0;
end; // function

{ `drag-lint allow <file> --fix-line <L> --fix-rule <id> [--apply]`

  Records a human review of ONE finding on ONE line by writing a `dl:ok` marker
  through TReviewMarkers.InsertInto -- the single place a marker is ever
  formatted. Editors shell out to this rather than building the text themselves,
  so the Delphi IDE popup, a future VS Code code action and a shell script all
  produce byte-identical markers, and the hash rules live in exactly one unit.

  Dry-run by default: prints the line it WOULD write. --apply rewrites the file.

  Splices the one line back into the raw text by byte offset rather than
  round-tripping through ReadAllLines/WriteAllLines, so every other byte in the
  file -- line terminators, a missing final newline -- survives untouched. That
  matters because these sources are strict 7-bit ASCII + CRLF and a rewrite that
  "helpfully" normalises them shows up as a whole-file diff. }
{ A SUPERSEDED MARKER ON THE SAME STATEMENT IS REPLACED, NOT JOINED BY A SECOND.

  The defect this closes, measured 2026-09-03 on DataCopy's uFileUtils.pas and
  reproduced here. A rule reports where a statement BEGINS; a trailing `//` can
  only be written where it ENDS. On a WRAPPED statement an old marker therefore
  sits on a different line from the one the report names, and `allow` -- doing
  exactly what its own remedy line tells the operator to run -- wrote a second
  marker at the anchor and left the first one dead:

      Str := Str + Format(  // dl:ok concat-in-loop@ab38   <- written here
        ' [%d]: %s', [I, X]); // dl:ok concat-in-loop@54b7  <- now "unused"

  The finding IS suppressed and the stale hint IS gone, but the operator followed
  the printed instruction and ended with a NEW hint plus two review records for
  one review. That teaches people `review-marker-*` output is noise to work
  around, which is the precise property the lint-clean standard exists to protect.

  THE SPAN, AND WHY IT IS NOT THE FINDING'S. The checker matches a marker across
  the finding's own StartLine..EndLine (commit f709bea). This command never runs
  a rule, so it has no finding and no EndLine, and inventing a linter run here to
  recover one would make `allow` cost a full file lint. Instead the span is taken
  from the SOURCE: the anchor line, plus the continuation lines up to and
  including the one that ends the statement. For the wrapped-statement shape --
  the only shape that produces this defect -- the two coincide.

  It is deliberately CONSERVATIVE where they might not. It stops at the first
  statement terminator, so it can never run past the statement into an unrelated
  one (the marker on a DIFFERENT statement stays untouched, which is this fix's
  own control), it is capped so a malformed file cannot walk to EOF, and every
  way it can be wrong makes it stop EARLY -- which is exactly today's behaviour.
  A construct whose body carries its own `;` (an inline anonymous method)
  therefore keeps the old two-marker outcome rather than risking a deletion
  outside the statement. Termination is judged on the NORMALIZED line, so a `;`
  inside a comment or a string literal does not end anything.

  Removing rather than quieting `review-marker-unused` is the point: that hint is
  CORRECT here -- the marker really is dead. It was the writer that left it.

  Extracted from DoAllow rather than written inline: inline it pushed that
  routine past method-too-long AND cyclomatic-complexity, and new code is held to
  the whole rule set. }
{ The `allow` dry-run preview: every edit --apply would make, and nothing else.

  THE SUPERSEDED LINE IS SHOWN TOO, and that is the point of having this at all.
  A preview that listed only the anchor would let --apply rewrite a second line
  the operator never named and the dry-run never mentioned -- exactly the kind of
  surprise this command is otherwise careful about (see the `///` refusal and the
  round-trip check in DoAllow).

  Extracted from DoAllow rather than left inline: inline, its two branches pushed
  that routine over cyclomatic-complexity, and new code is held to the whole rule
  set. }
procedure PrintAllowPreview(const ATarget: string; AFixLine: Integer;
  const AOldLine, ANewLine: string; const AWinLines: TArray<string>;
  ASupLine: Integer; const ASupNew: string);
begin
  Writeln(Format('%s:%d (dry-run, pass --apply to write)', [ATarget, AFixLine]));
  if ANewLine <> AOldLine then
  begin
    Writeln('  - ' + AOldLine);
    Writeln('  + ' + ANewLine);
  end;
  if (ASupLine > 0) and (ASupLine <= Length(AWinLines)) then
  begin
    Writeln(Format('  superseding the marker on line %d (same statement):', [ASupLine]));
    Writeln('  - ' + AWinLines[ASupLine - 1]);
    Writeln('  + ' + ASupNew);
  end;
end;

{ Replaces line ALineNo (1-based) of ARaw with ANewText, by BYTE OFFSET.

  Offsets rather than ReadAllLines/WriteAllLines, for the same reason DoAllow
  splices its own anchor line that way: every other byte in the file -- the line
  terminators, a missing final newline -- survives untouched. These sources are
  strict CRLF + 7-bit ASCII and a rewrite that "helpfully" normalises them shows
  up as a whole-file diff.

  A line number past the end is a no-op rather than an error: the caller found
  this line by scanning the same text, so it cannot legitimately be out of range,
  and silently doing nothing is the safe half of that impossible case. }
procedure SpliceLineInto(var ARaw: string; ALineNo: Integer; const ANewText: string);
var
  P, N, LineEnd: Integer;
begin
  P:= 1;
  N:= 1;
  while (N < ALineNo) and (P <= Length(ARaw)) do
  begin
    if ARaw[P] = #10 then Inc(N);
    Inc(P);
  end;
  if N <> ALineNo then Exit;
  LineEnd:= P;
  while (LineEnd <= Length(ARaw)) and not CharInSet(ARaw[LineEnd], [#13, #10]) do Inc(LineEnd);
  ARaw:= Copy(ARaw, 1, P - 1) + ANewText + Copy(ARaw, LineEnd, MaxInt);
end;

{ True when line AFixLine (1-based) lies inside a `uses` clause: scanning upward, a line
  that starts with the word `uses` is reached before any line that ends a statement.

  Every entry of a uses clause is its OWN finding (unused-unit-in-uses and the unit-level
  rules anchor on the entry's line), so the clause is a list of independent items, never
  one wrapped statement whose end carries a superseded marker (INBOX
  allow-fixline-deletes-neighbour-marker: `allow` on one entry deleted the markers of the
  entries below it, @0001 manifest markers included). The upward walk is capped like the
  downward one in FindSupersededMarker. }
function IsInUsesClause(const AWinLines: TArray<string>; AFixLine: Integer): Boolean;
const
  MAX_USES_SPAN_LINES = 400;
begin
  Result:= False;
  for var L: Integer:= Min(AFixLine, Length(AWinLines)) downto Max(1, AFixLine - MAX_USES_SPAN_LINES) do
  begin
    var Norm: string:= Trim(TReviewMarkers.NormalizeLine(AWinLines[L - 1]));
    if SameText(Norm, 'uses') or Norm.StartsWith('uses ', True) then Exit(True);
    if (L < AFixLine) and Norm.EndsWith(';') then Exit;
  end;
end;

{ SMALL171 1.70.1: True when ALine (code only, see TReviewMarkers.NormalizeLine) ENDS a
  statement or a block header: `;`, or the last word is do / then / else / begin / try /
  repeat / finally / except / of. A header is complete on its own line; the next line
  is the BODY, another statement whose marker is never the header's superseded one
  (ALLOW2: `allow` on a `for ... do` header moved the body's foreign-hash marker up). }
function EndsStatementOrHeader(const ALine: string): Boolean;
begin
  var T: string:= Trim(TReviewMarkers.NormalizeLine(ALine));
  Result:= T.EndsWith(';') or TRegEx.IsMatch(T, '(^|[^A-Za-z0-9_])(do|then|else|begin|try|repeat|finally|except|of)$', [roIgnoreCase]);
end;

function FindSupersededMarker(const AWinLines: TArray<string>; AFixLine: Integer;
  const AFixRule, AAnchorLine: string; out ASupLine: Integer; out ASupNew: string): Boolean;
const
  { A wrapped statement is a handful of lines. The cap exists so a file the
    normalizer cannot find a terminator in stops the walk instead of running to
    EOF; it is a backstop, not a tuning knob. }
  MAX_STATEMENT_SPAN_LINES = 40;
begin
  ASupLine:= 0;
  ASupNew := '';
  Result  := False;
  { A statement (or block header) that ENDS on the anchor line has no continuation
    to search, and the marker (if any) is already on the line being rewritten. }
  if EndsStatementOrHeader(AAnchorLine) then Exit;
  { An entry of a uses clause is an independent finding, not a wrapped statement. }
  if IsInUsesClause(AWinLines, AFixLine) then Exit;

  for var SL: Integer:= AFixLine + 1 to Min(AFixLine + MAX_STATEMENT_SPAN_LINES, Length(AWinLines)) do
  begin
    var Cand: string:= TReviewMarkers.RemoveFrom(AWinLines[SL - 1], AFixRule);
    { A MARKER HASHED AT ITS OWN LINE IS ANOTHER FINDING'S, NOT A SUPERSEDED ONE
      (1.31.5 B-12). A wrapped statement can carry a finding on its continuation
      line too (a literal there); its marker verifies against THAT line's window,
      exactly the test lint's misplacement hint makes (SelfHash in the marker
      check). Removing it, as a batch `allow 8` then `allow 7` did, re-opened the
      line-8 finding. }
    var OwnLine: Boolean:= False;
    for var OM: TReviewMarker in TReviewMarkers.Parse(AWinLines[SL - 1]) do
      if SameText(OM.RuleId, AFixRule) and SameText(OM.Hash, TReviewMarkers.HashWindow(AWinLines, SL - 1)) then
        OwnLine:= True;
    if (Cand <> AWinLines[SL - 1]) and not OwnLine then
    begin
      ASupLine:= SL;
      ASupNew := Cand;
      Exit(True);
    end;
    { Stop AFTER the terminator, never before it: the line that ends the
      statement can carry the marker, and on a wrapped statement it usually does. }
    if EndsStatementOrHeader(AWinLines[SL - 1]) then Exit;
  end;
end;

{ ALLOWSTALE23: `allow --fix-rule review-marker-stale --fix-line <L>` -- accept a STALE dl:ok marker
  directly. L is the marker's line (the line the review-marker-stale hint names). Every entry on it
  whose hash no longer matches the line's window is re-hashed; its reason is kept and its REVIEWED
  stamp dropped (L3: a re-hash is not a re-review, ALLOWREV23 ruling). Entries that still verify and
  whole-routine metric entries (their hash binds a measured value) are left alone. Without --apply the
  new line is only printed. Returns 0 on success or nothing to do, 1 when no entry could be re-hashed,
  2 on a usage error. }
function DoAllowStaleMarker(const AArgs: TArgs): Integer;
var
  Raw    : string;
  WinLines: TArray<string>;
  Win    : string;
  OldLine: string;
  NewLine: string;
  P      : Integer;
  LN     : Integer;
  LineStart: Integer;
  LineEnd: Integer;
  Changed: Integer;
  Stamped: Boolean;
begin
  var RawFmt: TTextFileFormat:= TTextFileFormat.Decode(TSourceFile.ReadAllBytes(AArgs.Target), Raw, AArgs.Target);
  P := 1;
  LN:= 1;
  while (LN < AArgs.FixLine) and (P <= Length(Raw)) do
  begin
    if Raw[P] = #10 then Inc(LN);
    Inc(P);
  end;
  if LN <> AArgs.FixLine then
  begin
    Writeln(Format('Line %d is past the end of %s', [AArgs.FixLine, AArgs.Target]));
    Exit(2);
  end;
  LineStart:= P;
  LineEnd  := P;
  while (LineEnd <= Length(Raw)) and not CharInSet(Raw[LineEnd], [#13, #10]) do Inc(LineEnd);
  OldLine := Copy(Raw, LineStart, LineEnd - LineStart);
  WinLines:= Raw.Replace(#13#10, #10).Split([#10]);
  Win     := TReviewMarkers.HashWindow(WinLines, AArgs.FixLine - 1);
  NewLine := OldLine;
  Changed := 0;
  Stamped := False;
  for var M: TReviewMarker in TReviewMarkers.Parse(OldLine) do
    if (not SameText(M.Hash, Win)) and not DRagLint.Lint.RuleCatalog.IsRoutineMetricRule(M.RuleId) then
    begin
      var Edited: string:= TReviewMarkers.InsertInto(NewLine, M.RuleId, '', Win, False);
      if Edited <> NewLine then
      begin
        if M.Reason.Contains('REVIEWED') then Stamped:= True;
        NewLine:= Edited;
        Inc(Changed);
      end;
    end;
  if Changed = 0 then
  begin
    Writeln(Format('%s:%d carries no stale dl:ok marker that can be re-hashed here (a whole-routine ' +
      'metric marker is re-allowed on its own rule).', [AArgs.Target, AArgs.FixLine]));
    Exit(1);
  end;
  for var C: Char in NewLine do
    if Ord(C) > 127 then
    begin
      Writeln('Refusing to write: the resulting line is not 7-bit ASCII.');
      Exit(1);
    end;
  if Stamped then
    Writeln(Format('note: %s:%d -- the marker was re-hashed to changed code, so its REVIEWED stamp was dropped ' +
      '(a re-hash is not a re-review). Re-stamp the reason once you have re-read the code.',
      [AArgs.Target, AArgs.FixLine]));
  if not AArgs.Apply then
  begin
    Writeln('--- ' + AArgs.Target + ':' + IntToStr(AArgs.FixLine));
    Writeln('- ' + OldLine);
    Writeln('+ ' + NewLine);
    Exit(0);
  end;
  Raw:= Copy(Raw, 1, LineStart - 1) + NewLine + Copy(Raw, LineEnd, MaxInt);
  RequireWritable([AArgs.Target]);
  TFile.WriteAllBytes(AArgs.Target, RawFmt.Encode(Raw, AArgs.Target));
  Writeln(Format('%s:%d re-hashed %d stale marker entr%s', [AArgs.Target, AArgs.FixLine, Changed, if Changed = 1 then 'y' else 'ies']));
  Result:= 0;
end;

{ Lines of a file as ApplyLineMarkers counts them. }
function MarkerLinesOf(const AFile: string): TArray<string>;
begin
  Result:= ReadSourceFileText(AFile).Replace(#13#10, #10).Split([#10]);
end;

{ 2.11 REFACT311: a marker where the rule reports nothing suppresses nothing and reads as a review. '' when lint has a finding of
  the rule that a marker on AMarkLine answers, else why not. A rule that a run over one file cannot judge is said on stderr and passes.
  AAnchor: the line that finding starts on, 0 when there is none; the hash of a marker belongs to that line, also when the marker
  stands on a later line of the statement. }
function NoFindingReason(const AArgs: TArgs; const AFile: string; AMarkLine: Integer; out AAnchor: Integer): string;
begin
  AAnchor:= 0;
  var Run: TRuleFindings:= FindingsOfRule(AArgs, AFile, AArgs.FixRule);
  var Lines: TArray<string>:= MarkerLinesOf(AFile);
  var Elsewhere: TArray<string>:= nil;
  for var F: TLintFinding in Run.Findings do
  begin
    if (F.ScopeLine = AMarkLine) and SameText(ExpandFileName(F.ScopeFile), ExpandFileName(AFile)) then Exit(''); { the type of an enum value }
    if not SameText(ExpandFileName(F.FilePath), ExpandFileName(AFile)) then Continue;
    var Last: Integer:= Max(F.EndLine, F.StartLine);
    if InRange(F.StartLine, 1, Length(Lines)) then
      Last:= Max(Last, DRagLint.Lint.RuleCatalog.DocCommentMarkerLine(Lines, F.StartLine));
    if InRange(AMarkLine, F.StartLine, Last) then AAnchor:= Max(AAnchor, F.StartLine);
    var Shown: string:= IntToStr(F.StartLine);
    if not MatchStr(Shown, Elsewhere) then Elsewhere:= Elsewhere + [Shown];
  end;
  Result:= '';
  if AAnchor > 0 then Exit;
  if not Run.Judged then
  begin
    Writeln(ErrOutput, Format('drag-lint: note: not checked whether "%s" is reported at %s:%d: a run over one file cannot judge this rule here. ' +
      'If it is not reported there, lint-all calls the marker unused.', [AArgs.FixRule, AFile, AArgs.FixLine]));
    Exit;
  end;
  const MAX_SHOWN = 10;
  Result:= if Length(Elsewhere) = 0 then 'It reports none in this file.'
    else 'It reports it at line ' + string.Join(', ', Copy(Elsewhere, 0, MAX_SHOWN)) + (if Length(Elsewhere) > MAX_SHOWN then ', ...' else '') + '.';
end;

{ The refusal of a line without a finding, as `allow` and `rules disable --scope line` print it; '' when nothing is to refuse. }
function MissingFindingText(const AArgs: TArgs; const AFile: string; AMarkLine: Integer; out AAnchor: Integer): string;
begin
  Result:= NoFindingReason(AArgs, AFile, AMarkLine, AAnchor);
  if Result <> '' then
    Result:= Format('Refusing to write: lint reports no "%s" at %s:%d, so a marker there would suppress nothing. %s',
      [AArgs.FixRule, AFile, AArgs.FixLine, Result]);
end;

{ Writes the refusal of a line without a finding. True when there is one to refuse. }
function RefusedWithoutFinding(const AArgs: TArgs; const AFile: string; AMarkLine: Integer; out AAnchor: Integer): Boolean;
begin
  var Text: string:= MissingFindingText(AArgs, AFile, AMarkLine, AAnchor);
  Result:= Text <> '';
  if Result then Writeln(Text);
end;

function LineJudgeFor(const AArgs: TArgs): TLineJudge;
begin
  var Asked: TArgs:= AArgs;
  Result:= function(const pFile: string; pLine, pMarkLine: Integer; const pRuleId: string; out pAnchor: Integer): string
    begin
      Asked.FixRule:= pRuleId;
      Asked.FixLine:= pLine;
      Result:= MissingFindingText(Asked, pFile, pMarkLine, pAnchor);
    end;
end;

function AllowLine(const AArgs: TArgs; AFindingKnown: Boolean): Integer; forward;

{ `allow <form.dfm>`: a form file holds no comment, so the marker goes on the declaration of the control in the form's
  unit, where ApplyLineMarkers looks for it. }
function AllowInFormUnit(const AArgs: TArgs): Integer;
begin
  var Place: TArgs:= AArgs;
  var Sites: TFormMarkerSites:= TFormMarkerSites.Create;
  try
    if not Sites.Find(AArgs.Target, AArgs.FixLine, Place.Target, Place.FixLine) then
    begin
      Writeln('Refusing to write: ' + FormFileRefusal(AArgs.Target, AArgs.FixRule) +
        '. (A marker would go on the declaration of the control in that unit, and none was found for this line.)');
      Exit(2);
    end;
  finally
    Sites.Free;
  end;
  var Anchor: Integer;
  if RefusedWithoutFinding(AArgs, AArgs.Target, AArgs.FixLine, Anchor) then Exit(1);
  Writeln(Format('note: a form file holds no comment; the marker for %s:%d goes on the declaration in %s, line %d.',
    [AArgs.Target, AArgs.FixLine, Place.Target, Place.FixLine]));
  Result:= AllowLine(Place, True);
end;

function DoAllow(const AArgs: TArgs): Integer;
begin
  Result:= AllowLine(AArgs, False);
end;

{ AFindingKnown: the caller has seen the finding; it stands in the form file, not on the line the marker goes to. }
function AllowLine(const AArgs: TArgs; AFindingKnown: Boolean): Integer;
var
  Raw      : string ;
  OldLine  : string ;
  NewLine  : string ;
  Known    : Boolean;
  P        : Integer;
  LN       : Integer;
  LineStart: Integer;
  LineEnd  : Integer;
  C        : Char   ;
  M        : TReviewMarker; { round-trip check: the marker must parse back }
begin
  if (AArgs.Target = '') or (AArgs.FixLine <= 0) or (AArgs.FixRule = '') then
  begin
    Writeln('Usage: drag-lint allow <file> --fix-line <L> --fix-rule <rule-id> [--apply]');
    Exit(2);
  end;
  if not FileExists(AArgs.Target) then
  begin
    Writeln(Format('File not found: %s', [AArgs.Target]));
    Exit(2);
  end;
  if TFormMarkerSites.IsForm(AArgs.Target) then Exit(AllowInFormUnit(AArgs));

  { The rule id must name a real rule. A typo fails safe everywhere else -- it
    suppresses nothing AND is not counted as a marker -- but silently, so the
    caller would never learn it had misspelled anything. Say so here instead.

    BuildCatalog, NOT BuiltinRegistry: better than half the catalogue arrives as
    external .scm query rules (empty-except among them), and validating against
    the built-ins alone would refuse to allow findings the linter reports every
    day. }
  Known:= False;
  var Category: string:= '';
  for var RI: TRuleInfo in DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog(AArgs.RulesDir, '') do
    if SameText(RI.Id, AArgs.FixRule) then
    begin
      Known   := True;
      Category:= RI.Category;
      Break;
    end;
  if not Known then
  begin
    Writeln(Format('Unknown rule id: %s', [AArgs.FixRule]));
    Exit(2);
  end;

  { ONLY A FINDING ABOUT CODE IS ALLOWABLE (L4, widened 2026-09-23). The
    review-markers category is bookkeeping ABOUT markers: allowing a stale
    marker would let a review outlive the code it reviewed -- the one thing the
    hash exists to stop -- and each has its own cure (re-allow the real finding,
    delete the marker, fix its hash or its REVIEWED stamp). parser-error is the
    parser failing, not a finding a human can accept. Only -stale and -unused
    used to be refused, by id, so the three review-marker rules added since were
    written as live markers; the category test cannot fall behind again. }
  if SameText(AArgs.FixRule, 'review-marker-stale') then Exit(DoAllowStaleMarker(AArgs));
  if SameText(Category, 'review-markers') or SameText(AArgs.FixRule, 'parser-error') then
  begin
    Writeln(Format('Rule "%s" cannot be allowed: it is not a finding about code. ' +
      'Re-allow the finding it reports, fix or remove the marker, or fix the syntax.', [AArgs.FixRule]));
    Exit(2);
  end;

  { F8: decode by the file's BOM (none = ANSI, as before); written back below in
    the same encoding, BOM included. A UTF-8 BOM read as ANSI made line 1 three
    characters longer and "not 7-bit ASCII". }
  var RawFmt: TTextFileFormat:= TTextFileFormat.Decode(TSourceFile.ReadAllBytes(AArgs.Target), Raw, AArgs.Target);

  { H2: a finding anchored on a `///` doc-comment line is reviewed on the declaration
    the block documents (DocCommentMarkerLine) -- the line ApplyLineMarkers and the
    LSP reach and MarkerExpectedHash hashes. Writing ON the `///` line would turn the
    marker into documentation text (the DataCopy case below), so the doc-comment is
    never touched. Every other line maps to itself. }
  var MarkLine: Integer:= DRagLint.Lint.RuleCatalog.DocCommentMarkerLine(
    Raw.Replace(#13#10, #10).Split([#10]), AArgs.FixLine);

  { Walk to the 1-based line the marker is written on. }
  P := 1;
  LN:= 1;
  while (LN < MarkLine) and (P <= Length(Raw)) do
  begin
    if Raw[P] = #10 then Inc(LN);
    Inc(P);
  end;
  if LN <> MarkLine then
  begin
    Writeln(Format('Line %d is past the end of %s', [AArgs.FixLine, AArgs.Target]));
    Exit(2);
  end;
  if MarkLine <> AArgs.FixLine then
    Writeln(Format('note: %s:%d is a /// doc comment; the marker goes on the declaration it documents, line %d.',
      [AArgs.Target, AArgs.FixLine, MarkLine]));

  LineStart:= P;
  LineEnd  := P;
  while (LineEnd <= Length(Raw)) and not CharInSet(Raw[LineEnd], [#13, #10]) do Inc(LineEnd);
  OldLine:= Copy(Raw, LineStart, LineEnd - LineStart);

  { REFUSE A LINE THAT CARRIES NO CODE. A `dl:ok` marker asserts "a human
    reviewed THIS CODE", and its hash is taken over the line's code content, so
    a line with none cannot carry one meaningfully.

    THE `///` CASE IS WHY THIS EXISTS, and it is DATA DAMAGE, not a nuisance.
    Reported by DataCopy 2026-09-01: `allow --fix-line 1163 --fix-rule doc-drift
    --apply` wrote the marker into a DocInsight `///` line. Because `///` runs to
    end of line, the appended `// dl:ok ...` becomes DOCUMENTATION TEXT -- it was
    reverted by hand. Reproduced here exactly.

    THE ROUND-TRIP CHECK BELOW DOES NOT CATCH IT. That check was added for the
    block-comment case, where Parse refuses to see the marker and the write is
    rejected. On a `///` line Parse SUCCEEDS -- LineCommentStart finds the `//`
    of the `///` itself -- so the marker parses back, the guard passes, and the
    doc comment is corrupted anyway.

    The empty normalization is also proof on its own terms: the marker written
    to that line carried `@e3b0`, the first four hex of SHA-256 of the EMPTY
    STRING, so it could never have matched anything and would have reported
    stale forever. Two failures, one cause: there is no code on the line.

    A /// line no longer reaches this check: H2 (2026-10-25) moved the write to the
    declaration the block documents (DocCommentMarkerLine, above) -- not a guess,
    DocInsight attaches the block to that declaration -- and the suppression span and
    expected hash moved with it. What is left here is a blank line, a // or brace
    comment, or a /// block with no declaration after it: still refused. }
  if Trim(TReviewMarkers.NormalizeLine(OldLine)) = '' then
  begin
    Writeln(Format('Refusing to write: %s:%d carries no code -- it is a comment, ' +
                   'doc comment or blank line. A dl:ok marker records that CODE was ' +
                   'reviewed and is hashed over that code, so a marker here would ' +
                   'become comment text and could never match. Allow the rule on the ' +
                   'declaration or statement the finding is about.',
                   [AArgs.Target, AArgs.FixLine]));
    Exit(1);
  end;

  { Compute the SAME window hash the checker will compute, from the same file
    text this edit is about to be applied to. InsertInto only ever sees one
    line, so it cannot derive a window itself; letting it fall back to
    HashLine here would write a marker that the checker -- which hashes a
    window -- immediately reports as stale. Splitting on #10 with empties kept
    keeps element i aligned to line i+1, which is what FixLine indexes.
    See docs\INBOX-bare-except-marker-hash-is-now-constant.md. }
  var WinLines: TArray<string>:= Raw.Replace(#13#10, #10).Split([#10]);
  var WinHash : string        := TReviewMarkers.HashWindow(WinLines, MarkLine - 1);

  { A WHOLE-ROUTINE METRIC REVIEW RECORDS THE NUMBER IT ACCEPTED (T3).

    The checker binds these seven rules' hashes to the measured value, so the
    writer must measure it too -- from the SAME file text -- or it writes a
    marker that can never verify. It measures through RoutineMetricFindings,
    the function lint itself uses, at lint's thresholds: the old threshold-1
    re-measure hit each checker's 200-finding cap on a big file and then refused
    the routine lint reported (B-10/B-11, see RoutineMetricFindings).

    No finding at that line means lint reports nothing there for this rule, and
    writing a marker anyway would produce exactly the artefact this command's
    round-trip check exists to prevent: a `dl:ok` that reads as a human review
    and suppresses nothing. }
  if DRagLint.Lint.RuleCatalog.IsRoutineMetricRule(AArgs.FixRule) then
  begin
    var MetricFindings: TArray<TLintFinding>:= RoutineMetricFindings(AArgs.Target, AArgs.FixRule, LoadLintConfig(AArgs));

    var FoundMetric: Boolean:= False;
    for var MF: TLintFinding in MetricFindings do
      if (MF.StartLine = AArgs.FixLine) and SameText(MF.RuleId, AArgs.FixRule) then
      begin
        WinHash:= DRagLint.Lint.MarkerHash.ExpectedHash(WinLines, MF.RuleId, MF.StartLine, MF.Metric); { v1511 Y4: stamp a v2 marker }
        FoundMetric:= True;
        Break;
      end;
    if not FoundMetric then
    begin
      Writeln(Format('Refusing to write: "%s" is a whole-routine metric rule and no routine at %s:%d ' +
        'produces one. Its marker is hashed against the MEASURED VALUE, so a marker written here could ' +
        'never verify and would silently suppress nothing. Pass the line the finding actually anchors on ' +
        '(the routine header).', [AArgs.FixRule, AArgs.Target, AArgs.FixLine]));
      Exit(2);
    end;
  end;

  { A superseded marker on the SAME STATEMENT is replaced, not joined by a
    second one. See FindSupersededMarker for the defect and the span rule. }
  var SupLine: Integer:= 0;
  var SupNew : string := '';
  FindSupersededMarker(WinLines, MarkLine, AArgs.FixRule, OldLine, SupLine, SupNew);

  { 1.52 INT14: the superseded marker's REASON moves with it. It used to be
    written with an empty reason, so the reviewer's text vanished silently.
    The stamp does not move: the entry is re-hashed, and a re-hash is not a
    re-review (L3) -- the note below says so. }
  var SupReason: string:= '';
  var SupStamped: Boolean:= False;
  if SupLine > 0 then
    for M in TReviewMarkers.Parse(WinLines[SupLine - 1]) do
      if SameText(M.RuleId, AArgs.FixRule) and (Trim(M.Reason) <> '') then
      begin
        SupReason := TReviewMarkers.WithoutReviewStamp(M.Reason);
        SupStamped:= M.Reason.Contains('REVIEWED') and not SupReason.Contains('REVIEWED');
        Break;
      end;

  { A marker that is there already is re-hashed or moved whatever lint says now; a new one needs its finding. }
  if not AFindingKnown and (SupLine = 0) and not DRagLint.Lint.RuleCatalog.IsRoutineMetricRule(AArgs.FixRule) then
  begin
    var HasMarker: Boolean:= False;
    for M in TReviewMarkers.Parse(OldLine) do HasMarker:= HasMarker or SameText(M.RuleId, AArgs.FixRule);
    var Anchor: Integer:= 0;
    if not HasMarker and RefusedWithoutFinding(AArgs, AArgs.Target, MarkLine, Anchor) then Exit(1);
    { on a later line of the statement: the checker hashes the line the finding starts on }
    if (Anchor > 0) and (Anchor < MarkLine) and (MarkLine = AArgs.FixLine) then WinHash:= TReviewMarkers.HashWindow(WinLines, Anchor - 1);
  end;

  { 1.52 INT14: `--reason "<text>"` REPLACES the entry's reason, stamp included:
    the operator passing it is the re-review that L3 asks for. Without it the
    L3 default stands (a re-hash drops the stamp, the note below says so). }
  var Restamp: Boolean:= Trim(AArgs.Reason) <> '';
  NewLine:= TReviewMarkers.InsertInto(OldLine, AArgs.FixRule,
    (if Restamp then Trim(AArgs.Reason) else SupReason), WinHash, Restamp);
  if (NewLine = OldLine) and (SupLine = 0) then
  begin
    { Already reviewed and the hash still matches -- nothing to write, and the
      file is not touched, so an Allow on an already-clean finding cannot show up
      as a spurious modification. }
    Writeln(Format('%s:%d already allows "%s"', [AArgs.Target, AArgs.FixLine, AArgs.FixRule]));
    Exit(0);
  end;

  { InsertInto only ever appends ASCII, but this file must stay 7-bit and the
    check is one pass -- cheaper than discovering it in a later diff. }
  for C in NewLine do
    if Ord(C) > 127 then
    begin
      Writeln('Refusing to write: the resulting line is not 7-bit ASCII.');
      Exit(1);
    end;

  { ROUND-TRIP: the marker we are about to write must PARSE BACK as a marker for
    this rule. Without this check `allow` can write a marker that does nothing,
    and a marker that does nothing is worse than no marker -- it reads as
    "a human reviewed and accepted this" while the finding keeps firing.

    Measured on YADF 2026-08-13. `unit-too-large` and one comment rule anchor at
    LINE 1, which in both files is the `{` that opens the unit's header block
    comment. Appending `// dl:ok <rule>@<hash>` there puts the marker INSIDE that
    block comment, where Parse correctly refuses to see it -- so the write
    "succeeded", exit code 0, and the finding was still reported on the next run.

    Checking the parse is also the only check that generalises: it catches the
    block-comment case, the inside-a-string case, and whatever the next one turns
    out to be, because it asks the same question the reader will ask. }
  var RoundTripped: Boolean:= False;
  for M in TReviewMarkers.Parse(NewLine) do
    if SameText(M.RuleId, AArgs.FixRule) then
    begin
      RoundTripped:= True;
      Break;
    end;
  if not RoundTripped then
  begin
    Writeln(Format('Refusing to write: a dl:ok marker on %s:%d would not parse back ' +
      '(the line is inside a block comment or a string literal, so the marker would be invisible ' +
      'and the finding would keep firing). Anchor the review elsewhere, or silence "%s" via configuration.',
      [AArgs.Target, AArgs.FixLine, AArgs.FixRule]));
    Exit(1);
  end;

  { L3: InsertInto drops a `REVIEWED <date>` stamp when it RE-HASHES a stale
    marker, because a re-hash is not a re-review. Say so, or the operator never
    learns the stamp has to be re-written after actually re-reading the code. }
  if (not Restamp) and (SupStamped or (OldLine.Contains('REVIEWED') and not NewLine.Contains('REVIEWED'))) then
    Writeln(Format('note: %s:%d -- the marker was re-hashed to changed code, so its REVIEWED stamp was dropped ' +
      '(a re-hash is not a re-review). Re-stamp the reason once you have re-read the code.',
      [AArgs.Target, AArgs.FixLine]));

  if not AArgs.Apply then
  begin
    PrintAllowPreview(AArgs.Target, MarkLine, OldLine, NewLine, WinLines, SupLine, SupNew);
    Exit(0);
  end;

  { THE SUPERSEDED LINE IS SPLICED FIRST, and the order is load-bearing rather
    than incidental. Both edits are byte-offset splices into Raw (see the note on
    this function: that is what keeps CRLF and a missing final newline intact).
    The superseded line always sits AFTER the anchor, so rewriting it cannot move
    LineStart/LineEnd; doing it the other way round would invalidate them by the
    exact length difference of the marker just written. }
  { No `if SupLine > 0` guard: SpliceLineInto is a no-op for a line number it
    cannot reach, and 0 is one of those. One branch fewer, same behaviour. }
  SpliceLineInto(Raw, SupLine, SupNew);

  Raw:= Copy(Raw, 1, LineStart - 1) + NewLine + Copy(Raw, LineEnd, MaxInt);
  RequireWritable([AArgs.Target]);
  TFile.WriteAllBytes(AArgs.Target, RawFmt.Encode(Raw, AArgs.Target));
  if SupLine > 0 then
    Writeln(Format('%s:%d allows "%s" (superseded the marker on line %d)',
      [AArgs.Target, AArgs.FixLine, AArgs.FixRule, SupLine]))
  else
    Writeln(Format('%s:%d allows "%s"', [AArgs.Target, AArgs.FixLine, AArgs.FixRule]));
  Result:= 0;
end; // function

// Hidden self-test verb for Auto-Document Phase 2 Task 1 (symbol_facts
// storage plumbing). Assumes --db already has fixtures\docp2store\p2store.pas
// indexed (tests/autodoc/run_doc_p2_store.ps1's job) so ComputeTotal has a
// real symbol_id to round-trip a TSymbolFacts row against -- proves
// PutSymbolFacts/GetSymbolFacts end to end, including the CSV join/split
// helpers and the Present=False absent-row case. Not listed in PrintHelp.
function DoDocFactsSelfTest(const AArgs: TArgs): Integer;
const
  TARGET_NAME = 'ComputeTotal';
var
  Store : ISymbolStore     ;
  Syms  : TArray<TSymbol>  ;
  Facts : TSymbolFacts     ;
  Got   : TSymbolFacts     ;
  Absent: TSymbolFacts     ;
begin
  if AArgs.DbPath = '' then
  begin
    Writeln('ERROR: doc-facts-selftest requires --db');
    Exit(2);
  end;
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;

  Store:= TSQLiteSymbolStore.Create(AArgs.DbPath);
  Store.Migrate;

  Syms:= Store.FindSymbolsByExactName(TARGET_NAME);
  if Length(Syms) = 0 then
  begin
    Writeln('FAIL: doc-facts-selftest: symbol not found: ', TARGET_NAME,
      ' (expected fixtures\docp2store\p2store.pas to have been indexed already)');
    Exit(1);
  end;

  Facts.SymbolId    := Syms[0].Id;
  Facts.ReadsFields := SymbolFactsCsvJoin(['FName', 'FAge']);
  Facts.WritesFields:= SymbolFactsCsvJoin(['FBalance']);
  Facts.ReturnsOwner:= 'new';
  Facts.Cyclomatic  := 14;
  Facts.BodyLoc     := 7;
  Facts.DfmEvent    := '';
  Facts.SqlReads    := '';
  Facts.SqlWrites   := '';
  Facts.CoveredBy   := '';
  Facts.MutatesParams:= '';
  Facts.UiAffinity  := '';
  Facts.Touches     := '';
  Facts.Wiring      := '';
  Store.PutSymbolFacts(Facts);

  Got:= Store.GetSymbolFacts(Facts.SymbolId);
  Writeln(Format('RT=%s CYC=%d', [Got.ReturnsOwner, Got.Cyclomatic]));
  Writeln('READS='  , Got.ReadsFields );
  Writeln('WRITES=' , Got.WritesFields);
  Writeln('MUT='    , Got.MutatesParams);
  Writeln('UIA='    , Got.UiAffinity  );
  Writeln('TCH='    , Got.Touches     );
  Writeln('WIR='    , Got.Wiring      );
  Writeln(Format('PRESENT=%d', [Ord(Got.Present)]));

  // Present=False probe: a symbol_id with no symbol_facts row.
  Absent:= Store.GetSymbolFacts(-1);
  Writeln(Format('ABSENT_PRESENT=%d', [Ord(Absent.Present)]));

  Result:= 0;
end; // function

end.
