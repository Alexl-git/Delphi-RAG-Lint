unit DRagLint.CLI.LibraryMarker;

/// <summary>The project-DB "needs library re-resolve" marker (schema_meta key
/// LIBRARY_RESOLVE_STATE_META_KEY): its JSON form, the pure decision table that says whether a
/// writer must re-run the resolve pass, and the notice text.</summary>
/// <remarks>No schema bump: one schema_meta key holding a small JSON object. Pure logic here;
/// the CLI reads and writes the key through ISymbolStore.Get/SetMetaValue.
/// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.</remarks>

interface

const
  /// <summary>Marker state: the section opted in but the pass ran without a ready library.</summary>
  LIBSTATE_PENDING = 'pending';
  /// <summary>Marker state: the pass ran against a ready library (external_stores is the evidence).</summary>
  LIBSTATE_BOUND   = 'bound';

type
  /// <summary>Parsed marker. State = '' means no marker.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]declaration (DRagLint.CLI.LibraryMarker.pas) ?, [drag-lint]declaration (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.Common.AddLibraryPendingNotes (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.FinishLibraryResolve (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.LibraryMarker.LibraryMarkerFromJson (DRagLint.CLI.LibraryMarker.pas), [drag-lint]DRagLint.CLI.LibraryMarker.LibraryMarkerToJson (DRagLint.CLI.LibraryMarker.pas) ?, [drag-lint]DRagLint.CLI.LibraryMarker.LibraryPendingNote (DRagLint.CLI.LibraryMarker.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.Common, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LibraryMarker, [drag-lint]DRagLint.CLI.OtherVerbs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLibraryMarker = record
    State        : string;
    Platform     : string;
    LibraryDb    : string;
    Reason       : string;
    FpSeen       : string;
    Engine       : string;
    SinceUnix    : Int64;
    LastCheckUnix: Int64;
  end;

  /// <summary>What a writer must do about the library this run.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.IndexRun.pas) ?, declaration (DRagLint.CLI.LibraryMarker.pas) ?, DRagLint.CLI.LibraryMarker.DecideLibraryResolve (DRagLint.CLI.LibraryMarker.pas)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.CLI.LibraryMarker</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLibraryDecision = record
    /// <summary>True: re-run the whole resolve pass (the --resolve-only path) with the library.</summary>
    RunPass : Boolean;
    /// <summary>The state the marker holds afterwards ('' = delete the marker).</summary>
    NewState: string;
  end;

/// <summary>Serialises a marker to its schema_meta JSON text.</summary>
/// <param name="AMarker">The marker.</param>
/// <returns>JSON object text: state, platform, library, reason, library_fingerprint_seen, engine, since_unix, last_check_unix.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.FinishLibraryResolve (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoInfo (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
/// <para>Returns: J.ToJSON</para>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONNumber.Create"/>
/// <seealso cref="System.JSON.TJSONObject.AddPair"/>
/// <seealso cref="System.JSON.TJSONObject.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LibraryMarkerToJson(const AMarker: TLibraryMarker): string;

/// <summary>Parses the schema_meta text.</summary>
/// <param name="AText">Stored value; '' or malformed reads as no marker.</param>
/// <returns>The marker; State = '' when absent or unparseable.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.AddLibraryPendingNotes (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas), DRagLint.CLI.IndexRun.PlanLibraryResolve (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.ComputeInfoIndexVerdict (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: Default, System.JSON.TJSONValue.GetValue/2, System.JSON.TJSONValue.ParseJSONValue/3, TJSONObject</para>
/// <para>Returns: Default(TLibraryMarker)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="System.JSON.TJSONValue.GetValue"/>
/// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LibraryMarkerFromJson(const AText: string): TLibraryMarker;

/// <summary>The decision table: opt-in x marker x readiness -> run the pass?</summary>
/// <param name="AWanted">The section opted in (libraryResolve) and no explicit --library-db named a store.</param>
/// <param name="AOldState">The stored marker state ('' when none).</param>
/// <param name="AHasBound">schema_meta external_stores is present (an earlier pass bound a library).</param>
/// <param name="AReady">The probe says the library is ready.</param>
/// <returns>RunPass is the extra RanCalls term; NewState is the state the marker takes if the pass then gets a library.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.PlanLibraryResolve (DRagLint.CLI.IndexRun.pas)</para>
/// <para>Calls: Default</para>
/// <para>Returns: Default(TLibraryDecision)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DecideLibraryResolve(AWanted: Boolean; const AOldState: string; AHasBound, AReady: Boolean): TLibraryDecision;

