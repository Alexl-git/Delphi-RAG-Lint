unit DRagLint.Core.EngineHold;

{ ---------------------------------------------------------------------------
  THE ENGINE HOLD -- a way to ask the IDE plugin to let go of drag-lint.exe.

  THE PROBLEM IT SOLVES
    A running Windows process holds an EXECUTE LOCK on its own image. The
    Delphi plugin spawns `drag-lint.exe lsp --stdio` as a long-lived child, so
    while the IDE is open that child locks the very file
    build\build_draglint_win64.bat is trying to stage. The compile succeeds and
    the deploy fails, one line later, with a message that names the FILE and
    not the HOLDER.

    Verified for this design: the BPL itself contains no parser, linter or
    SQLite units, so the IDE loads NO tree-sitter or sqlite DLL in-process.
    Every lock on third_party\dll-win64\ comes from a spawned child. Stop the
    children and the whole folder becomes writable.

  WHY A FILE AND NOT A SOCKET OR A NAMED EVENT
    * The plugin's ghost-text socket server is OFF by default, so it cannot be
      relied on as a control channel -- a control path that only works when an
      unrelated feature is enabled is not a control path.
    * A named event carries no payload, so it cannot express "for how long",
      and a bare "stop now" is exactly the thing that does not work (see
      below).
    * A file carries the deadline, survives an IDE restart, can be set BEFORE
      the IDE is even running, and can be read with `type` when something looks
      wrong. Nothing about this needs to be fast.

  A BARE "STOP" IS NOT ENOUGH, AND THAT IS THE WHOLE POINT
    Killing the server loses a race: the client restarts it within about a
    second and the build fails again. Measured the hard way against VS Code on
    2026-08-27 -- it took a kill-loop running for the DURATION of the build to
    stage cleanly. So the sentinel expresses a WINDOW, not an event: stop, and
    then stay stopped until the deadline passes.

  IT FAILS OPEN, DELIBERATELY
    A missing, empty, unparseable or expired sentinel means NOT HELD. The two
    failure directions are not symmetric: failing open costs a blocked build,
    which is visible, retryable and understood; failing closed would leave the
    IDE silently without hovers, completion or diagnostics with no error
    anywhere and no obvious way back. A corrupt file must never be able to mute
    the IDE.
  --------------------------------------------------------------------------- }

interface

const
  /// <summary>Default hold, in seconds, when a caller does not name one.
  /// Comfortably longer than a full engine build (~12 s compile plus staging)
  /// and short enough that a crashed build cannot leave the IDE mute for
  /// long.</summary>
  ENGINE_HOLD_DEFAULT_SECONDS = 120;

  /// <summary>Longest hold that will be written. A typo in a script must not
  /// be able to silence the IDE for a week.</summary>
  ENGINE_HOLD_MAX_SECONDS = 3600;

  /// <summary>The owner a hold written without an owner belongs to: a bare
  /// `ide-release --seconds N`, or a hold a 1.58 engine wrote.</summary>
  ENGINE_HOLD_UNOWNED = 'unowned';

type
  /// <summary>One live hold and who wrote it, as EngineHoldEntries reports it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dl-console]declaration (DRagLint.Core.EngineHold.pas), DRagLint.CLI.Shutdown.DoIdeRelease (DRagLint.CLI.Shutdown.pas), DRagLint.CLI.Shutdown.HoldsJson (DRagLint.CLI.Shutdown.pas), [dl-console]DRagLint.Console.Engine.HoldNotice (DRagLint.Console.Engine.pas), [dl-console]DRagLint.Core.EngineHold.EngineHoldEntries (DRagLint.Core.EngineHold.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Shutdown, [dl-console]DRagLint.Console.Engine, [dl-console]DRagLint.Core.EngineHold</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEngineHoldEntry = record
    /// <summary>The owner name (ENGINE_HOLD_UNOWNED for a hold nobody named).</summary>
    Owner      : string ;
    /// <summary>Whole seconds this owner's hold has left; always &gt; 0.</summary>
    SecondsLeft: Integer;
  end;

