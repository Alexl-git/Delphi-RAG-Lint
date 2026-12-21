unit DRagLint.Refactor.VerbShape;

// ---------------------------------------------------------------------------
// The plumbing the design-stage refactor verbs (lazy-init, extract-interface) share: the JSON / text error line and the
// "apply ONE rewritten file through the scratch gate" block. One copy here instead of two (150 DQ item 1; the duplicate-code
// markers of 147 INT). Behaviour-identical to the per-verb code it replaced.
// ---------------------------------------------------------------------------

interface

uses
  System.SysUtils, FireDAC.Comp.Client,
  DRagLint.Refactor.CompileGate;  // dl:ok uses-global-census@4ebc -- the CompileGate globals travel with the gated refactor verbs by design

/// <summary>Prints a verb's error: a JSON object {schema, error, exit_code: 2} when pJson, else `ERROR: message`.</summary>
/// <param name="pJson">True for --json output.</param>
/// <param name="pSchema">The verb's schema id, e.g. 'lazy-init/1'.</param>
/// <param name="pMessage">The error text.</param>
/// <returns>The error exit code, 2.</returns>
/// <remarks>
/// Writes to stdout (the verbs' existing contract); not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.ExtractInterface.RunExtractInterface.Fail (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.LazyInit.RunLazyInit.Fail (DRagLint.Refactor.LazyInit.pas)</para>
/// <para>Calls: System.JSON.TJSONAncestor.Format/1, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, Writeln</para>
/// <para>Returns: CExitError</para>
/// <seealso cref="System.JSON.TJSONAncestor.Format"/>
/// <seealso cref="System.JSON.TJSONNumber.Create"/>
/// <seealso cref="System.JSON.TJSONObject.AddPair"/>
/// <seealso cref="System.JSON.TJSONObject.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReportVerbError(pJson: Boolean; const pSchema, pMessage: string): Integer;

type
  /// <summary>The arguments of ApplyOneFileThroughScratch that come from the verb's options.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Refactor.VerbShape.pas) ?, DRagLint.Refactor.ExtractInterface.RunExtractInterface (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.LazyInit.RunLazyInit (DRagLint.Refactor.LazyInit.pas), DRagLint.Refactor.VerbShape.ApplyOneFileThroughScratch (DRagLint.Refactor.VerbShape.pas) ?</para>
  /// <para>Used in units: DRagLint.Refactor.ExtractInterface, DRagLint.Refactor.LazyInit, DRagLint.Refactor.VerbShape</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOneFileApplyArgs = record
    /// <summary>The verb's name, shown in the progress lines and the recovery.txt header.</summary>
    Verb: string;
    /// <summary>What follows `--apply: ` in the recovery.txt header (the routine / interface name).</summary>
    HeaderTail: string;
    /// <summary>--project; expanded by the helper.</summary>
    Project: string;
    /// <summary>--platform; '' = Win64.</summary>
    Platform: string;
    /// <summary>--rsvars; '' = the registry's Studio.</summary>
    RsVars: string;
    /// <summary>--build-timeout in seconds as typed; 0 / non-numeric = no limit.</summary>
    BuildTimeout: string;
    /// <summary>--no-backup.</summary>
    NoBackup: Boolean;
    /// <summary>The existing file to rewrite, absolute.</summary>
    FilePath: string;
  end;

/// <summary>Applies ONE rewritten file through the scratch gate and removes the run's scratch build folder.</summary>
/// <param name="pConn">The index connection the gate reads the project's own roots from.</param>
/// <param name="pArgs">The verb's options (see TOneFileApplyArgs).</param>
/// <param name="pBytes">Its full new content, already encoded.</param>
/// <returns>The gate's outcome; the caller maps it to its exit code.</returns>
/// <remarks>
/// Sets the process-wide CompileGate build-timeout global; a locked scratch log is reported to stderr, never fatal.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.ExtractInterface.RunExtractInterface (DRagLint.Refactor.ExtractInterface.pas), DRagLint.Refactor.LazyInit.RunLazyInit (DRagLint.Refactor.LazyInit.pas)</para>
/// <para>Calls: Cardinal, Default, DRagLint.Refactor.CompileGate.FreshScratchName, DRagLint.Refactor.ScratchGate.ApplyThroughScratch, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, System.SysUtils.FormatDateTime/2, System.SysUtils.Now, System.SysUtils.StrToIntDef, Writeln</para>
/// <para>Returns: ApplyThroughScratch(pConn, Req)</para>
/// <para>Catches: EInOutError (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Refactor.CompileGate.FreshScratchName"/>
/// <seealso cref="DRagLint.Refactor.ScratchGate.ApplyThroughScratch"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.FormatDateTime"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyOneFileThroughScratch(pConn: TFDConnection; const pArgs: TOneFileApplyArgs; const pBytes: TBytes): TGateOutcome;

