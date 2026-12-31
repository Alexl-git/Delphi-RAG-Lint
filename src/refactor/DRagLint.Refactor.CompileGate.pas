unit DRagLint.Refactor.CompileGate;

// ---------------------------------------------------------------------------
// The compile gate every rewrite of the project's source goes through (lane 144 T0, lifted verbatim out of
// DRagLint.CLI.CycleFix). A static proof decides whether a rewrite is sound; the gate is the backstop: it builds the
// untouched project first (refusal dirty-baseline), writes all the changed files or none under backups, builds again,
// makes at most one bounded repair pass with a second build, and on any failure restores every file byte-identically
// from originals held in memory, last-write times included.
// `cycles --fix` keeps its own pipeline on these parts (BaselineCompile, CompileAfter, WriteAll, ApplyGroup); any other
// rewrite calls ApplyGated.
// ---------------------------------------------------------------------------

interface

uses
  System.SysUtils, System.Classes, Winapi.Windows,
  DRagLint.Core.ControlChannel,
  DRagLint.Refactor.BuildOutputs,  // dl:unit DRagLint.Refactor.BuildOutputs accepted -- the switch --build-in-project and its value belong to the unit that decides where a check build writes
  DRagLint.Core.Model;

const
  /// <summary>The compile gate builds at most twice: the after-build and one retry after the repairs.</summary>
  CGateSecondBuild = 2;
  /// <summary>Refusal kind: the rewrite was not attempted, the RAD Studio build environment was not found.</summary>
  CGateCompilerUnavailable = 'compiler-unavailable';
  /// <summary>Refusal kind: the untouched project does not build.</summary>
  CGateDirtyBaseline = 'dirty-baseline';
  /// <summary>Refusal kind: a write failed; the project was rolled back.</summary>
  CGateWriteFailed = 'write-failed';
  /// <summary>Refusal kind (2.16): a file the rewrite changes is write-protected or held by another program. No build ran, nothing is
  /// written.</summary>
  CGateWriteProtected = 'write-protected';
  /// <summary>Refusal kind: the project does not build after the rewrite; rolled back.</summary>
  CGateCompileError = 'compile-error';
  /// <summary>Refusal kind: a build ran past --build-timeout; rolled back.</summary>
  CGateBuildTimeout = 'build-timeout';
  /// <summary>Refusal kind: a build could not even run; rolled back.</summary>
  CGateBuildError = 'build-error';
  /// <summary>Refusal kind: a stand-down request arrived; rolled back.</summary>
  CGateCancelled = 'cancelled';
  /// <summary>Refusal kind (GATE-A, 1.66): the project built after the rewrite, but that build did not compile a
  /// rewritten unit (a unit outside the project, or a same-named unit found first on its search path), so it proves
  /// nothing for the rewrite; rolled back.</summary>
  CGateNotCompiled = 'not-compiled';
  /// <summary>Refusal kind (2.12): the build of the project writes to a place that cannot be moved (a compiler switch or a build step of the
  /// project's own). No build ran, nothing is written; --build-in-project allows it.</summary>
  CGateOwnOutput = 'own-output';
  /// <summary>Refusal kind (2.2 D07): a file the rewrite would CREATE (TGateRequest.NewFiles) exists already, is named
  /// twice, or is also a changed file. Checked first: no build runs, nothing is written.</summary>
  CGateFileExists = 'file-exists';

type
  /// <summary>Raised inside a gated run once a stand-down request (the maintenance control
  /// channel: `drag-lint stop-now`, or the IDE's Cancel) is taken while the run waits on a child.</summary>
  /// <remarks>
  /// The child's process tree is already gone when it is raised. The caller turns it into a
  /// rollback and the refusal `cancelled`, or, raised before any file was written, into
  /// "cancelled -- nothing written". Either way the run exits 1.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.CycleFix.pas) ?, DRagLint.Refactor.CompileGate.RunBounded (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.NarrowParam.TNarrowPlanner.Decide (DRagLint.Refactor.NarrowParam.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.Decide (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.ReadAllRows (DRagLint.Refactor.RedundantCast.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.CLI.CycleFix, DRagLint.Refactor.CompileGate, DRagLint.Refactor.NarrowParam, DRagLint.Refactor.RedundantCast, DRagLint.Refactor.ScratchGate, DRagLint.Refactor.Unwith</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ECompileGateCancelled = class(Exception);

  /// <summary>The outcome of one msbuild run of a whole project (RunMsBuild).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.CycleFix.pas) ?, DRagLint.CLI.CycleFix.BaselineCompile (DRagLint.CLI.CycleFix.pas) ?, DRagLint.Refactor.CompileGate.ApplyGated (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.RunMsBuild (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.GateBaselineCache.TryLoadGateBaseline (DRagLint.Refactor.GateBaselineCache.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.CLI.CycleFix, DRagLint.Refactor.CompileGate, DRagLint.Refactor.GateBaselineCache, DRagLint.Refactor.ScratchGate</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TBuildOutcome = record
    /// <summary>True when msbuild exited 0 and printed no `error E`/`fatal F` line.</summary>
    Ok: Boolean;
    /// <summary>The distinct dcc error lines, trimmed, in log order (empty when Ok).</summary>
    Errors: TArray<string>;
    /// <summary>Wall-clock seconds of the build.</summary>
    Seconds: Double;
    /// <summary>True when the build ran past its time limit and was killed (Ok is False).</summary>
    TimedOut: Boolean;
    /// <summary>Every dcc message of the build -- errors, warnings and hints -- once each, in log order (DccMessages).
    /// Empty when the build did not run or was killed.</summary>
    Messages: TArray<TCompilerFinding>;
    /// <summary>The msbuild log as read; empty when the build did not run or was killed. ApplyGated reads the
    /// build proof (TGateProof) from it.</summary>
    Log: string;
    /// <summary>Not empty: no build ran, because it would overwrite the project's own output at a place that cannot be moved; the text
    /// names it and the switch that allows it. It is the only entry of Errors then.</summary>
    OwnOutput: string;
  end;

  /// <summary>One bounded repair (R4) the compile gate made; an item of `repairs[]` in cycle-fix/1.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.CompileGate.pas), DRagLint.CLI.CycleFix.CompileAfter (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.TryRepair (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.TryRepair.AddRepair (DRagLint.CLI.CycleFix.pas)</para>
  /// <para>Used in units: DRagLint.CLI.CycleFix, DRagLint.Refactor.CompileGate</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepair = record
    /// <summary>The dcc code repaired: E2003, E2015 or E2010.</summary>
    Code: string;
    /// <summary>The file the dcc line names, as found in the build tree.</summary>
    FilePath: string;
    /// <summary>The line the dcc line names.</summary>
    Line: Integer;
    /// <summary>What was changed, in words.</summary>
    Action: string;
  end;

  /// <summary>The result of the after-gate (CompileAfter).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.CycleFix.pas) ?, DRagLint.CLI.CycleFix.CompileAfter (DRagLint.CLI.CycleFix.pas) ?, DRagLint.CLI.CycleFix.RunCycleFixGroups (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.RunHubSurfaceFix (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.CompileAfterWith (DRagLint.Refactor.CompileGate.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.CycleFix, DRagLint.Refactor.CompileGate</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCompileAfterResult = record
    /// <summary>True when the last build was clean.</summary>
    Ok: Boolean;
    /// <summary>The dcc error lines of the last build.</summary>
    Errors: TArray<string>;
    /// <summary>The repairs made between the first and the second build; empty = no retry.</summary>
    Repairs: TArray<TRepair>;
    /// <summary>1, or 2 when a repair was retried.</summary>
    Builds: Integer;
    /// <summary>Seconds of every build together.</summary>
    Seconds: Double;
    /// <summary>True when the last build was killed at its time limit.</summary>
    TimedOut: Boolean;
    /// <summary>Every dcc message of the last build (TBuildOutcome.Messages).</summary>
    Messages: TArray<TCompilerFinding>;
    /// <summary>The msbuild log of the last build (TBuildOutcome.Log).</summary>
    Log: string;
  end;

  /// <summary>What build 2 proved about the rewritten units (GATE-A, 1.66).</summary>
  /// <remarks>
  /// Before build 2 ApplyGated puts a `{$MESSAGE HINT 'dlgp-...'}` directive at the very top of every changed .pas /
  /// .dpr / .dpk (after a UTF-8 BOM; a UTF-16 file carries none) and takes it out again before it returns. No other
  /// file is touched. The gate builds with `msbuild /t:Build /p:DCC_Hints=true`: the whole closure is compiled and a
  /// project that hides hints shows them, so a rewritten unit whose hint is missing from the log was not compiled by
  /// this build. An .inc carries no proof: the unit that includes it may switch hints off before the include.
  /// gpNone: no rewritten file can carry a proof (no changed .pas / .dpr / .dpk, or build 2 did not run to its end).
  /// gpProved: build 2 compiled every rewritten source file.
  /// gpNotCompiled: some rewritten source file's hint is missing: the refusal CGateNotCompiled.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.CompileGate.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGateProof = (gpNone, gpProved, gpNotCompiled);

  /// <summary>What WriteAll wrote and everything RollBack needs to undo it.</summary>
  /// <remarks>
  /// Owns no object; the original bytes are held in memory, so a rollback never depends on
  /// the backup files.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.CycleFix.pas) ?, declaration (DRagLint.Refactor.CompileGate.pas) ?, DRagLint.CLI.CycleFix.WriteAll (DRagLint.CLI.CycleFix.pas) ?, DRagLint.Refactor.CompileGate.MakeDirs (DRagLint.Refactor.CompileGate.pas) ?, DRagLint.Refactor.CompileGate.WriteStaged (DRagLint.Refactor.CompileGate.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.CLI.CycleFix, DRagLint.Refactor.CompileGate</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TApplyTransaction = record
    /// <summary>The project paths written, new files first, in write order.</summary>
    Written: TArray<string>;
    /// <summary>The new files among Written.</summary>
    NewFiles: TArray<string>;
    /// <summary>Every existing file the plan touches (written or not: a repair may edit it).</summary>
    Held: TArray<string>;
    /// <summary>The original bytes of Held, index for index.</summary>
    Originals: TArray<TBytes>;
    /// <summary>The original last-write times of Held (UTC), restored with the bytes so the index sees no change.</summary>
    Stamps: TArray<TDateTime>;
    /// <summary>The "orig -&gt; backup" lines of the backups made (empty with --no-backup).</summary>
    Backups: TArray<string>;
    /// <summary>The backup files made.</summary>
    BackupPaths: TArray<string>;
    /// <summary>The folders created for new files, outermost first.</summary>
    CreatedDirs: TArray<string>;
    /// <summary>recovery.txt in the project folder ('' with --no-backup).</summary>
    RecoveryPath: string;
    /// <summary>True when recovery.txt existed before the write.</summary>
    RecoveryExisted: Boolean;
    /// <summary>Its bytes before the write.</summary>
    RecoveryBefore: TBytes;
    /// <summary>Its last-write time (UTC) before the write.</summary>
    RecoveryStamp: TDateTime;
    /// <summary>Why the write failed; '' when it succeeded.</summary>
    Error: string;
    /// <summary>When the write failed: the files the rollback could not restore; '' = restored.</summary>
    RollbackFailure: string;
  end;

  /// <summary>One bounded repair pass over the dcc lines of a failed after-build (CompileAfterWith).</summary>
  /// <param name="pErrors">The dcc lines of the failed build.</param>
  /// <returns>The repairs made; empty = nothing repairable, no second build.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.CompileAfterWith (DRagLint.Refactor.CompileGate.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGateRepairFunc = reference to function(const pErrors: TArray<string>): TArray<TRepair>;

  /// <summary>The bytes a rewrite wants one existing file to hold.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.CLI.VerifyEdit.pas) ?, [drag-lint]declaration (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]declaration (DRagLint.Refactor.DmSplitApply.pas) ?, [drag-lint]declaration (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]declaration (DRagLint.Refactor.VerbShape.pas) ?, [drag-lint]DRagLint.CLI.DataModuleSplit.WriteText (DRagLint.CLI.DataModuleSplit.pas) ?, [drag-lint]DRagLint.CLI.ExtractSuperclass.Apply (DRagLint.CLI.ExtractSuperclass.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.RepoParamArray.RunGate (DRagLint.CLI.RepoParamArray.pas) ?, [drag-lint]DRagLint.CLI.Support.EditedFiles (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.Refactor.DmSplitApply.DmSplitApplyPreview (DRagLint.Refactor.DmSplitApply.pas) ?, [drag-lint]DRagLint.Refactor.DmSplitApply.TSplitBuilder.Run (DRagLint.Refactor.DmSplitApply.pas),
  /// [drag-lint]DRagLint.Refactor.DmSplitApply.TSplitBuilder.SplitDfm (DRagLint.Refactor.DmSplitApply.pas), [drag-lint]DRagLint.Refactor.DmSplitApply.TSplitBuilder.SplitUnit (DRagLint.Refactor.DmSplitApply.pas), [drag-lint]DRagLint.Refactor.ExtractInterface.RunExtractInterface (DRagLint.Refactor.ExtractInterface.pas) ?, [drag-lint]DRagLint.Refactor.NarrowParam.BuildGateFiles (DRagLint.Refactor.NarrowParam.pas) ?, [drag-lint]DRagLint.Refactor.NarrowParam.RunNarrowParam (DRagLint.Refactor.NarrowParam.pas) ?, [drag-lint]DRagLint.Refactor.RedundantCast.BuildGateFiles (DRagLint.Refactor.RedundantCast.pas) ?, [drag-lint]DRagLint.Refactor.RenameProof.RenameGateFiles (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.UnwithApply (DRagLint.Refactor.Unwith.pas), [drag-lint]DRagLint.Refactor.VerbShape.ApplyFilesThroughScratch (DRagLint.Refactor.VerbShape.pas) ?, [drag-lint]DRagLint.Refactor.VerbShape.ApplyOneFileThroughScratch (DRagLint.Refactor.VerbShape.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DataModuleSplit, [drag-lint]DRagLint.CLI.ExtractSuperclass, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.RepoParamArray, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.VerifyEdit, [drag-lint]DRagLint.Refactor.CompileGate, [drag-lint]DRagLint.Refactor.DmSplitApply, [drag-lint]DRagLint.Refactor.ExtractInterface, [drag-lint]DRagLint.Refactor.NarrowParam, [drag-lint]DRagLint.Refactor.RedundantCast, [drag-lint]DRagLint.Refactor.RenameProof, [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.Refactor.VerbShape</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGateFile = record
    /// <summary>The file, absolute. In TGateRequest.Files it must exist; in TGateRequest.NewFiles it must NOT (2.2 D07).</summary>
    Path: string;
    /// <summary>Its full new content.</summary>
    Bytes: TBytes;
  end;

  /// <summary>A rewrite to pass through the gate (ApplyGated).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]declaration (DRagLint.Refactor.DmSplitApply.pas) ?, [drag-lint]declaration (DRagLint.Refactor.ScratchGate.pas) ?, [drag-lint]DRagLint.CLI.DataModuleSplit.RunApply (DRagLint.CLI.DataModuleSplit.pas), [drag-lint]DRagLint.CLI.RepoParamArray.RunGate (DRagLint.CLI.RepoParamArray.pas), [drag-lint]DRagLint.CLI.Support.RunEditsGate (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.LSP.Feature.Rename.CompileGateReason (DRagLint.LSP.Feature.Rename.pas), [drag-lint]DRagLint.Refactor.CompileGate.ApplyGated (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.Refactor.DmSplitApply.DmSplitApplyGated (DRagLint.Refactor.DmSplitApply.pas) ?, [drag-lint]DRagLint.Refactor.NarrowParam.RunNarrowParam (DRagLint.Refactor.NarrowParam.pas), [drag-lint]DRagLint.Refactor.RedundantCast.RunRedundantCastFix (DRagLint.Refactor.RedundantCast.pas),
  /// [drag-lint]DRagLint.Refactor.RenameProof.ApplyRenameGated (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.ScratchGate.ApplyThroughScratch (DRagLint.Refactor.ScratchGate.pas) ?, [drag-lint]DRagLint.Refactor.ScratchGate.ProveInScratch (DRagLint.Refactor.ScratchGate.pas) ?, [drag-lint]DRagLint.Refactor.Unwith.UnwithApply (DRagLint.Refactor.Unwith.pas), [drag-lint]DRagLint.Refactor.VerbShape.ApplyFilesThroughScratch (DRagLint.Refactor.VerbShape.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DataModuleSplit, [drag-lint]DRagLint.CLI.RepoParamArray, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.LSP.Feature.Rename, [drag-lint]DRagLint.Refactor.CompileGate, [drag-lint]DRagLint.Refactor.DmSplitApply, [drag-lint]DRagLint.Refactor.NarrowParam, [drag-lint]DRagLint.Refactor.RedundantCast, [drag-lint]DRagLint.Refactor.RenameProof, [drag-lint]DRagLint.Refactor.ScratchGate, [drag-lint]DRagLint.Refactor.Unwith, [drag-lint]DRagLint.Refactor.VerbShape</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGateRequest = record
    /// <summary>The .dproj to build; its folder holds the backups' recovery.txt.</summary>
    Project: string;
    /// <summary>win32 / win64 (any case); '' = the project's own (GatePlatform).</summary>
    Platform: string;
    /// <summary>The verb's name in the progress lines, e.g. 'lint --fix'.</summary>
    Verb: string;
    /// <summary>The recovery.txt block's header.</summary>
    Header: string;
    /// <summary>--no-backup: no `.BCK&lt;n&gt;` copies and no recovery.txt.</summary>
    NoBackup: Boolean;
    /// <summary>--rsvars, expanded; '' = the Studio the registry / BDS names.</summary>
    RsVars: string;
    /// <summary>The folder of the builds' .bat files and logs: outside the project.</summary>
    LogDir: string;
    /// <summary>The rewrite.</summary>
    Files: TArray<TGateFile>;
    /// <summary>2.1 (extract-interface --own-unit): files the rewrite CREATES (any kind: a .pas, its .dfm, ...). 2.2 D07:
    /// one that exists, is named twice or is also in Files refuses CGateFileExists before any build (nothing written).
    /// They are written after the baseline build and before Files (missing folders are made), a .pas carries the build
    /// proof like a changed source, recovery.txt names each ("new: path"), and a rollback deletes them and the folders
    /// made for them -- and nothing else. Preview them with Preview.PreviewAddCreate (same bytes). nil = none.</summary>
    NewFiles: TArray<TGateFile>;
    /// <summary>2.13 (rename of a unit): files that go away, because NewFiles holds their content under a new name. Their bytes are held in memory, they
    /// are deleted after every other write and before the after build, and a rollback puts them back. nil = none.</summary>
    Removed: TArray<string>;
    /// <summary>Optional repair pass; nil = none.</summary>
    Repair: TGateRepairFunc;
    /// <summary>The other .dproj files that compile the rewritten units (E-RENAME-MULTIPROJECT): each is built before the
    /// write and after it, on the same terms as Project; any failure refuses or rolls back, naming it. The repair pass
    /// does not run for them.</summary>
    AlsoProjects: TArray<string>;
    /// <summary>1.62 OWED-FIX (find-unit --apply): True = a Project that does not build BEFORE the write is not refused
    /// (dirty-baseline); the write goes on and is kept only when the project builds AFTER it, as always. A baseline that
    /// TIMES OUT still refuses. AlsoProjects keep the strict rule. False (the default) = refused, nothing written.</summary>
    BaselineMayFail: Boolean;
  end;

  /// <summary>What ApplyGated did.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.ExtractSuperclass.pas) ?, [drag-lint]declaration (DRagLint.CLI.FixWrite.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]declaration (DRagLint.Refactor.DmSplitApply.pas) ?, [drag-lint]declaration (DRagLint.Refactor.RenameProof.pas) ?, [drag-lint]declaration (DRagLint.Refactor.ScratchGate.pas) ?, [drag-lint]declaration (DRagLint.Refactor.VerbShape.pas) ?, [drag-lint]DRagLint.CLI.DataModuleSplit.RunApply (DRagLint.CLI.DataModuleSplit.pas), [drag-lint]DRagLint.CLI.DataModuleSplit.WriteJson (DRagLint.CLI.DataModuleSplit.pas) ?, [drag-lint]DRagLint.CLI.DataModuleSplit.WriteText (DRagLint.CLI.DataModuleSplit.pas) ?, [drag-lint]DRagLint.CLI.FixWrite.TFixWrite.Take (DRagLint.CLI.FixWrite.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyEditsGatedRetry (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.GateErrorFiles (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.RepoParamArray.ApplyAll (DRagLint.CLI.RepoParamArray.pas) ?, [drag-lint]DRagLint.CLI.RepoParamArray.NoteGate (DRagLint.CLI.RepoParamArray.pas) ?, [drag-lint]DRagLint.CLI.RepoParamArray.RunGate (DRagLint.CLI.RepoParamArray.pas) ?, [drag-lint]DRagLint.CLI.Support.ApplyEditsGated (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.RunEditsGate (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.LSP.Feature.Rename.CompileGateReason (DRagLint.LSP.Feature.Rename.pas) ?, [drag-lint]DRagLint.Refactor.CompileGate.ApplyGated (DRagLint.Refactor.CompileGate.pas), [drag-lint]DRagLint.Refactor.CompileGate.GateMessageReport (DRagLint.Refactor.CompileGate.pas) ?, [drag-lint]DRagLint.Refactor.DmSplitApply.DmSplitApplyGated (DRagLint.Refactor.DmSplitApply.pas), [drag-lint]DRagLint.Refactor.ExtractInterface.PrintJson (DRagLint.Refactor.ExtractInterface.pas) ?, [drag-lint]DRagLint.Refactor.ExtractInterface.PrintText (DRagLint.Refactor.ExtractInterface.pas) ?,
  /// [drag-lint]DRagLint.Refactor.ExtractInterface.RunExtractInterface (DRagLint.Refactor.ExtractInterface.pas), [drag-lint]DRagLint.Refactor.LazyInit.RunLazyInit (DRagLint.Refactor.LazyInit.pas), [drag-lint]DRagLint.Refactor.NarrowParam.RunNarrowParam (DRagLint.Refactor.NarrowParam.pas), [drag-lint]DRagLint.Refactor.RedundantCast.RunRedundantCastFix (DRagLint.Refactor.RedundantCast.pas), [drag-lint]DRagLint.Refactor.RenameProof.ApplyRenameGated (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.ScratchGate.ApplyThroughScratch (DRagLint.Refactor.ScratchGate.pas), [drag-lint]DRagLint.Refactor.ScratchGate.ProveInScratch (DRagLint.Refactor.ScratchGate.pas), [drag-lint]DRagLint.Refactor.VerbShape.ApplyFilesThroughScratch (DRagLint.Refactor.VerbShape.pas) ?, [drag-lint]DRagLint.Refactor.VerbShape.ApplyOneFileThroughScratch (DRagLint.Refactor.VerbShape.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DataModuleSplit, [drag-lint]DRagLint.CLI.ExtractSuperclass, [drag-lint]DRagLint.CLI.FixWrite, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.RepoParamArray, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.LSP.Feature.Rename, [drag-lint]DRagLint.Refactor.CompileGate, [drag-lint]DRagLint.Refactor.DmSplitApply, [drag-lint]DRagLint.Refactor.ExtractInterface, [drag-lint]DRagLint.Refactor.LazyInit, [drag-lint]DRagLint.Refactor.NarrowParam, [drag-lint]DRagLint.Refactor.RedundantCast, [drag-lint]DRagLint.Refactor.RenameProof, [drag-lint]DRagLint.Refactor.ScratchGate, [drag-lint]DRagLint.Refactor.VerbShape</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGateOutcome = record
    /// <summary>True when the files are written and the project builds.</summary>
    Applied: Boolean;
    /// <summary>'' when Applied; else one of the CGate* refusal kinds.</summary>
    Refusal: string;
    /// <summary>One line for the user: the first dcc line, the write error, the rollback's state.</summary>
    Detail: string;
    /// <summary>True when files were written and then restored.</summary>
    RolledBack: Boolean;
    /// <summary>True when the restore itself failed: the project may be PARTLY changed.</summary>
    RollbackFailed: Boolean;
    /// <summary>The baseline build.</summary>
    Baseline: TBuildOutcome;
    /// <summary>2.2 FIXERGATE: True when build 1 was NOT run: the source tree is the one the last gated run's build 2 compiled clean
    /// (GateBaselineCache), so its messages stand in for build 1; Baseline.Seconds is 0. The after-build always runs.</summary>
    BaselineCached: Boolean;
    /// <summary>The after gate.</summary>
    After: TCompileAfterResult;
    /// <summary>What was written, and the backups.</summary>
    Tx: TApplyTransaction;
    /// <summary>True when build 1 (the baseline of Project) ran to its end, clean or not.</summary>
    BeforeBuilt: Boolean;
    /// <summary>Every message of build 1 of Project -- errors, warnings and hints -- kept whether it passed or not (P14).</summary>
    BeforeMessages: TArray<TCompilerFinding>;
    /// <summary>True when build 2 (the last after-build of Project) ran to its end, clean or not.</summary>
    AfterBuilt: Boolean;
    /// <summary>Every message of build 2 of Project.</summary>
    AfterMessages: TArray<TCompilerFinding>;
    /// <summary>When Applied: the warnings and hints of build 2 that build 1 did not have (NewCompilerMessages).</summary>
    NewMessages: TArray<TCompilerFinding>;
    /// <summary>When Applied: how many warnings and hints of build 1 build 2 no longer has.</summary>
    GoneMessages: Integer;
    /// <summary>What build 2 proved about the rewritten source files (TGateProof). gpNotCompiled comes with the
    /// refusal CGateNotCompiled; gpProved with Applied; gpNone when nothing could carry a proof or an earlier
    /// refusal ended the run.</summary>
    Proof: TGateProof;
    /// <summary>The rewritten source files build 2 proved it compiled.</summary>
    Proved: TArray<string>;
    /// <summary>The rewritten source files build 2 did not compile (gpNotCompiled).</summary>
    Unproved: TArray<string>;
  end;