{ ---------------------------------------------------------------------------
  PER-OWNER HOLDS (v159 HOLD, REV-158 nit 2)

  Up to 1.58 the hold was ONE un-owned sentinel, so any `--resume` cleared
  everybody's hold: a re-parse's `finally --resume` lifted the hold the owner
  set by hand, and a stage-engine recovery lifted the re-parse's.

  Now each holder names itself (`ide-release --owner X`) and gets its own file,
  %LOCALAPPDATA%\drag-lint\engine-hold.d\<owner>, one UTC epoch deadline. A
  resume names its owner too and removes only that file.

  The bare engine-hold file is KEPT, and it is still the only thing a reader
  looks at (EngineIsHeld, the VS Code extension, a 1.58 plugin still loaded in
  an IDE): after every change it is rewritten to the LONGEST live owned
  deadline, or deleted when none is left. Readers did not change at all.

  A 1.58 WRITER only touches the bare file. A writer here first compares the
  bare file with the longest owned deadline: when they differ, somebody wrote
  the bare file without an owner, and that deadline is adopted as the
  ENGINE_HOLD_UNOWNED hold before anything else changes -- so a 1.58 hold
  survives an owned resume instead of being overwritten by it.

  Changes run under %LOCALAPPDATA%\drag-lint\engine-hold.lock (exclusive open,
  short retry). A writer that cannot get the lock in time goes ahead without
  it: the worst a race costs is a hold that ends at its deadline instead of at
  its resume, which is the fail-open direction.
  --------------------------------------------------------------------------- }

/// <summary>Absolute path of the sentinel file the hold is expressed in.</summary>
/// <returns><c>%LOCALAPPDATA%\drag-lint\engine-hold</c>. Per-user on purpose:
/// the IDE and the build run as the same user, and a machine-wide file would
/// need permissions this does not deserve.</returns>
/// <remarks>
/// NOT TPath.GetTempPath, and that is not a style preference -- it was tried
/// and it does not work. TEMP is per-PROCESS: this machine's shell has
/// TEMP=C:\TEMP while the IDE resolves it to %LOCALAPPDATA%\Temp, so the
/// writer and the reader looked in two different directories and the hold
/// silently never arrived. A rendezvous between two processes cannot be built
/// on a variable either of them may have inherited differently. Caught by
/// running it, not by reading it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Shutdown.DoIdeRelease (DRagLint.CLI.Shutdown.pas), DRagLint.Core.EngineHold.ChangeHold (DRagLint.Core.EngineHold.pas), DRagLint.Core.EngineHold.EngineHoldEntries (DRagLint.Core.EngineHold.pas), DRagLint.Core.EngineHold.EngineIsHeld (DRagLint.Core.EngineHold.pas), DRagLint.Core.EngineHold.SetBare (DRagLint.Core.EngineHold.pas)</para>
/// <para>Calls: DRagLint.Core.EngineHold.EngineHoldDir</para>
/// <para>Returns: TPath.Combine(EngineHoldDir, HOLD_FILE_NAME)</para>
/// <seealso cref="DRagLint.Core.EngineHold.EngineHoldDir"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EngineHoldFilePath: string;

/// <summary>Asks any running drag-lint IDE plugin to stop its engine child
/// processes and not respawn them until the hold expires.</summary>
/// <param name="ASeconds">How long to hold, clamped to 1 ..
/// ENGINE_HOLD_MAX_SECONDS. Values below 1 become
/// ENGINE_HOLD_DEFAULT_SECONDS.</param>
/// <param name="AError">Set to the failure reason when the result is False;
/// set to '' otherwise.</param>
/// <param name="AOwner">Who holds: 1-64 characters of A-Z a-z 0-9 . _ - (not starting with a dot).
/// '' means ENGINE_HOLD_UNOWNED, the 1.58 behaviour. Writing again under the
/// same owner replaces that owner's deadline; other owners are untouched.</param>
/// <returns>True when the sentinel was written; False (AError set) when it
/// could not be, or AOwner is not a valid owner name.</returns>
/// <remarks>
/// Writing the sentinel does NOT itself stop anything -- the plugin
/// observes it on its status timer. A caller that needs the lock gone must
/// still wait for it. The bare sentinel then carries the longest live deadline
/// of every owner (see PER-OWNER HOLDS above).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Shutdown.DoIdeRelease (DRagLint.CLI.Shutdown.pas)</para>
/// <para>Calls: DRagLint.Core.EngineHold.ChangeHold</para>
/// <para>Returns: ChangeHold(AOwner, Secs, False, AError)</para>
/// <seealso cref="DRagLint.Core.EngineHold.ChangeHold"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HoldEngine(ASeconds: Integer; out AError: string; const AOwner: string = ''): Boolean;