/// <summary>The user notice for a pending marker.</summary>
/// <param name="AMarker">A pending marker.</param>
/// <param name="ADb">The project DB path.</param>
/// <param name="ARemedy">The exact command that re-resolves it.</param>
/// <returns>A NOTE line saying the result is incomplete and how to repair it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas)</para>
/// <para>Calls: System.SysUtils.Format/2, System.SysUtils.FormatDateTime/2, UnixToDateTime</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.FormatDateTime"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LibraryPendingNote(const AMarker: TLibraryMarker; const ADb, ARemedy: string): string;

/// <summary>Tells whether an output line is the LibraryPendingNote.</summary>
/// <param name="ALine">One line of an engine run's output.</param>
/// <returns>True for that note only; False for every other NOTE.</returns>
/// <remarks>
/// Pure. For a caller that compares two outputs: the note says which library the index was resolved with, it is
/// not part of the answer.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CycleFix.AddApplyLines (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.SameCyclesOutput.Normalized (DRagLint.CLI.CycleFix.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: ALine.StartsWith(NOTE_HEAD) and ALine.Contains(PENDING_TEXT)</para>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsLibraryPendingNote(const ALine: string): Boolean;

implementation

uses
  System.SysUtils, System.DateUtils, System.JSON;

const
  NOTE_HEAD    = 'NOTE: ';
  PENDING_TEXT = ': library-bound edges pending (';

function LibraryMarkerToJson(const AMarker: TLibraryMarker): string;
begin
  var J: TJSONObject:= TJSONObject.Create;
  try
    J.AddPair('state', AMarker.State);
    J.AddPair('platform', AMarker.Platform);
    J.AddPair('library', AMarker.LibraryDb);
    J.AddPair('reason', AMarker.Reason);
    J.AddPair('library_fingerprint_seen', AMarker.FpSeen);
    J.AddPair('engine', AMarker.Engine);
    J.AddPair('since_unix', TJSONNumber.Create(AMarker.SinceUnix));
    J.AddPair('last_check_unix', TJSONNumber.Create(AMarker.LastCheckUnix));
    Result:= J.ToJSON;
  finally
    J.Free;
  end;
end;

function LibraryMarkerFromJson(const AText: string): TLibraryMarker;
begin
  Result:= Default(TLibraryMarker);
  if AText = '' then Exit;
  var V: TJSONValue;
  try
    V:= TJSONObject.ParseJSONValue(AText);
  except
    on E: Exception do V:= nil;
  end;
  try
    if (V is not TJSONObject) then Exit;
    var J: TJSONObject:= TJSONObject(V);
    Result.State        := J.GetValue<string>('state', '');
    Result.Platform     := J.GetValue<string>('platform', '');
    Result.LibraryDb    := J.GetValue<string>('library', '');
    Result.Reason       := J.GetValue<string>('reason', '');
    Result.FpSeen       := J.GetValue<string>('library_fingerprint_seen', '');
    Result.Engine       := J.GetValue<string>('engine', '');
    Result.SinceUnix    := J.GetValue<Int64>('since_unix', 0);
    Result.LastCheckUnix:= J.GetValue<Int64>('last_check_unix', 0);
  finally
    V.Free;
  end;
end;

function DecideLibraryResolve(AWanted: Boolean; const AOldState: string; AHasBound, AReady: Boolean): TLibraryDecision;
begin
  Result:= Default(TLibraryDecision);
  if not AWanted then Exit; { RunPass False, NewState '' : the marker is deleted }
  if not AReady then
  begin
    Result.NewState:= LIBSTATE_PENDING; { delay again: the pass cannot bind now }
    Exit;
  end;
  Result.NewState:= LIBSTATE_BOUND;
  { A ready library and a DB that never bound one (pending, or no marker and no external_stores). }
  Result.RunPass:= (AOldState = LIBSTATE_PENDING) or ((AOldState <> LIBSTATE_BOUND) and not AHasBound);
end;

function LibraryPendingNote(const AMarker: TLibraryMarker; const ADb, ARemedy: string): string;
begin
  var Since: string:= '';
  if AMarker.SinceUnix > 0 then
    Since:= ', since ' + FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(AMarker.SinceUnix, False));
  Result:= Format(NOTE_HEAD + '%s' + PENDING_TEXT + '%s%s) -- this answer is INCOMPLETE: callers/callees into the platform ' +
    'library may be missing; remedy: %s', [ADb, AMarker.Reason, Since, ARemedy]);
end;

function IsLibraryPendingNote(const ALine: string): Boolean;
begin
  Result:= ALine.StartsWith(NOTE_HEAD) and ALine.Contains(PENDING_TEXT);
end;

end.