var
  GRsVars    : string; // W6 C7: --rsvars, expanded; '' = TStudioEnv
  GBuildTimeoutMs: Cardinal = INFINITE; // --build-timeout in ms; INFINITE = no limit (CDefaultBuildTimeoutS)
  GStandDown : TControlChannel; // the run's control channel (RunCycleFix); nil = not listening
  GCancelTaken: Boolean; // a stand-down request was taken: every later child wait raises at once
  GScratchCited: Boolean; // a message of this run names a file in its scratch: DeleteDefaultScratch keeps it
  GProgressDb : string; // the run's --db, expanded: the progress lines name the `stop-now --db` that cancels it
  /// <summary>The verb the progress lines name.</summary>
  GGateVerb: string = 'cycles --fix';


/// <summary>Builds a whole project with msbuild, the recipe of tools\score-cycle-playbook.ps1
/// Invoke-Build: a generated `.bat` calls rsvars.bat, changes to the project folder and runs
/// `msbuild /t:Build /p:Config=Debug /p:Platform=&lt;p&gt; /v:minimal`, output to pLogPath.</summary>
/// <param name="pProject">The .dproj to build.</param>
/// <param name="pPlatform">win32 / win64 (any case); '' = the project's own (GatePlatform).</param>
/// <param name="pLogPath">The build log; the `.bat` is written next to it (same name, .bat).
/// Its folder is created; neither file is in the project.</param>
/// <param name="pWhat">The step the progress names, e.g. 'baseline build'.</param>
/// <param name="pFolders">Where the output goes; nil = folders for this build alone. The caller frees them.</param>
/// <returns>Ok, the distinct `error E`/`fatal F` lines and the seconds taken. A missing rsvars.bat
/// gives Ok = False with one line saying so (CompilerAvailable tells beforehand).</returns>
/// <exception cref="ECompileGateCancelled">A stand-down request arrived on the run's control channel while
/// the build ran: the build's process tree was killed.</exception>
/// <remarks>
/// The build writes into pFolders (without them: folders of its own, deleted at the end), never into the folders of the project; its
/// build events do not run, which is said once on stderr. A project whose build writes to a place that cannot be moved is not built:
/// OwnOutput names the place. --build-in-project (GBuildInProject) builds as the project says. The build is UNBOUNDED by default (owner ruling
/// 2026-10-26); --build-timeout &lt;s&gt; bounds it: a run past the limit is killed with its whole process tree
/// (a job object) and returns Ok = False, TimedOut = True and one `build-timeout` line. The test seam
/// DRAGLINT_CYCLEFIX_BUILD_TIMEOUT_MS (milliseconds, so a test can force an instant timeout) overrides
/// the flag for a project under %TEMP% / C:\TEMP only.
/// While it waits the build reports progress (owner ruling D4, 2026-11-03): `&lt;GGateVerb&gt;: &lt;pWhat&gt; --
/// started`, then every 10 s `&lt;GGateVerb&gt;: &lt;pWhat&gt; -- &lt;n&gt; s ...` on stderr, and the heartbeat step
/// `&lt;pWhat&gt; &lt;n&gt; s` (the IDE status strip).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.BaselineCompile (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.ApplyGated (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.CompileAfterWith (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.ScratchGate.BuildMirror (DRagLint.Refactor.ScratchGate.pas)</para>
/// <para>Calls: Default, DRagLint.Core.DelphiName.TNameRegEx.Matches/3, DRagLint.Core.DirWalk.TryCreateFolder, DRagLint.Core.StudioEnv.TStudioEnv.PreferCompiler64, DRagLint.Refactor.BuildOutputs.NoProjectFile, DRagLint.Refactor.BuildOutputs.TCheckFolders.Create, DRagLint.Refactor.CompileGate.BuildEnvBat, DRagLint.Refactor.CompileGate.BuildTimeoutMs, DRagLint.Refactor.CompileGate.CiteScratch, DRagLint.Refactor.CompileGate.CompilerAvailable (+19 more)</para>
/// <para>Returns: Default(TBuildOutcome)</para>
/// <para>Complexity: 17 (cyclomatic, outer body), 77 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Matches"/>
/// <seealso cref="DRagLint.Core.DirWalk.TryCreateFolder"/>
/// <seealso cref="DRagLint.Core.StudioEnv.TStudioEnv.PreferCompiler64"/>
/// <seealso cref="DRagLint.Refactor.BuildOutputs.NoProjectFile"/>
/// <seealso cref="DRagLint.Refactor.BuildOutputs.TCheckFolders.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunMsBuild(const pProject, pPlatform, pLogPath: string; const pWhat: string = 'build'; pFolders: TCheckFolders = nil): TBuildOutcome;