/// <summary>Ends ONE owner's hold immediately (or every hold, with AAll).
/// The plugin may respawn its engine once no owner holds any more.</summary>
/// <param name="AError">Set to the failure reason when the result is False.</param>
/// <param name="AOwner">The owner whose hold ends; '' means
/// ENGINE_HOLD_UNOWNED (a bare hold, including one a 1.58 engine wrote).
/// Another owner's hold is never touched.</param>
/// <param name="AAll">True ends every owner's hold (`--resume --all`).</param>
/// <returns>True when that owner holds nothing any more -- INCLUDING when it
/// held nothing to begin with, which is a success, not an error. False when a
/// file could not be removed or AOwner is not a valid owner name.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Shutdown.DoIdeRelease (DRagLint.CLI.Shutdown.pas)</para>
/// <para>Calls: DRagLint.Core.EngineHold.ChangeHold</para>
/// <para>Returns: ChangeHold(AOwner, 0, AAll, AError)</para>
/// <seealso cref="DRagLint.Core.EngineHold.ChangeHold"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReleaseEngineHold(out AError: string; const AOwner: string = ''; AAll: Boolean = False): Boolean;


/// <summary>Every live hold and its owner, for `ide-release --status`.</summary>
/// <returns>One entry per owner with a live deadline, sorted by owner; a live
/// bare deadline no owner accounts for (a 1.58 writer) is listed as
/// ENGINE_HOLD_UNOWNED. Empty when nothing holds.</returns>
/// <remarks>
/// Read-only: tidies nothing, writes nothing. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Shutdown.DoIdeRelease (DRagLint.CLI.Shutdown.pas), DRagLint.CLI.Shutdown.HoldsJson (DRagLint.CLI.Shutdown.pas)</para>
/// <para>Calls: DRagLint.Core.EngineHold.EngineHoldFilePath, DRagLint.Core.EngineHold.LongestDeadline, DRagLint.Core.EngineHold.NowEpochUtc, DRagLint.Core.EngineHold.ReadDeadline, DRagLint.Core.EngineHold.ReadOwners, Integer, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TDictionary.TPairEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TPairEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Sort/1, System.Generics.Collections.TList.ToArray, System.SysUtils.CompareText/2</para>
/// <para>Returns: nil; List.ToArray</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.EngineHold.EngineHoldFilePath"/>
/// <seealso cref="DRagLint.Core.EngineHold.LongestDeadline"/>
/// <seealso cref="DRagLint.Core.EngineHold.NowEpochUtc"/>
/// <seealso cref="DRagLint.Core.EngineHold.ReadDeadline"/>
/// <seealso cref="DRagLint.Core.EngineHold.ReadOwners"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EngineHoldEntries: TArray<TEngineHoldEntry>;

/// <summary>True while a hold is live.</summary>
/// <param name="ASecondsLeft">Whole seconds remaining, or 0 when not held.</param>
/// <returns>False for a missing, empty, unparseable or expired sentinel -- see
/// the unit header on why this fails open.</returns>
/// <remarks>
/// Cheap enough to call from a 1 s UI timer: one stat and one short
/// read. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Shutdown.DoIdeRelease (DRagLint.CLI.Shutdown.pas), [dclDragLintWizard]DragLint.Plugin.Editor.EnsureLspClient (DragLint.Plugin.Editor.pas), [dclDragLintWizard]DragLint.Plugin.JobQueue.TDragLintJobQueue.WaitWhileEngineHeld (DragLint.Plugin.JobQueue.pas), [dclDragLintWizard]DragLint.Plugin.StatusBar.TDragLintStatusBar.PollEngineHold (DragLint.Plugin.StatusBar.pas)</para>
/// <para>Calls: DRagLint.Core.EngineHold.EngineHoldFilePath, DRagLint.Core.EngineHold.NowEpochUtc, Integer, System.SysUtils.TEncoding.GetASCII, System.SysUtils.Trim, System.SysUtils.TryStrToInt64</para>
/// <para>Returns: False; True</para>
/// <para>Catches: Exception (empty); Exception (swallowed)</para>
/// <para>Mutates: ASecondsLeft (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.EngineHold.EngineHoldFilePath"/>
/// <seealso cref="DRagLint.Core.EngineHold.NowEpochUtc"/>
/// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TryStrToInt64"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EngineIsHeld(out ASecondsLeft: Integer): Boolean;