/// <summary>Applies several rewritten files, and files the rewrite creates, through the scratch gate in one transaction
/// (all written or none) and removes the run's scratch build folder.</summary>
/// <param name="pConn">The index connection the gate reads the project's own roots from.</param>
/// <param name="pArgs">The verb's options; FilePath is not read.</param>
/// <param name="pFiles">The existing files and their full new content.</param>
/// <param name="pNewFiles">The files to create (none may exist) and their content; may be empty.</param>
/// <returns>The gate's outcome; the caller maps it to its exit code.</returns>
/// <remarks>2.1 (extract-interface --own-unit). Same globals and scratch handling as ApplyOneFileThroughScratch.</remarks>
function ApplyFilesThroughScratch(pConn: TFDConnection; const pArgs: TOneFileApplyArgs; const pFiles, pNewFiles: TArray<TGateFile>): TGateOutcome;

/// <summary>Deletes the scratch build folder of a gated run, unless a message of the run names a file in it.</summary>
/// <param name="pLogDir">The run's TGateRequest.LogDir (FreshScratchName).</param>
/// <remarks>2.2 D09 (datamodule split --apply): the one place that reads the gate's GScratchCited, shared by every verb that
/// builds through CompileGate. A locked log is reported to stderr, never fatal.</remarks>
procedure CleanGateScratch(const pLogDir: string);

implementation

uses
  System.IOUtils, System.JSON, Winapi.Windows,
  DRagLint.Refactor.ScratchGate;

const
  CExitError = 2;
  CMsPerSec  = 1000;

function ReportVerbError(pJson: Boolean; const pSchema, pMessage: string): Integer;
begin
  Result:= CExitError;
  if pJson then
  begin
    var J:= TJSONObject.Create;
    try
      J.AddPair('schema', pSchema);
      J.AddPair('error', pMessage);
      J.AddPair('exit_code', TJSONNumber.Create(CExitError));
      Writeln(J.Format(2));
    finally
      J.Free;
    end;
  end
  else Writeln('ERROR: ', pMessage);
end;

function ApplyOneFileThroughScratch(pConn: TFDConnection; const pArgs: TOneFileApplyArgs; const pBytes: TBytes): TGateOutcome;
begin
  var F: TGateFile;
  F.Path := pArgs.FilePath;
  F.Bytes:= pBytes;
  Result:= ApplyFilesThroughScratch(pConn, pArgs, [F], nil);
end;

procedure CleanGateScratch(const pLogDir: string);
begin
  if not GScratchCited and TDirectory.Exists(pLogDir) then
  try
    TDirectory.Delete(pLogDir, True);  // dl:ok taint-path-traversal@4d29 -- REVIEWED 2026-12-21 x
  except
    on EInOutError do Writeln(ErrOutput, 'drag-lint: note: scratch not deleted: ', pLogDir); // best effort: a locked log must not change the result
  end;
end;

function ApplyFilesThroughScratch(pConn: TFDConnection; const pArgs: TOneFileApplyArgs; const pFiles, pNewFiles: TArray<TGateFile>): TGateOutcome;
begin
  var Secs:= StrToIntDef(pArgs.BuildTimeout, 0);
  GBuildTimeoutMs:= if Secs <= 0 then INFINITE else Cardinal(Secs) * CMsPerSec;
  var Req:= Default(TGateRequest);
  Req.Project := ExpandFileName(pArgs.Project);
  Req.Platform:= pArgs.Platform;
  Req.Verb    := pArgs.Verb;
  Req.RsVars  := if pArgs.RsVars <> '' then ExpandFileName(pArgs.RsVars) else '';
  Req.NoBackup:= pArgs.NoBackup;
  Req.Header  := Format('[%s] %s --apply: %s', [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), pArgs.Verb, pArgs.HeaderTail]);
  Req.LogDir  := FreshScratchName('_build');
  Req.Files   := pFiles;
  Req.NewFiles:= pNewFiles;
  Result:= ApplyThroughScratch(pConn, Req);
  CleanGateScratch(Req.LogDir);
end;

end.