/// <summary>True when the RAD Studio rsvars.bat RunMsBuild calls exists.</summary>
/// <returns>False when no Studio root resolves (TStudioEnv: $BDS, the registry, the fallback) or
/// its rsvars.bat is missing.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.PassBaselineGate (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.DocExamples.Hindrance (DRagLint.CLI.DocExamples.pas), DRagLint.Refactor.CompileGate.ApplyGated (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.RunMsBuild (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.ScratchGate.ApplyThroughScratch (DRagLint.Refactor.ScratchGate.pas)</para>
/// <para>Calls: DRagLint.Refactor.CompileGate.BuildEnvBat</para>
/// <para>Returns: (Bat &lt;&gt; '') and TFile.Exists(Bat)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.BuildEnvBat"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompilerAvailable: Boolean;

/// <summary>The Studio build-environment batch: --rsvars when given (GRsVars), else the repo's one Studio-root
/// resolver; '' when no root resolves.</summary>
/// <returns>The path of rsvars.bat, or ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.PassBaselineGate (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.ApplyGated (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.CompilerAvailable (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.OutputsOf (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.RunMsBuild (DRagLint.Refactor.CompileGate.pas) (+2 more)</para>
/// <para>Calls: DRagLint.Core.StudioEnv.TStudioEnv.RootOrEmpty, DRagLint.Core.StudioEnv.TStudioEnv.RsvarsBat</para>
/// <para>Returns: if TStudioEnv.RootOrEmpty = '' then ''</para>
/// <seealso cref="DRagLint.Core.StudioEnv.TStudioEnv.RootOrEmpty"/>
/// <seealso cref="DRagLint.Core.StudioEnv.TStudioEnv.RsvarsBat"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildEnvBat: string;

/// <summary>Runs pCmd as a child in its own job object and waits at most pTimeoutMs (INFINITE = no limit).</summary>
/// <param name="pWhat">The step the progress names.</param>
/// <param name="pCmd">The command line.</param>
/// <param name="pOutFile">'' or the file that receives the child's stdout and stderr.</param>
/// <param name="pTimeoutMs">The limit; on expiry the whole job is terminated.</param>
/// <param name="pTimedOut">True when the limit was hit.</param>
/// <param name="pEngineChild">True when the child is a `cycles --fix`, which stands down by itself.</param>
/// <returns>The exit code, or -1 after a kill.</returns>
/// <exception cref="EOSError">The child cannot start.</exception>
/// <exception cref="ECompileGateCancelled">A stand-down request was taken.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.AllIteration (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.NextGroup (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.RerunAfterReindex (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.VerifyAfterCore (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.OutputsOf (DRagLint.Refactor.CompileGate.pas) (+3 more)</para>
/// <para>Calls: AssignProcessToJobObject, Cardinal, CloseHandle, CreateFile, CreateJobObject, CreateProcess, DRagLint.Core.ControlChannel.TControlChannel.RequestEvent, DRagLint.Core.DirWalk.TryCreateFolder, DRagLint.Refactor.CompileGate.ReportWaitProgress, DRagLint.Refactor.CompileGate.StandDownChild (+19 more)</para>
/// <para>Returns: -1; Integer(Code)</para>
/// <para>Complexity: 23 (cyclomatic, outer body), 87 lines (full implementation)</para>
/// <para>Mutates: pTimedOut (out)</para>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.RequestEvent"/>
/// <seealso cref="DRagLint.Core.DirWalk.TryCreateFolder"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.ReportWaitProgress"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.StandDownChild"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.TakeStandDown"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunBounded(const pWhat, pCmd, pOutFile: string; pTimeoutMs: Cardinal; out pTimedOut: Boolean;
  pEngineChild: Boolean = False): Integer;

/// <summary>The drag-lint exe a fix's proof step spawns (a re-index of the edited unit).</summary>
/// <returns>The file DRAGLINT_EXE names when it exists, else the running exe (ParamStr(0)).</returns>
/// <remarks>2.4 PREVIEWJSON24: the engine can run inside a host that is not drag-lint (the DLTester in-process route), where ParamStr(0)
/// is the host and the child was the host again and exited 3; the host names the engine in DRAGLINT_EXE. A stale or
/// empty DRAGLINT_EXE falls back to ParamStr(0), so a normal run is unchanged.</remarks>
function EngineExePath: string;

/// <summary>True when pPath lies under C:\TEMP, %TEMP%, the system temp folder (GetTempPath, which reads %TMP%
/// first) or the user's own temp folder %LOCALAPPDATA%\Temp: the scope of every test seam.</summary>
/// <param name="pPath">The path.</param>
/// <returns>True under any of the four roots.</returns>
/// <remarks>
/// 1.52 BK-VERIFY: a runner that builds its fixture under [IO.Path]::GetTempPath() lands in %TMP%; with
/// %TEMP% = C:\TEMP and %TMP% elsewhere the seam used to miss it.
/// 1.66 TAILS166-I: DLTester points TEMP/TMP at <run root>\tmp and writes fixtures to the sibling
/// <run root>\work; with the run root under %LOCALAPPDATA%\Temp no root matched and every seam (the B23
/// no-project lift among them) stayed off. Existing paths and roots are compared by their LONG spelling,
/// so an 8.3 %TEMP% (C:\Users\SOMEON~1\...) matches a long-spelled path and the other way round.
/// Every caller still needs its own seam variable; this only widens WHERE a seam may act.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.BreakSeam (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.ChildExe (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.PrepareChildOutput (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.ProbeSpec (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.LintRun.FixEditsUnderTestSeam (DRagLint.CLI.LintRun.pas) (+7 more)</para>
/// <para>Calls: DRagLint.Refactor.CompileGate.IsUnderTemp.Under, DRagLint.Refactor.CompileGate.LongSpelling, IncludeTrailingPathDelimiter, System.StrUtils.StartsText, System.SysUtils.GetEnvironmentVariable</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.IsUnderTemp.Under"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.LongSpelling"/>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsUnderTemp(const pPath: string): Boolean;

/// <summary>The time limit of a build of pProject: --build-timeout (INFINITE = none, the default), or the test seam
/// DRAGLINT_CYCLEFIX_BUILD_TIMEOUT_MS (milliseconds) for a project under %TEMP% / C:\TEMP.</summary>
/// <param name="pProject">The project.</param>
/// <returns>The limit in milliseconds.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.AnnounceSeams (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.OutputsOf (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.RunMsBuild (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Calls: DRagLint.Refactor.CompileGate.IsUnderTemp, System.SysUtils.GetEnvironmentVariable, System.SysUtils.StrToIntDef</para>
/// <para>Returns: GBuildTimeoutMs; Seam</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.IsUnderTemp"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <seealso cref="System.SysUtils.StrToIntDef"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildTimeoutMs(const pProject: string): Cardinal;

/// <summary>The stand-down request, if one is pending: takes it and remembers that it was taken.</summary>
/// <returns>False when there is none, or the listener withdrew it a moment ago.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.CompileGate.RunBounded (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.NarrowParam.TNarrowPlanner.Decide (DRagLint.Refactor.NarrowParam.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.Decide (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.ReadAllRows (DRagLint.Refactor.RedundantCast.pas), DRagLint.Refactor.RedundantCast.TCastPlanner.StandDownProbe (DRagLint.Refactor.RedundantCast.pas)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.TControlChannel.StandDownRequested</para>
/// <para>Returns: GCancelTaken</para>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.StandDownRequested"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TakeStandDown: Boolean;

/// <summary>The text a message uses to cite pPath, a file in this run's scratch.</summary>
/// <param name="pPath">The file.</param>
/// <param name="pFmt">The format, with one %s.</param>
/// <returns>Format(pFmt, [pPath]) when the file exists (the scratch is then kept at exit), else ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.AllIteration (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.NextGroup (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.VerifyAfterCore (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.RunMsBuild (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Calls: System.SysUtils.Format/2</para>
/// <para>Returns: Format(pFmt, [pPath])</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CiteScratch(const pPath, pFmt: string): string;

/// <summary>A scratch name under C:\TEMP that does not exist now.</summary>
/// <param name="pTail">The name's tail, e.g. '_build'.</param>
/// <returns>The directory name with a trailing delimiter; nothing is created.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.BuildScratchDir (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.DefaultShadowDir (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.DataModuleSplit.RunApply (DRagLint.CLI.DataModuleSplit.pas), DRagLint.CLI.RepoParamArray.RunGate (DRagLint.CLI.RepoParamArray.pas), DRagLint.CLI.Support.RunEditsGate (DRagLint.CLI.Support.pas) (+6 more)</para>
/// <para>Calls: Copy, GetCurrentProcessId, System.SysUtils.Format/2, System.SysUtils.GetEnvironmentVariable, System.SysUtils.GUIDToString/1, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.IntToStr/1, System.SysUtils.TGUIDHelper.NewGuid</para>
/// <para>Returns: Format('%sdraglint_cyclefix_%s%s\', [Root, Pid, pTail]); Format('%sdraglint_cyclefix_%s_%s%s\', [Root, Pid, Copy(GUIDToString(TGUID.NewGuid), CGuidHexFrom, CGuidHexLen), pTail])</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <seealso cref="System.SysUtils.GUIDToString"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FreshScratchName(const pTail: string): string;

  /// <summary>One dcc error line, parsed (ParseDccLine).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.CycleFix.DccErrorsToJson (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.TryRepair (DRagLint.CLI.CycleFix.pas) ?, DRagLint.CLI.CycleFix.TryRepair.AddRepair (DRagLint.CLI.CycleFix.pas) ?, DRagLint.CLI.CycleFix.TryRepair.RepairCast (DRagLint.CLI.CycleFix.pas) ?, DRagLint.Refactor.CompileGate.ParseDccLine (DRagLint.Refactor.CompileGate.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.CLI.CycleFix, DRagLint.CLI.RepoParamArray, DRagLint.Refactor.CompileGate</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
type
  TDccLine = record
    /// <summary>The file the line names.</summary>
    FileName: string;
    /// <summary>The line it names.</summary>
    Line: Integer;
    /// <summary>E2003, F2047, ...</summary>
    Code: string;
    /// <summary>The message.</summary>
    Message: string;
  end;

/// <summary>Parses `File.pas(57): error E2015: Message [proj]` (msbuild) or `[dcc64 Error] File.pas(57): E2015 Message` (dcc).</summary>
/// <param name="pText">The line.</param>
/// <param name="pLine">Receives the parts.</param>
/// <returns>False when it is neither.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.DccErrorsToJson (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.TryRepair (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.RepoParamArray.RefuseNamedUnits (DRagLint.CLI.RepoParamArray.pas)</para>
/// <para>Calls: Default, DRagLint.Core.DelphiName.TNameRegEx.Match/3, System.SysUtils.StrToIntDef, System.SysUtils.Trim, System.SysUtils.UpperCase/1</para>
/// <para>Returns: M.Success</para>
/// <para>Mutates: pLine (out)</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
/// <seealso cref="System.SysUtils.StrToIntDef"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.UpperCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseDccLine(const pText: string; out pLine: TDccLine): Boolean;

/// <summary>The first line in [pFrom, pTo) matching pPattern, case-insensitively.</summary>
/// <param name="pLines">The lines.</param>
/// <param name="pPattern">The regular expression.</param>
/// <param name="pFrom">First index.</param>
/// <param name="pTo">One past the last index.</param>
/// <returns>The index, or -1.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.TryRepair.RepairPointer (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.AddToUses (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.SectionNameOf (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.SectionRange (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, System.Classes.TStrings.Get</para>
/// <para>Returns: -1</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
/// <seealso cref="System.Classes.TStrings.Get"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LineIndexOf(pLines: TStrings; const pPattern: string; pFrom, pTo: Integer): Integer;

/// <summary>interface / implementation / program: the section holding 0-based line pIdx.</summary>
/// <param name="pLines">The unit's lines.</param>
/// <param name="pIdx">The line.</param>
/// <returns>The section's name.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.TryRepair.QueueUses (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.ExtractInterface.Units.AddToSectionUses (DRagLint.Refactor.ExtractInterface.Units.pas), DRagLint.Refactor.NarrowParam.BuildGateFiles (DRagLint.Refactor.NarrowParam.pas), DRagLint.Refactor.NarrowParam.BuildNarrowEdits (DRagLint.Refactor.NarrowParam.pas)</para>
/// <para>Calls: DRagLint.Refactor.CompileGate.LineIndexOf, System.Classes.TStrings.GetCount</para>
/// <para>Returns: if LineIndexOf(pLines, '^\s*interface\b', 0, pLines.Count) &gt;= 0 then 'interface'</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.LineIndexOf"/>
/// <seealso cref="System.Classes.TStrings.GetCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SectionNameOf(pLines: TStrings; pIdx: Integer): string;

/// <summary>Adds pLeaf as the first entry of the section's uses clause (a section without one gets one).</summary>
/// <param name="pLines">The unit's lines; edited in place.</param>
/// <param name="pSection">interface / implementation / program (SectionNameOf).</param>
/// <param name="pLeaf">The unit to add.</param>
/// <returns>False when it is there already or the section has no place for it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.TryRepair (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.ExtractInterface.Units.AddToSectionUses (DRagLint.Refactor.ExtractInterface.Units.pas), DRagLint.Refactor.NarrowParam.BuildGateFiles (DRagLint.Refactor.NarrowParam.pas), DRagLint.Refactor.NarrowParam.BuildNarrowEdits (DRagLint.Refactor.NarrowParam.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Match/3, DRagLint.Refactor.CompileGate.LineIndexOf, DRagLint.Refactor.CompileGate.SectionRange, DRagLint.Refactor.CompileGate.UsesEntries, System.Classes.TStrings.Get, System.Classes.TStrings.Insert, System.Classes.TStrings.Put, System.StrUtils.MatchText, System.SysUtils.Trim</para>
/// <para>Returns: True</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.LineIndexOf"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.SectionRange"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.UsesEntries"/>
/// <seealso cref="System.Classes.TStrings.Get"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AddToUses(pLines: TStrings; const pSection, pLeaf: string): Boolean;

/// <summary>pPaths expanded, each once (case-insensitive), in first-seen order.</summary>
/// <param name="pPaths">The paths.</param>
/// <returns>The distinct full paths.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.CompileGate.WriteStaged (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.SysUtils.ExpandFileName, System.SysUtils.LowerCase/1</para>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Contains"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DistinctPaths(const pPaths: TArray<string>): TArray<string>;