/// <summary>The note the IDE plugin shows while a hold is live.</summary>
/// <param name="ASecondsLeft">Whole seconds remaining, from EngineIsHeld.</param>
/// <returns>`drag-lint: engine released for a rebuild (Ns left)`.</returns>
/// <remarks>
/// The one text for the status strip and the editor; the wiki page ide-release quotes it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: System.SysUtils.Format/2</para>
/// <para>Returns: Format(HOLD_NOTE_HEAD + '%ds left)', [ASecondsLeft])</para>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EngineHoldNote(ASecondsLeft: Integer): string;

/// <summary>Is a note text one that EngineHoldNote wrote?</summary>
/// <param name="AText">A status-strip note.</param>
/// <returns>True for every EngineHoldNote text, whatever its seconds; False for '' and any other note.</returns>
/// <remarks>
/// Pure. 1.70: the editor writes the hold note while the drag-lint panel may be closed; a strip created
/// later must recognise it to clear it once the hold has ended (it showed "released (60s left)" with no hold).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: AText.StartsWith(HOLD_NOTE_HEAD)</para>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsEngineHoldNote(const AText: string): Boolean;

implementation

uses
  DRagLint.Core.DirWalk,
  Winapi.Windows
  , System.SysUtils
  , System.IOUtils
  , System.DateUtils
  , System.Classes
  , System.Generics.Collections
  , System.Generics.Defaults
  ;

const
  HOLD_DIR_NAME   = 'drag-lint' ;
  HOLD_FILE_NAME  = 'engine-hold';
  HOLD_OWNERS_DIR = 'engine-hold.d';    // one file per owner, named after it
  HOLD_LOCK_FILE  = 'engine-hold.lock'; // beside, not inside, the owners dir: it is not an owner
  HOLD_OWNER_MAX  = 64;
  LOCK_TRIES      = 40;
  LOCK_RETRY_MS   = 50;                 // 40 tries with a pause of 50 ms: measured about 3 s (Release) to 6 s (Debug) for a blocked command; then go ahead unlocked

function EngineHoldDir: string;
var
  Base: string;
begin
  { LOCALAPPDATA first: it is the one per-user location both a shell and the
    IDE agree on. TPath.GetCachePath resolves to the same place and is the
    fallback for a stripped environment; TEMP is the last resort ONLY because
    something is better than an empty path -- see EngineHoldFilePath's remarks
    for why it is not the primary. }
  Base:= GetEnvironmentVariable('LOCALAPPDATA');
  if Base = '' then Base:= TPath.GetCachePath;
  if Base = '' then Base:= TPath.GetTempPath;
  Result:= TPath.Combine(Base, HOLD_DIR_NAME);
end;

function EngineHoldFilePath: string;
begin
  Result:= TPath.Combine(EngineHoldDir, HOLD_FILE_NAME);
end;

{ UTC epoch seconds, not a local TDateTime string. A local timestamp would be
  ambiguous for one hour every autumn and an hour wrong every spring, and this
  file is read by a different process than the one that wrote it. }
function NowEpochUtc: Int64;
var
  ST: TSystemTime;
begin
  { The OS's UTC clock: TTimeZone.ToUniversalTime(Now) is an hour off for the whole of a DST-transition
    day (lane 140-cli DST). }
  GetSystemTime(ST);
  Result:= DateTimeToUnix(SystemTimeToDateTime(ST), {AInputIsUTC=}True);
end;

{ A hold owner becomes a FILE NAME: 1-64 characters of A-Z a-z 0-9 . _ -, not starting with a dot, so a path
  separator or '..' never gets through. '' is not valid here; the writers map it to ENGINE_HOLD_UNOWNED first. }
function IsValidEngineHoldOwner(const AOwner: string): Boolean;
var
  C: Char;
begin
  Result:= (AOwner <> '') and (Length(AOwner) <= HOLD_OWNER_MAX) and (AOwner[1] <> '.');
  if not Result then Exit;
  for C in AOwner do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '.', '_', '-']) then Exit(False);
end;