/// <summary>Writes a staged result into the project: all files or none.</summary>
/// <param name="pTouched">Every existing file the rewrite touches.</param>
/// <param name="pNew">The new files.</param>
/// <param name="pProjectDir">The project folder (recovery.txt; the write-failure test seam's scope).</param>
/// <param name="pNoBackup">--no-backup: no `.BCK&lt;n&gt;` copies and no recovery.txt.</param>
/// <param name="pStaged">The bytes a path is to hold; raises when there are none.</param>
/// <param name="pHeader">The recovery.txt block's header, from the changed and new file counts.</param>
/// <param name="pTx">Receives what was written and what a rollback needs.</param>
/// <param name="pGone">Files to delete after the writes; held like the touched ones.</param>
/// <returns>True when every file was written; False when anything failed, in which case the
/// project is already rolled back (pTx.Error says why, pTx.RollbackFailure what could not be restored).</returns>
/// <exception cref="EInOutError"><!-- drag-lint:auto exc -->the new unit's file already exists: %s</exception>
/// <remarks>
/// Order: every touched file's original bytes are read into memory; unless pNoBackup each
/// changed file is copied to its NextBackupName sibling and a recovery.txt block is appended
/// (AppendRecoveryBlock) BEFORE any write; then the new files are written, then the changed
/// files. A file whose staged bytes equal the original is not written. Each write passes FailWriteForTests
/// (DRAGLINT_TEST_FAIL_WRITE_AT).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.WriteAll (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.ApplyGated (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Refactor.CompileGate.BackUpChanged, DRagLint.Refactor.CompileGate.DistinctPaths, DRagLint.Refactor.CompileGate.MakeDirs, DRagLint.Refactor.CompileGate.RollBack, DRagLint.Refactor.CompileGate.SameBytes, DRagLint.Refactor.CompileGate.WriteStaged.WriteOne, FailWriteForTests, IsUnderTemp (+13 more)</para>
/// <para>Returns: True; False</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: pTx (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.BackUpChanged"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.DistinctPaths"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.MakeDirs"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.RollBack"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WriteStaged(const pTouched, pNew: TArray<string>; const pProjectDir: string; pNoBackup: Boolean;
  const pStaged: TFunc<string, TBytes>; const pHeader: TFunc<Integer, Integer, string>;
  out pTx: TApplyTransaction; const pGone: TArray<string> = nil): Boolean;

/// <summary>The lines a gated verb prints about its two builds (P14).</summary>
/// <param name="pOutcome">What ApplyGated did.</param>
/// <returns>One `compile gate: ...` line each: the counts of build 1, every error of build 1, the counts of build 2,
/// every error of build 2, and when the rewrite was applied the new warnings and hints of build 2 (or that there are
/// none), how many of build 1 are gone, and the build proof (`compile gate: proof: ...` for gpProved; nothing for
/// gpNone). Empty when no build ran.</returns>
/// <remarks>
/// Pure. The caller decides the stream (the CLI writes them to stderr).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DataModuleSplit.RunApply (DRagLint.CLI.DataModuleSplit.pas), DRagLint.CLI.ExtractSuperclass.Apply (DRagLint.CLI.ExtractSuperclass.pas), DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.RepoParamArray.NoteGate (DRagLint.CLI.RepoParamArray.pas), DRagLint.CLI.Support.RunEditsGate (DRagLint.CLI.Support.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Refactor.CompileGate.GateMessageReport.Build, DRagLint.Refactor.CompileGate.GateMessageReport.Shown, SameText, System.SysUtils.Format/2</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 44 lines (full implementation)</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.GateMessageReport.Build"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.GateMessageReport.Shown"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GateMessageReport(const pOutcome: TGateOutcome): TArray<string>;

/// <summary>The after gate: builds the written project, repairs once and builds again.</summary>
/// <param name="pBuildProject">The .dproj to build.</param>
/// <param name="pPlatform">As RunMsBuild.</param>
/// <param name="pLogDir">Folder for the .bat and logs (after-1.log, after-2.log).</param>
/// <param name="pRepair">The repair pass; nil = none.</param>
/// <param name="pFolders">As RunMsBuild.</param>
/// <returns>Ok, the last build's errors, the repairs and the build count and time.</returns>
/// <remarks>
/// Rolls nothing back: on not Ok the caller restores the transaction.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.CompileAfter (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.ApplyGated (DRagLint.Refactor.CompileGate.pas)</para>
/// <para>Calls: Default, DRagLint.Refactor.CompileGate.RunMsBuild, pRepair, System.SysUtils.Format/2, System.SysUtils.IncludeTrailingPathDelimiter</para>
/// <para>Returns: Default(TCompileAfterResult)</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.RunMsBuild"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompileAfterWith(const pBuildProject, pPlatform, pLogDir: string; const pRepair: TGateRepairFunc; pFolders: TCheckFolders = nil): TCompileAfterResult;

/// <summary>Undoes WriteAll byte-identically.</summary>
/// <param name="pTx">The transaction WriteAll returned.</param>
/// <returns>'' when every file is restored; else the files that could not be, with the reason.</returns>
/// <remarks>
/// Restores every held original whose bytes changed (a repair's edits included) with its last-write time, deletes
/// the new files and the folders made for them, the backups made, and restores recovery.txt (or
/// deletes it when the write created it). When any of those steps FAILED the backups and recovery.txt are kept
/// (2.5: they are the way back from a partly changed project). Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.ApplyGroup (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.CancelledApply (DRagLint.CLI.CycleFix.pas), DRagLint.Refactor.CompileGate.ApplyGated.RollBackAs (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.CompileGate.WriteStaged (DRagLint.Refactor.CompileGate.pas), DRagLint.Refactor.Unwith.UnwithApply (DRagLint.Refactor.Unwith.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Refactor.CompileGate.DeleteIfPresent, DRagLint.Refactor.CompileGate.RollBack.Attempt, DRagLint.Refactor.CompileGate.SameBytes, pStep, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: string.Join('; ', Fails.ToArray)</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 56 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.DeleteIfPresent"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.RollBack.Attempt"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.SameBytes"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RollBack(const pTx: TApplyTransaction): string;

/// <summary>Removes the backups of a write that BUILT: the `.BCK&lt;n&gt;` copies and the recovery.txt block this write added
/// (2.5 LINTFIXLITTER25).</summary>
/// <param name="pTx">The transaction of an applied write (TGateOutcome.Tx).</param>
/// <returns>'' when the backups and the block are gone; else what could not be removed (the files stay, the run is still good).</returns>
/// <remarks>
/// A write that did not build is rolled back by RollBack, which restores the originals and removes the backups itself; a
/// rollback that FAILED keeps them and recovery.txt names them -- DiscardBackups is never called then. recovery.txt is put
/// back to its pre-write bytes and last-write time, or deleted when this write created it. Never raises.
/// </remarks>
function DiscardBackups(const pTx: TApplyTransaction): string;

/// <summary>The one way a rewrite outside `cycles --fix` reaches the disk: baseline build, all-or-nothing write
/// under backups, after build (one repair pass when the request has one), rollback on any failure.</summary>
/// <param name="pReq">The rewrite.</param>
/// <returns>Applied, or the refusal with its detail. Never raises.</returns>
/// <exception cref="EInOutError"><!-- drag-lint:auto exc -->nothing staged for %s; via DRagLint.Refactor.CompileGate.WriteStaged: the new unit's file already exists: %s</exception>
/// <remarks>
/// Nothing is written when the baseline does not build. Build proof (GATE-A, 1.66; TGateProof): build 2 must show
/// it compiled every changed .pas / .dpr / .dpk, else CGateNotCompiled rolls back; the proof directives are
/// gone from every file when it returns. Test seam: DRAGLINT_GATE_TEST_BREAK=1, for a project
/// under %TEMP% / C:\TEMP, puts a line dcc rejects at the top of the first written file before the after build, so a guard can
/// prove the rollback on a rewrite that is itself sound.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoParamArray.RunGate (DRagLint.CLI.RepoParamArray.pas), DRagLint.CLI.Support.RunEditsGate (DRagLint.CLI.Support.pas), DRagLint.Refactor.DmSplitApply.DmSplitApplyGated (DRagLint.Refactor.DmSplitApply.pas), DRagLint.Refactor.NarrowParam.RunNarrowParam (DRagLint.Refactor.NarrowParam.pas), DRagLint.Refactor.RedundantCast.RunRedundantCastFix (DRagLint.Refactor.RedundantCast.pas) (+4 more)</para>
/// <para>Calls: Copy, Default, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Refactor.BuildOutputs.TCheckFolders.Create, DRagLint.Refactor.CompileGate.ApplyGated.CacheKey, DRagLint.Refactor.CompileGate.ApplyGated.IsOwnOutput, DRagLint.Refactor.CompileGate.ApplyGated.ProofRefused, DRagLint.Refactor.CompileGate.ApplyGated.RollBackAs, DRagLint.Refactor.CompileGate.BuildEnvBat, DRagLint.Refactor.CompileGate.CompileAfterWith (+34 more)</para>
/// <para>Returns: Outcome</para>
/// <para>Complexity: 40 (cyclomatic, outer body), 252 lines (full implementation)</para>
/// <para>Catches: ECompileGateCancelled (swallowed); Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
/// <seealso cref="DRagLint.Refactor.BuildOutputs.TCheckFolders.Create"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.ApplyGated.CacheKey"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.ApplyGated.IsOwnOutput"/>
/// <seealso cref="DRagLint.Refactor.CompileGate.ApplyGated.ProofRefused"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyGated(const pReq: TGateRequest): TGateOutcome;

/// <summary>Opens the control channel of a gated `--apply` run, so `drag-lint stop-now` and the IDE's Cancel
/// reach it while it waits on a build (E-NARROW-CHANNEL).</summary>
/// <param name="pVerb">The verb hosting the run; must be one ControlChannelEnabledFor accepts.</param>
/// <param name="pDb">The run's --db; the channel answers `stop-now --db` for it.</param>
/// <returns>True when the channel listens (GStandDown is set). False when the verb does not listen or the
/// pipe could not start (said on stderr: a cancel then kills the run instead of rolling it back).</returns>
/// <exception cref="EInvalidOperation"><!-- drag-lint:auto exc -->via DRagLint.Core.ControlChannel.TControlChannel.Create: TControlChannel must be created on the main thread -- the one the listener has to wake</exception>
/// <remarks>
/// Main thread only. Pair with CloseGateStandDown in a finally. A request taken while ApplyGated
/// builds kills the build and rolls back: ApplyGated returns Refusal = CGateCancelled.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoRedundantCastFix (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoCreateEnumHelper (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoCreateOverload (DRagLint.CLI.OtherVerbs.pas) (+8 more)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.BatchChannel, DRagLint.Core.ControlChannel.ControlChannelEnabledFor, DRagLint.Core.ControlChannel.TControlChannel.Create, DRagLint.Core.ControlChannel.TControlChannel.Start, System.SysUtils.ExpandFileName, Writeln</para>
/// <para>Returns: False; True</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BatchChannel"/>
/// <seealso cref="DRagLint.Core.ControlChannel.ControlChannelEnabledFor"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Create"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.Start"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OpenGateStandDown(const pVerb, pDb: string): Boolean;

/// <summary>Closes the channel OpenGateStandDown opened; a pending or taken request is answered `exiting`.</summary>
/// <remarks>
/// Safe when no channel is open. Call after the run's files are rolled back or kept.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoRedundantCastFix (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoCreateEnumHelper (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoCreateOverload (DRagLint.CLI.OtherVerbs.pas) (+8 more)</para>
/// <para>Calls: DRagLint.Core.ControlChannel.BatchChannel, DRagLint.Core.ControlChannel.TControlChannel.StandDownComplete</para>
/// <seealso cref="DRagLint.Core.ControlChannel.BatchChannel"/>
/// <seealso cref="DRagLint.Core.ControlChannel.TControlChannel.StandDownComplete"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CloseGateStandDown;

implementation

uses
  DRagLint.Core.BackupFile { RequireWritable },
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  System.IOUtils, System.StrUtils, System.RegularExpressions, DRagLint.Core.DelphiName, System.Diagnostics, System.Math,
  System.Generics.Collections,
  DRagLint.Convert.Backup, DRagLint.Core.StudioEnv, DRagLint.Refactor.GateBaselineCache, DRagLint.Refactor.TextEdit, DRagLint.Diagnostics.CompileCheck;  // dl:ok circular-uses@271d -- REVIEWED 2026-12-21 implementation-section back-reference between the gate and its baseline cache; no interface cycle

const
  CDefaultPlatform = 'win64';
  CMsPerSec        = 1000;
  CChildStandDownMs = 60 * 1000; // how long a child `cycles --fix` gets to roll back after a forwarded stand-down
  CPipeConnectMs    = 2000;  // how long to wait for a child's control pipe to accept the forwarded request
  CChildKillWaitMs = 5000;  // how long to wait for a killed child to exit
  CKilledExitCode  = 1;     // the exit code a killed child is given
  { Progress of a child wait (owner ruling D4, 2026-11-03: no time limit -- show progress, let the user
    cancel). The heartbeat step is refreshed every CProgressTickMs (the IDE status strip reads it); a
    stderr line repeats every CProgressLineMs. tests\autotest\run_cyclefix_progress.ps1 pins both. }
  CProgressTickMs   = 1000;
  CProgressLineMs   = 10 * 1000;
  CSectionStop   = '^\s*(type|const|var|threadvar|resourcestring|procedure|function|constructor|destructor|' +
                   'class|begin|initialization|finalization|exports|end\.)\b';

// The text a message uses to cite pPath, a file in this run's scratch: Format(pFmt, [pPath]) when the file
// exists -- and the scratch is then kept at exit (E18 final review F5, amended) -- else '' (a message never
// names a file that is not there, e.g. the log of a build killed before msbuild opened it).
function CiteScratch(const pPath, pFmt: string): string;
begin
  if not TFile.Exists(pPath) then Exit('');
  GScratchCited:= True;
  Result:= Format(pFmt, [pPath]);
end;

// A scratch name under %TEMP% (the system temp folder when TEMP is unset) that does not exist NOW: the pid-based name, else the same with a random
// suffix. A leftover dir of an earlier process with this pid is therefore never reused (its contents
// never reach a build) and never deleted: whatever exists under a picked name at the end of the run,
// THIS run created.
function FreshScratchName(const pTail: string): string;
const
  CGuidHexFrom = 2; // past the opening brace
  CGuidHexLen  = 8;
var
  Pid, Root: string;