function OwnersDir: string;
begin
  Result:= TPath.Combine(EngineHoldDir, HOLD_OWNERS_DIR);
end;

function OwnerFilePath(const AOwner: string): string;
begin
  Result:= TPath.Combine(OwnersDir, AOwner);
end;

{ The owner a writer means: '' is the bare (1.58) hold. '' out = invalid. }
function EffectiveOwner(const AOwner: string): string;
begin
  Result:= if AOwner = '' then ENGINE_HOLD_UNOWNED else AOwner;
  if not IsValidEngineHoldOwner(Result) then Result:= '';
end;

{ One deadline file: False when it exists but cannot be read (locked); else True
  with 0 for missing, empty or unparseable. }
function TryReadDeadline(const APath: string; out ADeadline: Int64): Boolean;
begin
  ADeadline:= 0;
  try
    if TFile.Exists(APath) and not TryStrToInt64(Trim(TFile.ReadAllText(APath, TEncoding.ASCII)), ADeadline) then ADeadline:= 0;
    Result:= True;
  except
    on Exception do
    begin
      ADeadline:= 0; { a locked or unreadable file holds nothing -- fail open }
      Result:= False;
    end;
  end; // try
end;

{ One deadline file: 0 for missing, empty, unparseable or unreadable. }
function ReadDeadline(const APath: string): Int64;
begin
  TryReadDeadline(APath, Result);
end;

procedure WriteDeadline(const APath: string; ADeadline: Int64);
begin
  if not TryCreateFolder(ExtractFileDir(APath)) then RaiseLastOSError;
  TFile.WriteAllText(APath, IntToStr(ADeadline), TEncoding.ASCII);
end;

procedure DeleteIfPresent(const APath: string);
begin
  if (not System.SysUtils.DeleteFile(APath))
     and (GetLastError <> ERROR_FILE_NOT_FOUND) and (GetLastError <> ERROR_PATH_NOT_FOUND) then RaiseLastOSError;
end;

{ Runs AAction, retrying LOCK_TRIES x LOCK_RETRY_MS on any failure: a reader that
  has the file open deny-write (the IDE plugin's status timer, EngineIsHeld) makes
  a write or delete fail with a sharing violation for a moment (REV-159 S3). The
  last failure propagates, so the caller reports it. }
procedure WithRetry(const AAction: TProc);
var
  Attempt: Integer;
begin
  for Attempt:= 1 to LOCK_TRIES do
    try
      AAction();
      Exit;
    except
      on Exception do
        if Attempt = LOCK_TRIES then raise
        else Sleep(LOCK_RETRY_MS);
    end; // try
end;

{ Rewrites the bare sentinel to ADeadline, or deletes it for 0 or less. }
procedure SetBare(ADeadline: Int64);
begin
  WithRetry(
    procedure
    begin
      if ADeadline > 0 then WriteDeadline(EngineHoldFilePath, ADeadline)
      else DeleteIfPresent(EngineHoldFilePath);
    end);
end;

{ Live owned deadlines. ATidy deletes the expired and unparseable owner files
  (a writer does; the read-only status does not); one that cannot be READ (open
  elsewhere) is skipped and kept, never deleted. Caller frees. }
function ReadOwners(ANow: Int64; ATidy: Boolean): TDictionary<string, Int64>;
var
  F: string;
  D: Int64;
begin
  Result:= TDictionary<string, Int64>.Create;
  try
    if not TDirectory.Exists(OwnersDir) then Exit;
    for F in TDirectory.GetFiles(OwnersDir) do
    begin
      if not IsValidEngineHoldOwner(TPath.GetFileName(F)) then Continue;
      if not TryReadDeadline(F, D) then Continue;
      if D > ANow then Result.AddOrSetValue(TPath.GetFileName(F), D)
      else if ATidy then DeleteIfPresent(F);
    end;
  except
    Result.Free;
    raise;
  end; // try
end;

function LongestDeadline(AOwners: TDictionary<string, Int64>): Int64;
var
  D: Int64;
begin
  Result:= 0;
  for D in AOwners.Values do
    if D > Result then Result:= D;
end;

{ Exclusive lock beside the sentinel; nil when it could not be had in time
  (the caller then goes ahead: see PER-OWNER HOLDS on why that is safe). }
function AcquireHoldLock: TFileStream;
var
  Attempt: Integer;
begin
  Result:= nil;
  if not TryCreateFolder(EngineHoldDir) then Exit; { no directory: the write that follows reports why }
  for Attempt:= 1 to LOCK_TRIES do
  begin
    try
      Exit(TFileStream.Create(TPath.Combine(EngineHoldDir, HOLD_LOCK_FILE), fmCreate or fmShareExclusive));
    except  // a retry loop: the create failure IS the signal to wait and try again; after LOCK_TRIES the caller goes ahead unlocked (PER-OWNER HOLDS)
      on EFileStreamError do Sleep(LOCK_RETRY_MS); { another writer has it open }
    end; // try
  end;
end;

{ The one place a hold changes. ASeconds > 0 sets AOwner's hold, 0 ends it;
  AAll ends every hold. The bare sentinel carries the longest live owned deadline
  (or is deleted), which is all a reader ever looks at.
  REV-159 S3 -- a failed write must leave nothing a later call misreads:
  * every bare write / delete retries (WithRetry: a reader may have it open);
  * a SET that keeps or grows the bare deadline writes the owner file first, then
    the bare file; a SET that shrinks it (an owner shortening its own longest
    hold) and an END rewrite the bare file first, then the owner file(s). Either
    way a failure leaves the bare deadline no LATER than every owned one, and the
    owner's own file in place, so its retry still finds and clears it;
  * a bare deadline is adopted as `unowned` only when it is LATER than every
    owned one -- a bare file left SHORTER by a failed write is no 1.58 hold. }
function ChangeHold(const AOwner: string; ASeconds: Integer; AAll: Boolean; out AError: string): Boolean;
var
  Lock  : TFileStream;
  Owners: TDictionary<string, Int64>;
  Owner : string;
  NowSec: Int64;
  Bare  : Int64;
begin
  AError:= '';
  Owner:= EffectiveOwner(AOwner);
  if Owner = '' then
  begin
    AError:= Format('invalid hold owner "%s": use 1-%d characters of A-Z a-z 0-9 . _ - (not starting with a dot)', [AOwner, HOLD_OWNER_MAX]);
    Exit(False);
  end;
  try
    Lock:= AcquireHoldLock;
    try
      NowSec:= NowEpochUtc;
      Owners:= ReadOwners(NowSec, {ATidy=}True);
      try
        { A live bare deadline that no owner accounts for was written without an
          owner -- by a 1.58 engine, or a bare write that raced. Adopt it, so the
          rewrite below cannot drop it. }
        Bare:= ReadDeadline(EngineHoldFilePath);
        if (Bare > NowSec) and (Bare > LongestDeadline(Owners)) then
        begin
          WriteDeadline(OwnerFilePath(ENGINE_HOLD_UNOWNED), Bare);
          Owners.AddOrSetValue(ENGINE_HOLD_UNOWNED, Bare);
        end;
        if AAll then
        begin
          SetBare(0);
          for Owner in Owners.Keys do DeleteIfPresent(OwnerFilePath(Owner));
        end
        else if ASeconds > 0 then
        begin
          { Deadline, not duration: the reader must not have to know when this was
            written, and a reader that starts later must reach the same answer. }
          Owners.AddOrSetValue(Owner, NowSec + ASeconds);
          if LongestDeadline(Owners) < Bare then
          begin
            { The bare file SHRINKS (an owner shortens its own longest hold): bare first, as for an END, so a
              failed bare write leaves the owner file at its old deadline -- never a bare file longer than every
              owned one, which the next call would adopt as `unowned` (v160 RACE, REV-159 S3 residual). }
            SetBare(LongestDeadline(Owners));
            WriteDeadline(OwnerFilePath(Owner), NowSec + ASeconds);
          end
          else
          begin
            WriteDeadline(OwnerFilePath(Owner), NowSec + ASeconds);
            SetBare(LongestDeadline(Owners));
          end;
        end
        else
        begin
          Owners.Remove(Owner);
          SetBare(if LongestDeadline(Owners) > NowSec then LongestDeadline(Owners) else 0);
          DeleteIfPresent(OwnerFilePath(Owner));
        end;
        Result:= True;
      finally
        Owners.Free;
      end; // try
    finally
      Lock.Free;
    end; // try
  except
    on E: Exception do
    begin
      AError:= E.Message;
      Result:= False;
    end;
  end; // try
end;

function HoldEngine(ASeconds: Integer; out AError: string; const AOwner: string): Boolean;
var
  Secs: Integer;
begin
  Secs:= ASeconds;
  if Secs < 1 then Secs:= ENGINE_HOLD_DEFAULT_SECONDS;
  if Secs > ENGINE_HOLD_MAX_SECONDS then Secs:= ENGINE_HOLD_MAX_SECONDS;
  Result:= ChangeHold(AOwner, Secs, {AAll=}False, AError);
end;

function ReleaseEngineHold(out AError: string; const AOwner: string; AAll: Boolean): Boolean;
begin
  { "Nothing to release" is the desired end state, so it is a success. A
    caller scripting this should not have to special-case the common case. }
  Result:= ChangeHold(AOwner, 0, AAll, AError);
end;

function EngineHoldEntries: TArray<TEngineHoldEntry>;
var
  Owners: TDictionary<string, Int64>;
  List  : TList<TEngineHoldEntry>;
  E     : TEngineHoldEntry;
  Pair  : TPair<string, Int64>;
  NowSec: Int64;
  Bare  : Int64;
begin
  Result:= nil;
  try
    NowSec:= NowEpochUtc;
    Owners:= ReadOwners(NowSec, {ATidy=}False);
    List:= TList<TEngineHoldEntry>.Create;
    try
      Bare:= ReadDeadline(EngineHoldFilePath);
      { The writers' adoption rule (ChangeHold): only a bare deadline LATER than every owned one is a hold nobody
        named; a shorter one is a bare write that failed after its owner file was written, not a hold of its own. }
      if (Bare > NowSec) and (Bare > LongestDeadline(Owners)) then Owners.AddOrSetValue(ENGINE_HOLD_UNOWNED, Bare);
      for Pair in Owners do
      begin
        E.Owner      := Pair.Key;
        E.SecondsLeft:= Integer(if Pair.Value - NowSec > ENGINE_HOLD_MAX_SECONDS then ENGINE_HOLD_MAX_SECONDS else Pair.Value - NowSec);
        List.Add(E);
      end;
      List.Sort(TComparer<TEngineHoldEntry>.Construct(
        function(const L, R: TEngineHoldEntry): Integer begin Result:= CompareText(L.Owner, R.Owner); end));
      Result:= List.ToArray;
    finally
      List.Free;
      Owners.Free;
    end; // try
  except
    on Exception do Result:= nil; { status must never raise -- fail open }
  end; // try
end;

function EngineIsHeld(out ASecondsLeft: Integer): Boolean;
var
  Raw     : string;
  Deadline: Int64 ;
  Left    : Int64 ;
begin
  ASecondsLeft:= 0;
  Result      := False;
  try
    if not TFile.Exists(EngineHoldFilePath) then Exit;
    Raw:= Trim(TFile.ReadAllText(EngineHoldFilePath, TEncoding.ASCII));
    if Raw = '' then Exit;
    if not TryStrToInt64(Raw, Deadline) then Exit; { unparseable -> not held }
    Left:= Deadline - NowEpochUtc;
    if Left <= 0 then
    begin
      { Expired. Tidy it away so the next reader does not have to parse it
        again, but a failure to delete is irrelevant -- the deadline already
        answered the question. }
      try TFile.Delete(EngineHoldFilePath); except { best effort } end;
      Exit;
    end;
    if Left > ENGINE_HOLD_MAX_SECONDS then Left:= ENGINE_HOLD_MAX_SECONDS;
    ASecondsLeft:= Integer(Left);
    Result      := True;
  except  // dl:ok bare-except@651d -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
    { A locked or unreadable sentinel is NOT a hold -- see the unit header. }
    ASecondsLeft:= 0;
    Result      := False;
  end; // try
end;

const
  { The fixed head of every EngineHoldNote text; IsEngineHoldNote matches on it. }
  HOLD_NOTE_HEAD = 'drag-lint: engine released for a rebuild (';

function EngineHoldNote(ASecondsLeft: Integer): string;
begin
  Result:= Format(HOLD_NOTE_HEAD + '%ds left)', [ASecondsLeft]);
end;

function IsEngineHoldNote(const AText: string): Boolean;
begin
  Result:= AText.StartsWith(HOLD_NOTE_HEAD);
end;

end.