begin
  { DRAGLINT_TEST_SCRATCH_PID (test seam, only names a dir under C:\TEMP): stands in for the pid, so a runner
    can plant the would-be name before the run }
  Root:= GetEnvironmentVariable('TEMP');
  if (Root = '') or not TDirectory.Exists(Root) then Root:= TPath.GetTempPath;
  Root:= IncludeTrailingPathDelimiter(Root);
  Pid:= GetEnvironmentVariable('DRAGLINT_TEST_SCRATCH_PID');
  if Pid = '' then Pid:= IntToStr(GetCurrentProcessId);
  Result:= Format('%sdraglint_cyclefix_%s%s\', [Root, Pid, pTail]);
  if TDirectory.Exists(Result) then
    Result:= Format('%sdraglint_cyclefix_%s_%s%s\', [Root, Pid, Copy(GUIDToString(TGUID.NewGuid), CGuidHexFrom, CGuidHexLen), pTail]);
end;

{ The Studio build-environment batch, from the repo's one Studio-root resolver (T17b D4:
  run_studio_root_guard); '' when no root resolves. }
function BuildEnvBat: string;
begin
  if GRsVars <> '' then Exit(GRsVars);  { W6 C7: --rsvars }
  Result:= if TStudioEnv.RootOrEmpty = '' then '' else TStudioEnv.RsvarsBat;
end;

function CompilerAvailable: Boolean;
begin
  var Bat:= BuildEnvBat;
  Result:= (Bat <> '') and TFile.Exists(Bat);
end;

/// <summary>Every dcc message of a build log: errors, warnings and hints, each (file, line, code, message) once, in
/// log order.</summary>
/// <param name="pLog">The msbuild or dcc output.</param>
/// <returns>The parsed messages (TCompileChecker.ParseLine), the trailing `[project]` msbuild appends cut from the
/// message.</returns>
/// <remarks>Pure. A line that is no dcc message (msbuild banners, the BUILD_EXITCODE line) is skipped.</remarks>
function DccMessages(const pLog: string): TArray<TCompilerFinding>; forward;

/// <summary>The warnings and hints of build 2 that build 1 did not have.</summary>
/// <param name="pBefore">Every message of build 1.</param>
/// <param name="pAfter">Every message of build 2.</param>
/// <param name="pGone">Receives how many warnings and hints of build 1 build 2 no longer has.</param>
/// <returns>The new warnings and hints, in build-2 order; errors and information lines are never in it.</returns>
/// <remarks>Pure. A message is matched by file, code and message text, never by line: the rewrite between the builds
/// moves lines. Matching counts: a hint build 1 had once and build 2 has twice is one new hint.</remarks>
function NewCompilerMessages(const pBefore, pAfter: TArray<TCompilerFinding>; out pGone: Integer): TArray<TCompilerFinding>; forward;

function MsBuildPlatform(const pPlatform: string): string;
begin
  if SameText(pPlatform, 'win32') then Result:= 'Win32'
  else if (pPlatform = '') or SameText(pPlatform, CDefaultPlatform) then Result:= 'Win64'
  else Result:= pPlatform;
end;

// The distinct `error E....` / `fatal F....` lines of a build log, trimmed, in log order.
function DccErrorLines(const pLog: string): TArray<string>;
var
  L: TList<string>;
begin
  L:= TList<string>.Create;
  try
    for var M in TNameRegEx.Matches(pLog, '^.*\b(error|fatal) [EF]\d{4}\b.*$', [roMultiLine]) do
    begin
      var S:= Trim(M.Value);
      if not L.Contains(S) then L.Add(S);
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

{ pPath expanded, with its 8.3 parts in their long spelling when the path exists (GetLongPathName); a path that
  does not exist keeps the spelling ExpandFileName gives it. }
function LongSpelling(const pPath: string): string;
begin
  Result:= ExpandFileName(pPath);
  var N:= GetLongPathName(PChar(Result), nil, 0);
  if N = 0 then Exit;
  var Buf: string;
  SetLength(Buf, N);
  N:= GetLongPathName(PChar(Result), PChar(Buf), N);
  if (N > 0) and (N < Cardinal(Length(Buf))) then Result:= Copy(Buf, 1, N);
end;

function IsUnderTemp(const pPath: string): Boolean;
var
  Full: string;

  function Under(const pRoot: string): Boolean;
  begin
    Result:= (pRoot <> '') and StartsText(IncludeTrailingPathDelimiter(LongSpelling(pRoot)), Full);
  end;

begin
  Full:= LongSpelling(pPath);
  var UserTemp:= GetEnvironmentVariable('LOCALAPPDATA');
  if UserTemp <> '' then UserTemp:= TPath.Combine(UserTemp, 'Temp');
  Result:= StartsText('C:\TEMP\', Full) or // dl:ok hardcoded-absolute-path@485b -- the test seams' fixed scratch root (ruling T10)
    Under(GetEnvironmentVariable('TEMP')) or Under(TPath.GetTempPath) or Under(UserTemp);
end;

// The time limit of a build of pProject: --build-timeout (INFINITE = none, the default), or the test seam
// DRAGLINT_CYCLEFIX_BUILD_TIMEOUT_MS (milliseconds) for a project under %TEMP% / C:\TEMP. The seam stays
// beside the flag on purpose: the flag counts whole seconds, and a test that must time out the FIRST build
// before it can finish needs a limit of 1 ms.
function BuildTimeoutMs(const pProject: string): Cardinal;
begin
  Result:= GBuildTimeoutMs;
  var Seam:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_CYCLEFIX_BUILD_TIMEOUT_MS'), 0);
  if (Seam > 0) and IsUnderTemp(pProject) then Result:= Seam;
end;

// The stand-down request, if one is pending: takes it (the listener can no longer withdraw it) and remembers
// that it was taken. False when there is none, or the listener withdrew it a moment ago.
function TakeStandDown: Boolean;
begin
  if not GCancelTaken and (GStandDown <> nil) and GStandDown.StandDownRequested then GCancelTaken:= True;
  Result:= GCancelTaken;
end;

// A stand-down taken while pPI ran: a child `cycles --fix` (pEngineChild) is asked to stand down in turn and
// given CChildStandDownMs to roll back and exit -- True, its exit code in pCode; otherwise (or when it does not
// exit in time) the whole job is terminated and False is returned.
function StandDownChild(const pPI: TProcessInformation; pJob: THandle; pEngineChild: Boolean; out pCode: Integer): Boolean;
var
  Code: Cardinal;
begin
  pCode:= -1;
  if pEngineChild then
  begin
    var Reply, Err: string;
    { blocks until the child answers: `exiting` once it rolled back and closed its stores, else `busy` }
    ControlRequest(ControlPipeNameFor(pPI.dwProcessId), CONTROL_MSG_SHUTDOWN + #9 + IntToStr(CChildStandDownMs),
      CPipeConnectMs, Reply, Err);
    if WaitForSingleObject(pPI.hProcess, CChildStandDownMs) = WAIT_OBJECT_0 then
    begin
      GetExitCodeProcess(pPI.hProcess, Code);
      pCode:= Integer(Code);
      Exit(True);
    end;
  end;
  if pJob <> 0 then TerminateJobObject(pJob, CKilledExitCode)
  else TerminateProcess(pPI.hProcess, CKilledExitCode);
  WaitForSingleObject(pPI.hProcess, CChildKillWaitMs);
  Result:= False;
end;

{ Runs pCmd as a child in its own job object and waits at most pTimeoutMs (INFINITE = no limit). pOutFile
  <> '': the child's stdout and stderr go to that file (created). On expiry the WHOLE job is terminated (a
  cmd.exe -> msbuild -> dcc tree dies with it) and pTimedOut is set. Returns the exit code, or -1 after a
  kill. Raises EOSError when the child cannot start. Replaces TCompileChecker.RunCommand for the gate's
  builds: that one waits INFINITE (CompileCheck.pas), and stays so for its callers.
  CANCEL (lane X-BT): the wait also watches the run's stand-down request (GStandDown). Once it is taken the
  child is stopped (StandDownChild) and ECompileGateCancelled is raised -- except for a child `cycles --fix`
  (pEngineChild) that stood down by itself: its exit code is returned, so the caller relays its own
  (rolled-back) result. A request taken earlier raises before anything is spawned.
  PROGRESS (lane 142-cyc, owner ruling D4): pWhat names the step ('baseline build', 're-index', ...). The
  run says `cycles --fix: <pWhat> -- started` on stderr, then every CProgressLineMs `... -- <n> s ...`, and
  keeps the heartbeat step at `<pWhat> <n> s` (refreshed every CProgressTickMs), which is what the IDE's
  status strip shows. Main thread only, so a progress line never lands inside a document on stdout. }
procedure ReportWaitProgress(const pWhat: string; pElapsedMs: UInt64; pLine: Boolean; pTimeoutMs: Cardinal);
begin
  var Secs:= pElapsedMs div CMsPerSec;
  BeatStep(Format('%s %d s', [pWhat, Secs]));
  { v210 TAILS21B: the line said "no time limit" also under --build-timeout }
  var Limit: string:= if pTimeoutMs = INFINITE then 'no time limit' else Format('time limit %d s', [pTimeoutMs div CMsPerSec]);
  if pLine then
    Writeln(ErrOutput, Format(GGateVerb + ': %s -- %d s (%s; Cancel, or drag-lint stop-now --db "%s", stops it)',
      [pWhat, Secs, Limit, GProgressDb]));
end;

function EngineExePath: string;
begin
  Result:= GetEnvironmentVariable('DRAGLINT_EXE');
  if (Result = '') or not FileExists(Result) then Result:= ParamStr(0);
end;

function RunBounded(const pWhat, pCmd, pOutFile: string; pTimeoutMs: Cardinal; out pTimedOut: Boolean;
  pEngineChild: Boolean = False): Integer;
var
  SA     : TSecurityAttributes;
  SI     : TStartupInfo;
  PI     : TProcessInformation;
  Job    : THandle;
  Output : THandle;
  Code   : Cardinal;
  Waits  : array[0..1] of THandle;
begin
  Result:= -1; { every path below Exit()s with a value or raises; this is the -1 of "no exit code" }
  pTimedOut:= False;
  if GCancelTaken then raise ECompileGateCancelled.Create('cancelled');
  Output:= INVALID_HANDLE_VALUE;
  FillChar(SI, SizeOf(SI), 0);
  SI.cb         := SizeOf(SI);
  SI.dwFlags    := STARTF_USESHOWWINDOW;
  SI.wShowWindow:= SW_HIDE;
  if pOutFile <> '' then
  begin
    SA.nLength:= SizeOf(SA);
    SA.lpSecurityDescriptor:= nil;
    SA.bInheritHandle:= True;
    TryCreateFolder(ExtractFilePath(pOutFile));
    Output:= CreateFile(PChar(pOutFile), GENERIC_WRITE, FILE_SHARE_READ, @SA, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if Output = INVALID_HANDLE_VALUE then RaiseLastOSError;
    SI.dwFlags   := SI.dwFlags or STARTF_USESTDHANDLES;
    SI.hStdOutput:= Output;
    SI.hStdError := Output;
    SI.hStdInput := 0;
  end;
  Job:= CreateJobObject(nil, nil);
  try
    var Cmd:= pCmd;
    UniqueString(Cmd);
    if not CreateProcess(nil, PChar(Cmd), nil, nil, pOutFile <> '', CREATE_NO_WINDOW or CREATE_SUSPENDED, nil, nil, SI, PI) then  // dl:ok unsafe-shellexecute@5152, taint-command-injection@5152 -- the gate's own generated .bat, or this engine (ParamStr(0)) on the run's own --db / --project
      RaiseLastOSError;
    try
      if Job <> 0 then AssignProcessToJobObject(Job, PI.hProcess);
      ResumeThread(PI.hThread);
      Waits[0]:= PI.hProcess;
      if GStandDown <> nil then Waits[1]:= GStandDown.RequestEvent;
      var Started:= GetTickCount64;
      var Deadline:= if pTimeoutMs = INFINITE then High(UInt64) else Started + pTimeoutMs;
      var NextLine:= Started + CProgressLineMs;
      Writeln(ErrOutput, GGateVerb, ': ', pWhat, ' -- started');
      ReportWaitProgress(pWhat, 0, False, pTimeoutMs);
      repeat
        var Tick:= GetTickCount64;
        var Left:= if Deadline = High(UInt64) then INFINITE else Cardinal(Max(Int64(Deadline) - Int64(Tick), 0));
        var Rc:= WaitForMultipleObjects(if GStandDown <> nil then 2 else 1, @Waits[0], False, Min(Left, CProgressTickMs));
        if (Rc = WAIT_TIMEOUT) and (GetTickCount64 < Deadline) then
        begin
          { a progress tick, not the limit }
          Tick:= GetTickCount64;
          ReportWaitProgress(pWhat, Tick - Started, Tick >= NextLine, pTimeoutMs);
          if Tick >= NextLine then NextLine:= Tick + CProgressLineMs;
          Continue;
        end;
        if Rc = WAIT_OBJECT_0 then
        begin
          GetExitCodeProcess(PI.hProcess, Code);
          Exit(Integer(Code));
        end;
        if Rc = WAIT_OBJECT_0 + 1 then
        begin
          if not TakeStandDown then Continue; { withdrawn by the listener a moment ago: keep waiting }
          var Stood: Integer;
          if StandDownChild(PI, Job, pEngineChild, Stood) then Exit(Stood);
          raise ECompileGateCancelled.Create('cancelled');
        end;
        { WAIT_TIMEOUT (or a failed wait): the limit is up }
        pTimedOut:= True;
        if Job <> 0 then TerminateJobObject(Job, CKilledExitCode)
        else TerminateProcess(PI.hProcess, CKilledExitCode);
        WaitForSingleObject(PI.hProcess, CChildKillWaitMs);
        Exit(-1);
      until False;
    finally
      CloseHandle(PI.hThread);
      CloseHandle(PI.hProcess);
    end;
  finally
    if Job <> 0 then CloseHandle(Job);
    if Output <> INVALID_HANDLE_VALUE then CloseHandle(Output);
  end;
end;

{ The batch file of every gate build: the environment of RAD Studio, the folder of the project, msbuild with its output in pLog. }
procedure WriteBuildBat(const pBat, pProject, pSwitches, pLog: string);
begin
  TFile.WriteAllText(pBat, string.Join(#13#10, [
    '@echo off',
    Format('call "%s"', [BuildEnvBat]),
    Format('cd /d "%s"', [ExcludeTrailingPathDelimiter(ExtractFilePath(pProject))]),
    Format('msbuild %s > "%s" 2>&1', [pSwitches, pLog]),
    { redirection FIRST: `echo X=%ERRORLEVEL%>> f` expands to `X=0>> f`, a redirect of handle 0 }
    Format('>> "%s" echo BUILD_EXITCODE=%%ERRORLEVEL%%', [pLog])]) + #13#10, TEncoding.ASCII);  // dl:ok locale-sensitive-conversion@415c -- diagnostic / batch text, not data; locale formatting is harmless here -- SLZ-S10 2026-11-22
end;

var
  GOutputs: TDictionary<string, TProjectOutputs>;  // what msbuild said about each project of this run, so that it is asked once

{ What the project says about its output: asked from msbuild once per project, platform and content of the project file. }
function OutputsOf(const pProject, pPlatform, pLogDir: string): TProjectOutputs;
const
  READ_LIMIT_MS: Cardinal = 5 * 60 * 1000;  // msbuild reads a project in about a second; a shorter --build-timeout counts here too
begin
  var Stamp: TDateTime;
  if not FileAge(pProject, Stamp) then Stamp:= 0;
  var Key:= LowerCase(pProject) + '|' + pPlatform + '|' + FloatToStr(Stamp) + '|' + BuildEnvBat;
  if GOutputs.TryGetValue(Key, Result) then Exit;
  var Dir:= TPath.Combine(pLogDir, 'outputs');
  TryCreateFolder(Dir);
  var Probe  := TPath.Combine(Dir, ExtractFileName(pProject));
  var OutFile:= TPath.Combine(Dir, 'outputs.txt');
  var Bat    := TPath.Combine(Dir, 'outputs.bat');
  if TFile.Exists(OutFile) then TFile.Delete(OutFile);
  TFile.WriteAllText(Probe, ProbeText(pProject, OutFile), TEncoding.UTF8);
  WriteBuildBat(Bat, Probe, Format('/t:%s /p:Config=Debug /p:Platform=%s /v:minimal "%s"', [CProbeTarget, pPlatform, Probe]), TPath.Combine(Dir, 'outputs.log'));
  var TimedOut: Boolean;
  RunBounded('output folders of ' + ExtractFileName(pProject), 'cmd.exe /c ""' + Bat + '""', '', Min(READ_LIMIT_MS, BuildTimeoutMs(pProject)), TimedOut);
  Result:= ReadOutputs(pProject, Dir, OutFile);
  GOutputs.Add(Key, Result);
  if (Length(Result.Events) > 0) and (Length(Result.Fixed) = 0) then
    Writeln(ErrOutput, Format('%s: note: the check builds of %s do not run its build events (%s) and write into temporary folders; %s builds as the project says',
      [GGateVerb, ExtractFileName(pProject), string.Join(', ', Result.Events), CBuildInProjectFlag]));
end;

{ Did the build miss a file or package it may only find when it writes where the project says, or an event makes? }
function MissesAFile(const pErrors: TArray<string>): Boolean;
begin
  for var S in pErrors do
    if TNameRegEx.IsMatch(S, '\b(E1026|F1026|E2202|F2613|F2063|E2225)\b') then Exit(True);
  Result:= False;
end;

function RunMsBuild(const pProject, pPlatform, pLogPath: string; const pWhat: string; pFolders: TCheckFolders): TBuildOutcome;
begin
  Result:= Default(TBuildOutcome);
  if not CompilerAvailable then
  begin
    Result.Errors:= ['cannot build: the RAD Studio build environment was not found: ' + BuildEnvBat];
    Exit;
  end;
  var Project:= ExpandFileName(pProject);
  if not EndsText('proj', Project) then
  begin
    var Missing:= NoProjectFile(Project);
    if Missing <> '' then
    begin
      Result.Errors:= [Missing];
      Exit;
    end;
    Project:= ChangeFileExt(Project, '.dproj');
  end;
  var Log:= ExpandFileName(pLogPath);
  var Bat:= ChangeFileExt(Log, '.bat');
  TryCreateFolder(ExtractFilePath(Log));
  System.SysUtils.DeleteFile(Log); // a stale log of an earlier run must not be read as this one's; absent = fine
  { DCC_Hints=true (GATE-A): a project that hides hints still shows them here, so the build proof's hints reach the
    log, and build 1 and build 2 report the same kind of messages }
  var BuildPlatform:= MsBuildPlatform(GatePlatform(Project, pPlatform));
  var Switches:= Format('/t:Build /p:Config=Debug /p:Platform=%s /p:DCC_Hints=true /v:minimal "%s"', [BuildPlatform, Project]);
  TStudioEnv.PreferCompiler64(BuildEnvBat);
  var Watch:= TStopwatch.StartNew;
  var Limit:= BuildTimeoutMs(Project);
  if GBuildInProject then
  begin
    WriteBuildBat(Bat, Project, Switches, Log);
    RunBounded(pWhat, 'cmd.exe /c ""' + Bat + '""', '', Limit, Result.TimedOut);
  end
  else
  begin
    var Outputs:= OutputsOf(Project, BuildPlatform, ExtractFilePath(Log));
    if Length(Outputs.Fixed) > 0 then
    begin
      Result.OwnOutput:= Format('the build of %s writes to a place of its own that a check cannot move: %s; %s builds as the project says and overwrites it',
        [ExtractFileName(Project), string.Join(', ', Outputs.Fixed), CBuildInProjectFlag]);
      Result.Errors:= [Result.OwnOutput];
      Exit;
    end;
    var Folders:= if pFolders <> nil then pFolders else TCheckFolders.Create(ChangeFileExt(Log, '') + '-out');
    try
      { the search path alone can be longer than a command line: a response file }
      var Response:= ChangeFileExt(Log, '.rsp');
      TFile.WriteAllText(Response, string.Join(#13#10, Folders.Switches(Project, Outputs)) + #13#10, TEncoding.UTF8);
      WriteBuildBat(Bat, Project, Format('"@%s" %s', [Response, Switches]), Log);
      Folders.HoldBeside(Project);
      try
        RunBounded(pWhat, 'cmd.exe /c ""' + Bat + '""', '', Limit, Result.TimedOut);
      finally
        Folders.PutBack;
      end;
    finally
      if pFolders = nil then Folders.Free;
    end;
  end;
  Result.Seconds:= Watch.Elapsed.TotalSeconds;
  if Result.TimedOut then
  begin
    Result.Errors:= [Format('build-timeout: msbuild did not finish within %d ms and was killed', [Limit]) + CiteScratch(Log, '; see %s')];
    Exit;
  end;
  var Text:= if TFile.Exists(Log) then TFile.ReadAllText(Log, TEncoding.ANSI) else '';
  Result.Errors:= DccErrorLines(Text);
  Result.Messages:= DccMessages(Text);
  Result.Log:= Text;
  Result.Ok:= ContainsStr(Text, 'BUILD_EXITCODE=0') and (Length(Result.Errors) = 0);
  if not Result.Ok and (Length(Result.Errors) = 0) then
    for var M in TNameRegEx.Matches(Text, '^.*\berror MSB\d+\b.*$', [roMultiLine]) do Result.Errors:= Result.Errors + [Trim(M.Value)];
  if not Result.Ok and (Length(Result.Errors) = 0) then
    Result.Errors:= ['msbuild failed without a dcc error line' + CiteScratch(Log, '; see %s')];
  if not GBuildInProject and MissesAFile(Result.Errors) then
    Result.Errors:= Result.Errors + [Format('(the check build writes into temporary folders and runs no build event; if the missing file comes from there, use %s)', [CBuildInProjectFlag])];
end;

function DccMessages(const pLog: string): TArray<TCompilerFinding>;
var
  Seen: TDictionary<string, Boolean>;
  Found: TList<TCompilerFinding>;
begin
  Seen := TDictionary<string, Boolean>.Create;
  Found:= TList<TCompilerFinding>.Create;
  try
    for var Raw in pLog.Split([#10]) do
    begin
      var F: TCompilerFinding;
      if not TCompileChecker.ParseLine(Trim(Raw), F) then Continue;
      { msbuild ends every line with ` [<the .dproj>]`: not part of what dcc said }
      F.Message:= TNameRegEx.Replace(F.Message, '\s*\[[^\[\]]*\]\s*$', '');
      var Key:= LowerCase(F.RawPath) + '|' + IntToStr(F.LineNo) + '|' + F.Code + '|' + F.Message;
      if Seen.ContainsKey(Key) then Continue;
      Seen.Add(Key, True);
      Found.Add(F);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Seen.Free;
  end;
end;

// A warning or hint, matched across two builds: file, code and text, not the line (the rewrite moves lines).
function MessageMatchKey(const pF: TCompilerFinding): string;
begin
  Result:= LowerCase(pF.RawPath) + '|' + pF.Code + '|' + pF.Message;
end;

function IsWarningOrHint(const pF: TCompilerFinding): Boolean;
begin
  Result:= SameText(pF.Severity, 'Warning') or SameText(pF.Severity, 'Hint');
end;

function NewCompilerMessages(const pBefore, pAfter: TArray<TCompilerFinding>; out pGone: Integer): TArray<TCompilerFinding>;
var
  Left: TDictionary<string, Integer>;
begin
  Result:= nil;
  pGone := 0;
  Left:= TDictionary<string, Integer>.Create;
  try
    for var F in pBefore do
      if IsWarningOrHint(F) then
      begin
        var N: Integer;
        Left.TryGetValue(MessageMatchKey(F), N);
        Left.AddOrSetValue(MessageMatchKey(F), N + 1);
      end;
    for var F in pAfter do
    begin
      if not IsWarningOrHint(F) then Continue;
      var N: Integer;
      if Left.TryGetValue(MessageMatchKey(F), N) and (N > 0) then Left[MessageMatchKey(F)]:= N - 1
      else Result:= Result + [F];
    end;
    for var N in Left.Values do Inc(pGone, N);
  finally
    Left.Free;
  end;
end;

function GateMessageReport(const pOutcome: TGateOutcome): TArray<string>;

  function Shown(const pF: TCompilerFinding): string;
  begin
    Result:= Format('%s(%d): %s %s', [pF.RawPath, pF.LineNo, pF.Code, pF.Message]);
  end;

  { the counts line, then every error line; pRawErrors stand in when no error line parsed (a timeout, a broken msbuild) }
  procedure Build(const pTag, pWhen: string; const pMessages: TArray<TCompilerFinding>; const pRawErrors: TArray<string>;
    var pLines: TArray<string>);
  begin
    var Errors, Warnings, Hints: Integer;
    Errors:= 0;
    Warnings:= 0;
    Hints:= 0;
    for var F in pMessages do
      if SameText(F.Severity, 'Error') then Inc(Errors)
      else if SameText(F.Severity, 'Warning') then Inc(Warnings)
      else if SameText(F.Severity, 'Hint') then Inc(Hints);
    pLines:= pLines + [Format('compile gate: %s (%s): %d error(s), %d warning(s), %d hint(s)', [pTag, pWhen, Errors, Warnings, Hints])];
    for var F in pMessages do
      if SameText(F.Severity, 'Error') then pLines:= pLines + ['compile gate: ' + pTag + ' error: ' + Shown(F)];
    if Errors = 0 then
      for var S in pRawErrors do pLines:= pLines + ['compile gate: ' + pTag + ' error: ' + S];
  end;

begin
  Result:= nil;
  if pOutcome.BeforeBuilt then
    Build('build 1', if pOutcome.BaselineCached then 'before the write, reused: no source changed since the last gated build' else 'before the write', pOutcome.BeforeMessages,
      if pOutcome.AfterBuilt or pOutcome.Applied then nil else pOutcome.Baseline.Errors, Result);
  if pOutcome.AfterBuilt then
    Build('build 2', 'after the write', pOutcome.AfterMessages, if pOutcome.Applied then nil else pOutcome.After.Errors, Result);
  if not pOutcome.Applied then Exit;
  if Length(pOutcome.NewMessages) = 0 then Result:= Result + ['compile gate: no new warnings or hints after the write']
  else
  begin
    Result:= Result + [Format('compile gate: %d new warning(s)/hint(s) after the write:', [Length(pOutcome.NewMessages)])];
    for var F in pOutcome.NewMessages do Result:= Result + ['compile gate: new: ' + Shown(F)];
  end;
  if pOutcome.GoneMessages > 0 then
    Result:= Result + [Format('compile gate: %d warning(s)/hint(s) of build 1 are gone', [pOutcome.GoneMessages])];
  if pOutcome.Proof = gpProved then
    Result:= Result + [Format('compile gate: proof: build 2 compiled every rewritten source file (%d)', [Length(pOutcome.Proved)])];
end;

// `File.pas(57): error E2015: Message [proj]` (msbuild) or `[dcc64 Error] File.pas(57): E2015 Message` (dcc).
function ParseDccLine(const pText: string; out pLine: TDccLine): Boolean;
const
  CPattern = '^\s*(?:\[dcc\w*\s+\w+\]\s*)?(?<file>.+?)\((?<line>\d+)(?:,\d+)?\)\s*:?\s*(?:(?:error|fatal)\s*:?\s*)?' +
             '(?<code>[EF]\d{4})\s*:?\s*(?<msg>.*?)\s*(?:\[[^\[\]]*\])?\s*$';
begin
  pLine:= Default(TDccLine);
  var M:= TNameRegEx.Match(pText, CPattern, [roIgnoreCase]);
  Result:= M.Success;
  if not Result then Exit;
  pLine.FileName:= Trim(M.Groups['file'].Value);
  pLine.Line    := StrToIntDef(M.Groups['line'].Value, 0);
  pLine.Code    := UpperCase(M.Groups['code'].Value);
  pLine.Message := M.Groups['msg'].Value;
end;

function LineIndexOf(pLines: TStrings; const pPattern: string; pFrom, pTo: Integer): Integer;
begin
  for var I:= pFrom to pTo - 1 do
    if TNameRegEx.IsMatch(pLines[I], pPattern, [roIgnoreCase]) then Exit(I);
  Result:= -1;
end;

// interface / implementation / program: the section holding 0-based line pIdx.
function SectionNameOf(pLines: TStrings; pIdx: Integer): string;
begin
  var Impl:= LineIndexOf(pLines, '^\s*implementation\b', 0, pLines.Count);
  if (Impl >= 0) and (pIdx > Impl) then Exit('implementation');
  Result:= if LineIndexOf(pLines, '^\s*interface\b', 0, pLines.Count) >= 0 then 'interface' else 'program';
end;

// The [pLo, pHi) lines of the named section, pLo the line after its keyword.
procedure SectionRange(pLines: TStrings; const pName: string; out pLo, pHi: Integer);
begin
  var Impl:= LineIndexOf(pLines, '^\s*implementation\b', 0, pLines.Count);
  pLo:= 0;
  pHi:= pLines.Count;
  if pName = 'implementation' then pLo:= Impl + 1
  else if pName = 'interface' then
  begin
    pLo:= LineIndexOf(pLines, '^\s*interface\b', 0, pLines.Count) + 1;
    if Impl >= 0 then pHi:= Impl;
  end;
end;

// The unit names of the uses clause that starts at line pUses (comments and `in '...'` dropped).
function UsesEntries(pLines: TStrings; pUses: Integer): TArray<string>;
var
  Buf: TStringBuilder;
begin
  Result:= nil;
  Buf:= TStringBuilder.Create;
  try
    for var I:= pUses to pLines.Count - 1 do
    begin
      var S:= TNameRegEx.Replace(pLines[I], '//.*$', '');
      Buf.Append(S).Append(' ');
      if ContainsStr(S, ';') then Break;
    end;
    var Text:= TNameRegEx.Replace(Buf.ToString, '\{[^}]*\}|\(\*.*?\*\)', ' ');
    Text:= TNameRegEx.Replace(Text, '^\s*uses\b', '', [roIgnoreCase]);
    if Text.Contains(';') then Text:= Copy(Text, 1, Pos(';', Text) - 1);
    for var E in Text.Split([',']) do
      Result:= Result + [Trim(TNameRegEx.Replace(E, '\s+in\s+''[^'']*''', '', [roIgnoreCase]))];
  finally
    Buf.Free;
  end;
end;

// Adds pLeaf as the first entry of the section's uses clause (a section without one gets one).
// False when it is there already or the section has no place for it.
function AddToUses(pLines: TStrings; const pSection, pLeaf: string): Boolean;
var
  Lo, Hi: Integer;
begin
  SectionRange(pLines, pSection, Lo, Hi);
  var Stop:= LineIndexOf(pLines, CSectionStop, Lo, Hi);
  var U:= LineIndexOf(pLines, '^\s*uses\b', Lo, if Stop >= 0 then Stop else Hi);
  if U >= 0 then
  begin
    if MatchText(pLeaf, UsesEntries(pLines, U)) then Exit(False);
    var M:= TNameRegEx.Match(pLines[U], '^(\s*uses)\b(.*)$', [roIgnoreCase]);
    var Rest:= Trim(M.Groups[2].Value);
    if Rest = '' then pLines.Insert(U + 1, '  ' + pLeaf + ',')
    else pLines[U]:= M.Groups[1].Value + ' ' + pLeaf + ', ' + Rest;
  end
  else if pSection = 'program' then Exit(False)
  else
  begin
    pLines.Insert(Lo, '  ' + pLeaf + ';');
    pLines.Insert(Lo, 'uses');
    pLines.Insert(Lo, '');
  end;
  Result:= True;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

// pPaths expanded, each once (case-insensitive), in first-seen order.
function DistinctPaths(const pPaths: TArray<string>): TArray<string>;
var
  Seen: TList<string>;
begin
  Seen:= TList<string>.Create;
  try
    Result:= nil;
    for var P in pPaths do
    begin
      var Full:= ExpandFileName(P);
      if Seen.Contains(LowerCase(Full)) then Continue;
      Seen.Add(LowerCase(Full));
      Result:= Result + [Full];
    end;
  finally
    Seen.Free;
  end;
end;

// Creates pDir and records every folder it had to make, outermost first.
procedure MakeDirs(const pDir: string; var pTx: TApplyTransaction);
begin
  var Missing: TArray<string>:= nil;
  var D:= ExcludeTrailingPathDelimiter(pDir);
  while (D <> '') and not TDirectory.Exists(D) do
  begin
    Missing:= [D] + Missing;
    var Up:= ExcludeTrailingPathDelimiter(ExtractFilePath(D));
    if Up = D then Break;
    D:= Up;
  end;
  if Length(Missing) = 0 then Exit;
  pTx.CreatedDirs:= pTx.CreatedDirs + Missing;
  TryCreateFolder(pDir);
end;

// The backups of pChanged (NextBackupName siblings) and the recovery.txt block, before any write. 2.2 D07: the block
// also names every file the run CREATES ("new: <path> (delete it to undo)"), so a hand recovery knows what to remove;
// pTx.Backups keeps the backup lines only.
procedure BackUpChanged(const pChanged, pNew: TArray<string>; const pProjectDir, pHeader: string; var pTx: TApplyTransaction);
begin
  var NewLines: TArray<string>:= nil;
  for var P in pNew do NewLines:= NewLines + [Format('new: %s (delete it to undo)', [P])];
  for var P in pChanged do
  begin
    var B:= NextBackupName(P);
    pTx.BackupPaths:= pTx.BackupPaths + [B];
    TFile.Copy(P, B);
    pTx.Backups:= pTx.Backups + [Format('%s -> %s', [P, B])];
  end;
  pTx.RecoveryPath   := TPath.Combine(pProjectDir, 'recovery.txt');
  pTx.RecoveryExisted:= TFile.Exists(pTx.RecoveryPath);
  if pTx.RecoveryExisted then
  begin
    pTx.RecoveryBefore:= TFile.ReadAllBytes(pTx.RecoveryPath);
    pTx.RecoveryStamp := TFile.GetLastWriteTimeUtc(pTx.RecoveryPath);
  end;
  AppendRecoveryBlock(pProjectDir, pHeader, pTx.Backups + NewLines);
end;

// Deletes pPath; a file that is not there is fine, any other failure raises.
procedure DeleteIfPresent(const pPath: string);
begin
  if not System.SysUtils.DeleteFile(pPath) and (GetLastError <> ERROR_FILE_NOT_FOUND) then RaiseLastOSError;
end;

function RollBack(const pTx: TApplyTransaction): string;
var
  Fails: TList<string>;

  procedure Attempt(const pWhat: string; const pStep: TProc);
  begin
    try
      pStep();
    except
      on E: Exception do Fails.Add(pWhat + ': ' + E.Message);
    end;
  end;

begin
  Fails:= TList<string>.Create;
  try
    for var I:= 0 to High(pTx.Held) do
    begin
      var P:= pTx.Held[I];
      var Orig:= pTx.Originals[I];
      var Stamp:= pTx.Stamps[I];
      Attempt('restore ' + P, procedure
        begin
          if not TFile.Exists(P) or not SameBytes(TFile.ReadAllBytes(P), Orig) then TFile.WriteAllBytes(P, Orig);
          if TFile.GetLastWriteTimeUtc(P) <> Stamp then TFile.SetLastWriteTimeUtc(P, Stamp);
        end);
    end;
    for var P in pTx.NewFiles do
      Attempt('delete ' + P, procedure begin DeleteIfPresent(P); end);
    for var I:= High(pTx.CreatedDirs) downto 0 do
    begin
      var D:= pTx.CreatedDirs[I];
      Attempt('remove folder ' + D, procedure begin if TDirectory.Exists(D) then TDirectory.Delete(D); end);
    end;
    { 2.5 LINTFIXLITTER25: a restore that FAILED leaves the project partly changed -- its backups and the recovery.txt block
      that names them are then the only way back, so they stay (they used to be deleted here regardless). }
    if Fails.Count = 0 then
    begin
      for var P: string in pTx.BackupPaths do
        Attempt('delete ' + P, procedure begin DeleteIfPresent(P); end);
    end;
    if (pTx.RecoveryPath <> '') and (Fails.Count = 0) then
      Attempt('restore ' + pTx.RecoveryPath, procedure
        begin
          if not pTx.RecoveryExisted then
          begin
            DeleteIfPresent(pTx.RecoveryPath);
            Exit;
          end;
          TFile.WriteAllBytes(pTx.RecoveryPath, pTx.RecoveryBefore);
          TFile.SetLastWriteTimeUtc(pTx.RecoveryPath, pTx.RecoveryStamp);
        end);
    Result:= string.Join('; ', Fails.ToArray);
  finally
    Fails.Free;
  end;
end;

function DiscardBackups(const pTx: TApplyTransaction): string;
begin
  var Fails: TArray<string>:= nil;
  for var P: string in pTx.BackupPaths do
  begin
    try
      DeleteIfPresent(P);
    except
      on E: Exception do Fails:= Fails + [P + ': ' + E.Message];
    end;
  end;
  if pTx.RecoveryPath <> '' then
    try
      if pTx.RecoveryExisted then
      begin
        TFile.WriteAllBytes(pTx.RecoveryPath, pTx.RecoveryBefore);
        TFile.SetLastWriteTimeUtc(pTx.RecoveryPath, pTx.RecoveryStamp);
      end
      else
      begin
        DeleteIfPresent(pTx.RecoveryPath);
      end;
    except
      on E: Exception do Fails:= Fails + [pTx.RecoveryPath + ': ' + E.Message];
    end;
  Result:= string.Join('; ', Fails);
end;

function WriteStaged(const pTouched, pNew: TArray<string>; const pProjectDir: string; pNoBackup: Boolean; // dl:ok too-many-parameters@a96a -- the three file lists of one write and how to fill them; a record would only rename them
  const pStaged: TFunc<string, TBytes>; const pHeader: TFunc<Integer, Integer, string>;
  out pTx: TApplyTransaction; const pGone: TArray<string>): Boolean;
var
  Changed: TList<string>;
  Staged : TDictionary<string, TBytes>;
  Writes : Integer;

  procedure WriteOne(const pPath: string);
  begin
    Inc(Writes);
    { the write-failure test seam acts only on a project under %TEMP% / C:\TEMP (fix round 1);
      TextEdit.FailWriteForTests itself stays unscoped for convert-apply }
    if IsUnderTemp(pProjectDir) then FailWriteForTests(Writes, pPath);
    TFile.WriteAllBytes(pPath, Staged[LowerCase(pPath)]);  // dl:ok dictionary-get-without-check@ee29 -- the key was staged a few lines above in the same routine; a miss is a programming error and should raise -- SLZ-S10 2026-11-22
    pTx.Written:= pTx.Written + [pPath];
  end;

begin
  pTx:= Default(TApplyTransaction);
  Changed:= TList<string>.Create;
  Staged := TDictionary<string, TBytes>.Create;
  try
    try
      { everything is read before anything is written: a missing staged file fails here }
      for var P in DistinctPaths(pTouched) do
      begin
        var Orig:= TSourceFile.ReadAllBytes(P);
        pTx.Held     := pTx.Held + [P];
        pTx.Originals:= pTx.Originals + [Orig];
        pTx.Stamps   := pTx.Stamps + [TFile.GetLastWriteTimeUtc(P)];
        var Bytes:= pStaged(P);
        if SameBytes(Bytes, Orig) then Continue;
        var Foreign: string:= TSourcePage.WriteRefusal(P, Orig); { 2.13 }
        if Foreign <> '' then raise ETextNotWritten.Create(P + ': ' + Foreign);
        Changed.Add(P);
        Staged.AddOrSetValue(LowerCase(P), Bytes);
      end;
      var Gone:= DistinctPaths(pGone);
      for var P in Gone do
      begin
        pTx.Held     := pTx.Held + [P];
        pTx.Originals:= pTx.Originals + [TSourceFile.ReadAllBytes(P)];
        pTx.Stamps   := pTx.Stamps + [TFile.GetLastWriteTimeUtc(P)];
      end;
      var News:= DistinctPaths(pNew);
      for var P in News do
      begin
        if TFile.Exists(P) then raise EInOutError.CreateFmt('the new unit''s file already exists: %s', [P]);
        Staged.AddOrSetValue(LowerCase(P), pStaged(P));
      end;
      RequireWritable(Changed.ToArray + Gone); { a backup of a write-protected file is one too: the roll-back could not delete it }
      if not pNoBackup then BackUpChanged(Changed.ToArray + Gone, News, pProjectDir, pHeader(Changed.Count, Length(News)), pTx);
      Writes:= 0;
      for var P in News do
      begin
        MakeDirs(ExtractFilePath(P), pTx);
        pTx.NewFiles:= pTx.NewFiles + [P];
        WriteOne(P);
      end;
      for var P in Changed do WriteOne(P);
      for var P in Gone do DeleteIfPresent(P);
      Result:= True;
    except
      on E: Exception do
      begin
        pTx.Error          := E.Message;
        pTx.RollbackFailure:= RollBack(pTx);
        Result:= False;
      end;
    end;
  finally
    Staged.Free;
    Changed.Free;
  end;
end;

function CompileAfterWith(const pBuildProject, pPlatform, pLogDir: string; const pRepair: TGateRepairFunc; pFolders: TCheckFolders): TCompileAfterResult;
begin
  Result:= Default(TCompileAfterResult);
  var Dir:= IncludeTrailingPathDelimiter(pLogDir);
  var B:= RunMsBuild(pBuildProject, pPlatform, Dir + 'after-1.log', 'build after the edit', pFolders);
  Result.Builds := 1;
  Result.Seconds:= B.Seconds;
  if not B.Ok and Assigned(pRepair) then
  begin
    Result.Repairs:= pRepair(B.Errors);
    if Length(Result.Repairs) > 0 then
    begin
      B:= RunMsBuild(pBuildProject, pPlatform, Dir + Format('after-%d.log', [CGateSecondBuild]), 'build after the repairs', pFolders);
      Result.Builds := CGateSecondBuild;
      Result.Seconds:= Result.Seconds + B.Seconds;
    end;
  end;
  Result.Ok      := B.Ok;
  Result.Errors  := B.Errors;
  Result.TimedOut:= B.TimedOut;
  Result.Messages:= B.Messages;
  Result.Log     := B.Log;
end;

const
  CProofCode   = 'H1054';  // dcc's code for a {$MESSAGE HINT}
  CProofPrefix = 'dlgp-';  // every proof token starts so; nothing else in a build log does
  CUtf8Bom: array[0..2] of Byte = ($EF, $BB, $BF);
  CUtf16LeBom: array[0..1] of Byte = ($FF, $FE);
  CUtf16BeBom: array[0..1] of Byte = ($FE, $FF);

{ The token of the proof directive of file pIndex of one run (0 = the control in the main source). The `-ok` tail keeps
  token 1 from matching inside token 10. }
function ProofToken(const pTag: string; pIndex: Integer): string;
begin
  Result:= Format('%s%s-%d-ok', [CProofPrefix, pTag, pIndex]);
end;

function ProofDirective(const pToken: string): TBytes;
begin
  Result:= TEncoding.ASCII.GetBytes('{$MESSAGE HINT ''' + pToken + '''}');
end;

function BomLength(const pBytes: TBytes): Integer;
begin
  Result:= if (Length(pBytes) >= Length(CUtf8Bom)) and CompareMem(@pBytes[0], @CUtf8Bom[0], Length(CUtf8Bom)) then Length(CUtf8Bom) else 0;
end;

{ A file dcc compiles as source, in a single-byte or UTF-8 encoding: a directive at its top is read by dcc. }
function IsProvable(const pPath: string; const pBytes: TBytes): Boolean;
begin
  if not MatchText(ExtractFileExt(pPath), ['.pas', '.dpr', '.dpk', '.inc']) then Exit(False);
  Result:= not ((Length(pBytes) >= Length(CUtf16LeBom))
            and (CompareMem(@pBytes[0], @CUtf16LeBom[0], Length(CUtf16LeBom)) or CompareMem(@pBytes[0], @CUtf16BeBom[0], Length(CUtf16BeBom))));
end;

function WithProof(const pBytes, pDirective: TBytes): TBytes;
begin
  var Bom:= BomLength(pBytes);
  Result:= Copy(pBytes, 0, Bom) + pDirective + Copy(pBytes, Bom, Length(pBytes) - Bom);
end;

{ True and pStripped = pBytes without the directive WithProof put in; False when it is not there. }
function WithoutProof(const pBytes, pDirective: TBytes; out pStripped: TBytes): Boolean;
begin
  var Bom:= BomLength(pBytes);
  Result:= (Length(pBytes) >= Bom + Length(pDirective)) and SameBytes(Copy(pBytes, Bom, Length(pDirective)), pDirective);
  pStripped:= if Result then Copy(pBytes, 0, Bom) + Copy(pBytes, Bom + Length(pDirective), Length(pBytes) - Bom - Length(pDirective))
              else pBytes;
end;

function LogHasToken(const pLog, pToken: string): Boolean;
begin
  { msbuild may wrap a long message line: the token is matched in the log with its line breaks taken out }
  Result:= ContainsText(StringReplace(StringReplace(pLog, #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]), pToken);
end;

{ The messages of a build without the proof hints: they are the gate's, not the project's. }
function WithoutProofMessages(const pMessages: TArray<TCompilerFinding>): TArray<TCompilerFinding>;
begin
  Result:= nil;
  for var F in pMessages do
    if not (SameText(F.Code, CProofCode) and ContainsText(F.Message, CProofPrefix)) then Result:= Result + [F];
end;

function ApplyGated(const pReq: TGateRequest): TGateOutcome;  // dl:ok too-many-exit-points@1761, cyclomatic-complexity@c8af -- one guard per named refusal, in the documented order (1.66: + not-compiled): the exits are the contract DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
const
  CTestBreakVar  = 'DRAGLINT_GATE_TEST_BREAK';
  CTestBreakLine = #13#10'this line does not compile (DRAGLINT_GATE_TEST_BREAK)'#13#10;
  CTagFrom = 2;  // the proof tag: 8 hex digits of a fresh GUID, after its `{`
  CTagLen  = 8;
var
  Outcome: TGateOutcome;
  Marks: TDictionary<string, Integer>;  // changed source file (lower, expanded) -> its proof token's index (1..)
  Tag: string;                          // this run's proof tag
  Folders: TCheckFolders;               // the output of build 1, then of build 2; a project built later finds the packages of the earlier ones

  { a build with --build-in-project says nothing about one without }
  function CacheKey: string;
  begin
    Result:= GateBaselineKey(pReq.Project, pReq.Platform) + (if GBuildInProject then '-in-project' else '');
  end;

  { No build ran: the project's own output would have been overwritten. }
  function IsOwnOutput(const pBuild: TBuildOutcome): Boolean;
  begin
    Result:= pBuild.OwnOutput <> '';
    if not Result then Exit;
    Outcome.Baseline:= pBuild;
    Outcome.Refusal:= CGateOwnOutput;
    Outcome.Detail := pBuild.OwnOutput + '; nothing written';
  end;

  { A refusal after the write: every file goes back. }
  procedure RollBackAs(const pKind, pWhy: string);
  begin
    var Failure:= RollBack(Outcome.Tx);
    Outcome.Refusal:= pKind;
    Outcome.RolledBack:= Failure = '';
    Outcome.RollbackFailed:= Failure <> '';
    Outcome.Detail:= if Failure = '' then pWhy + '; rolled back, project not changed'
                     else pWhy + '; the rollback FAILED: ' + Failure + ' -- the project may be PARTLY changed; recovery.txt names the backups';
  end;

  { The build proof over the after-builds' logs: sets Proof, Proved, Unproved and takes the proof lines out of the
    written files. True = the rewrite is refused and rolled back (not-compiled, or a file that cannot be cleaned). }
  function ProofRefused(const pLog: string): Boolean;
  begin
    Result:= False;
    if Marks.Count = 0 then Exit;
    for var P in Outcome.Tx.Written do
    begin
      var Index: Integer;
      if not Marks.TryGetValue(LowerCase(P), Index) then Continue;
      if LogHasToken(pLog, ProofToken(Tag, Index)) then Outcome.Proved:= Outcome.Proved + [P]
      else Outcome.Unproved:= Outcome.Unproved + [P];
    end;
    Outcome.Proof:= if Length(Outcome.Unproved) = 0 then gpProved else gpNotCompiled;
    if Outcome.Proof = gpNotCompiled then
    begin
      RollBackAs(CGateNotCompiled, Format('%s builds after the rewrite, but its build did not compile %s, so it proves nothing for ' +
        'the rewrite (a unit outside the project, or a same-named unit found first on its search path; for an include file: only a ' +
        'branch left out takes it in, or it stands behind {$HINTS OFF})',
        [ExtractFileName(pReq.Project), string.Join(', ', Outcome.Unproved)]));
      Exit(True);
    end;
    try
      for var Pair in Marks do
      begin
        var Clean: TBytes;
        if WithoutProof(TSourceFile.ReadAllBytes(Pair.Key), ProofDirective(ProofToken(Tag, Pair.Value)), Clean) then
          TFile.WriteAllBytes(Pair.Key, Clean);
      end;
    except
      on E: Exception do
      begin
        RollBackAs(CGateWriteFailed, 'the compile-gate proof lines could not be taken out of the rewritten files: ' + E.Message);
        Result:= True;
      end;
    end;
  end;

begin
  Outcome:= Default(TGateOutcome);
  GGateVerb:= if pReq.Verb <> '' then pReq.Verb else GGateVerb;
  GRsVars  := pReq.RsVars;
  var Dir:= IncludeTrailingPathDelimiter(pReq.LogDir);
  var AfterFailed:= 'the project';
  var CacheFile:= '';  // the baseline cache entry file; '' = no cache for this run
  var Print:= '';      // the source tree's fingerprint when the baseline was taken
  var Touched: TArray<string>:= nil;
  var Created: TArray<string>:= nil;
  var Wanted:= TDictionary<string, TBytes>.Create;
  Marks:= TDictionary<string, Integer>.Create;
  Folders:= TCheckFolders.Create(Dir + 'out-before');
  Tag:= LowerCase(Copy(TGUID.NewGuid.ToString, CTagFrom, CTagLen));
  try
    for var F in pReq.Files do
    begin
      Touched:= Touched + [F.Path];
      Wanted.AddOrSetValue(LowerCase(ExpandFileName(F.Path)), F.Bytes);
    end;
    for var F in pReq.NewFiles do
    begin
      var Key:= LowerCase(ExpandFileName(F.Path));
      { 2.2 D07: a new file that exists, is named twice or is also changed refuses before any build or write }
      if Wanted.ContainsKey(Key) or TFile.Exists(F.Path) or TDirectory.Exists(F.Path) then
      begin
        Outcome.Refusal:= CGateFileExists;
        Outcome.Detail := Format('the rewrite creates %s, which %s; nothing written', [F.Path,
          if Wanted.ContainsKey(Key) then 'it also names as another file' else 'exists already']);
        Exit(Outcome);
      end;
      Created:= Created + [F.Path];
      Wanted.AddOrSetValue(Key, F.Bytes);
    end;
    { 2.16: asked before the builds; WriteStaged asks again before it writes }
    for var F in pReq.Files do
    begin
      var Obstacle: string:= WriteObstacle(F.Path);
      if (Obstacle = '') or SameBytes(F.Bytes, TSourceFile.ReadAllBytes(F.Path)) then Continue;
      Outcome.Refusal:= CGateWriteProtected;
      Outcome.Detail := Obstacle + ' Nothing was written';
      Exit(Outcome);
    end;
    try
      if not CompilerAvailable then
      begin
        Outcome.Refusal:= CGateCompilerUnavailable;
        Outcome.Detail := 'the RAD Studio build environment was not found (' + BuildEnvBat + '): the compile gate cannot run; nothing written';
        Exit(Outcome);
      end;
      { 2.2 FIXERGATE: build 1 is the last gated run's build 2 when no source file changed since (GateBaselineCache) }
      CacheFile:= if Length(pReq.AlsoProjects) = 0 then GateCacheFile(pReq.Project, pReq.Platform) else '';
      if CacheFile <> '' then Print:= CacheKey;
      Outcome.BaselineCached:= (CacheFile <> '') and TryLoadGateBaseline(CacheFile, Print, Outcome.Baseline);
      if not Outcome.BaselineCached then
      begin
        Outcome.Baseline:= RunMsBuild(pReq.Project, pReq.Platform, Dir + 'baseline.log', 'baseline build', Folders);
        if IsOwnOutput(Outcome.Baseline) then Exit(Outcome);
        if CacheFile <> '' then StoreGateBaseline(CacheFile, Print, Outcome.Baseline);
      end;
      Outcome.BeforeBuilt   := not Outcome.Baseline.TimedOut;
      Outcome.BeforeMessages:= Outcome.Baseline.Messages;
      if not Outcome.Baseline.Ok and (Outcome.Baseline.TimedOut or not pReq.BaselineMayFail) then
      begin
        Outcome.Refusal:= if Outcome.Baseline.TimedOut then CGateBuildTimeout else CGateDirtyBaseline;
        Outcome.Detail := Format('the project does not build BEFORE the rewrite (%d dcc line(s), first: %s); nothing written',
          [Length(Outcome.Baseline.Errors), if Length(Outcome.Baseline.Errors) > 0 then Outcome.Baseline.Errors[0] else '']);
        Exit(Outcome);
      end;
      { The other projects that compile these units: one that is already broken would make the after build mean nothing. }
      for var I:= 0 to High(pReq.AlsoProjects) do
      begin
        var Also:= RunMsBuild(pReq.AlsoProjects[I], pReq.Platform, Dir + Format('also%d\baseline.log', [I + 1]), 'baseline build of ' + ExtractFileName(pReq.AlsoProjects[I]), Folders);
        if IsOwnOutput(Also) then Exit(Outcome);
        Outcome.Baseline.Seconds:= Outcome.Baseline.Seconds + Also.Seconds;
        if Also.Ok then Continue;
        Outcome.Baseline:= Also;
        Outcome.Refusal:= if Also.TimedOut then CGateBuildTimeout else CGateDirtyBaseline;
        Outcome.Detail := Format('%s, which also compiles the rewritten units, does not build BEFORE the rewrite (%d dcc line(s), first: %s); nothing written',
          [pReq.AlsoProjects[I], Length(Also.Errors), if Length(Also.Errors) > 0 then Also.Errors[0] else '']);
        Exit(Outcome);
      end;
    except
      on E: ECompileGateCancelled do
      begin
        Outcome.Refusal:= CGateCancelled;
        Outcome.Detail := 'cancelled -- nothing written';
        Exit(Outcome);
      end;
      on E: Exception do
      begin
        Outcome.Refusal:= CGateBuildError;
        Outcome.Detail := 'the baseline build could not run: ' + E.Message + '; nothing written';
        Exit(Outcome);
      end;
    end;
    if not WriteStaged(Touched, Created, ExtractFilePath(ExpandFileName(pReq.Project)), pReq.NoBackup,
      function(pPath: string): TBytes
      begin
        if not Wanted.TryGetValue(LowerCase(ExpandFileName(pPath)), Result) then raise EInOutError.CreateFmt('nothing staged for %s', [pPath]);
        { the build proof: a source file the rewrite changes or creates carries a hint directive through build 2; a read
          failure raises into WriteStaged, which rolls back and names it }
        if IsProvable(pPath, Result) and (not TFile.Exists(pPath) or not SameBytes(Result, TSourceFile.ReadAllBytes(pPath))) then
        begin
          var Index:= Marks.Count + 1;
          Marks.AddOrSetValue(LowerCase(pPath), Index);
          Result:= WithProof(Result, ProofDirective(ProofToken(Tag, Index)));
        end;
      end,
      function(pChanged, pNew: Integer): string
      begin
        Result:= pReq.Header;
      end, Outcome.Tx, pReq.Removed) then
    begin
      Outcome.Refusal:= CGateWriteFailed;
      Outcome.RolledBack:= Outcome.Tx.RollbackFailure = '';
      Outcome.RollbackFailed:= not Outcome.RolledBack;
      Outcome.Detail:= if Outcome.RolledBack then 'rolled back, project not changed: ' + Outcome.Tx.Error
                       else 'write failed (' + Outcome.Tx.Error + ') and the rollback FAILED: ' + Outcome.Tx.RollbackFailure;
      Exit(Outcome);
    end;
    FreeAndNil(Folders);
    Folders:= TCheckFolders.Create(Dir + 'out-after');
    var ProofLog: string;  // the after-builds' logs, every project's: a unit is proved when any of them compiled it
    try
      if (GetEnvironmentVariable(CTestBreakVar) = '1') and IsUnderTemp(pReq.Project) and (Length(Outcome.Tx.Written) > 0) then
        { at the top: dcc reads nothing after the final end. }
        TFile.WriteAllBytes(Outcome.Tx.Written[0], TEncoding.ASCII.GetBytes(CTestBreakLine) + TFile.ReadAllBytes(Outcome.Tx.Written[0]));
      Outcome.After:= CompileAfterWith(pReq.Project, pReq.Platform, Dir, pReq.Repair, Folders);
      ProofLog:= Outcome.After.Log;
      Outcome.After.Messages:= WithoutProofMessages(Outcome.After.Messages);
      Outcome.AfterBuilt   := not Outcome.After.TimedOut;
      Outcome.AfterMessages:= Outcome.After.Messages;
      if Outcome.After.Ok then
        for var I:= 0 to High(pReq.AlsoProjects) do
        begin
          var Also:= CompileAfterWith(pReq.AlsoProjects[I], pReq.Platform, Dir + Format('also%d', [I + 1]), nil, Folders);
          ProofLog:= ProofLog + Also.Log;  // dl:ok concat-in-loop@b5d0 -- one log per AlsoProject (a handful), read once by ProofRefused
          Also.Messages:= WithoutProofMessages(Also.Messages);
          Also.Builds := Also.Builds + Outcome.After.Builds;
          Also.Seconds:= Also.Seconds + Outcome.After.Seconds;
          Also.Repairs:= Outcome.After.Repairs;
          Outcome.After:= Also;
          if not Also.Ok then
          begin
            AfterFailed:= pReq.AlsoProjects[I];
            Break;
          end;
        end;
    except
      on E: ECompileGateCancelled do
      begin
        RollBackAs(CGateCancelled, 'cancelled');
        Exit(Outcome);
      end;
      on E: Exception do
      begin
        RollBackAs(CGateBuildError, 'the after gate failed: ' + E.Message);
        Exit(Outcome);
      end;
    end;
    if not Outcome.After.Ok then
    begin
      RollBackAs(if Outcome.After.TimedOut then CGateBuildTimeout else CGateCompileError,
        Format('%s does not build after the rewrite (%d dcc line(s), first: %s)',
          [AfterFailed, Length(Outcome.After.Errors), if Length(Outcome.After.Errors) > 0 then Outcome.After.Errors[0] else '']));
      Exit(Outcome);
    end;
    if ProofRefused(ProofLog) then Exit(Outcome);  // the build proof (GATE-A): did build 2 compile every rewritten file?
    Outcome.Applied:= True;
    { the tree as it is now, proof lines out, was just built clean: the next gated run's build 1 }
    if CacheFile <> '' then
    begin
      var Built:= Default(TBuildOutcome);
      Built.Ok:= True;
      Built.Messages:= Outcome.AfterMessages;
      StoreGateBaseline(CacheFile, CacheKey, Built);
    end;
    Outcome.NewMessages:= NewCompilerMessages(Outcome.BeforeMessages, Outcome.AfterMessages, Outcome.GoneMessages);
  finally
    Folders.Free;
    Marks.Free;
    Wanted.Free;
  end;
  Result:= Outcome;
end;
function OpenGateStandDown(const pVerb, pDb: string): Boolean;
begin
  Result:= False;
  if (GStandDown <> nil) or not ControlChannelEnabledFor(pVerb) then Exit;
  if BatchChannel <> nil then { lint-all listens already, and a process has one pipe: the build waits on that channel }
  begin
    GStandDown  := BatchChannel;
    GCancelTaken:= False;
    GProgressDb := ExpandFileName(pDb);
    Exit(True);
  end;
  var Ctl:= TControlChannel.Create([ExpandFileName(pDb)], DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION, pVerb);
  var Err: string;
  if Ctl.Start(Err) then
  begin
    GStandDown  := Ctl;
    GCancelTaken:= False;
    GProgressDb := ExpandFileName(pDb); { the progress lines name the stop-now --db that cancels the run }
    Exit(True);
  end;
  Writeln(ErrOutput, pVerb, ': control channel NOT started (', Err, '); a cancel will kill this run instead of rolling it back');
  Ctl.Free;
end;

procedure CloseGateStandDown;
begin
  if GStandDown = nil then Exit;
  var Ctl:= GStandDown;
  GStandDown:= nil;
  if Ctl = BatchChannel then Exit; { the batch run closes it }
  Ctl.StandDownComplete;
  Ctl.Free;
end;

initialization
  GOutputs:= TDictionary<string, TProjectOutputs>.Create;

finalization
  FreeAndNil(GOutputs);

end.
