unit DragLint.Plugin.Diagnose;

{ Session 27 (2026-08-17): "what is drag-lint actually doing right now?"

  This unit exists because of a specific, expensive failure. The IDE spent
  months resolving RTL/VCL symbols against a 1.5 GB library index left over from
  before the 2026-08-11 layout change. Nothing was broken in a way anyone could
  see: a stale index answers confidently, just with older and fewer results. The
  cause was a manifest probe built from Settings.ExePath, which defaults to the
  bare name 'drag-lint.exe' -- so ExtractFilePath returned '' and the probe
  looked for a RELATIVE drag-lint.json against the IDE's working directory,
  found nothing, and silently fell back.

  Every one of those steps was invisible. One line of UI -- which library index
  is in use, and why -- would have exposed it in seconds instead of a day.

  PERFORMANCE CONTRACT, load-bearing: nothing here may COUNT rows. Measured on
  the 3 GB library-Win32.sqlite, `schema --format json` takes 38 s because it
  runs COUNT(*) per table. Size and mtime come from the FILE SYSTEM. A status
  screen that is slow does not get opened, and a status screen nobody opens
  reports nothing.

  AMENDED 2026-09-01 -- FRESHNESS IS NOW REPORTED, and the contract never
  forbade it. The rule above was read as "never look inside a database", so this
  screen showed [ok] beside an index that was a whole extractor version behind:
  [ok] meant PRESENT, and the one screen built to stop a stale index answering
  confidently was blind to the staleness that matters most. The owner asked for
  it directly: "it is possible extract versions of engine and other components
  as you report them in About and compare to the DB version".

  It is a FINGERPRINT COMPARISON, not a count -- two schema_meta rows per file --
  and it is delegated to `info --json --db ...`, which already exists and which
  DiagVersions already spawns. MEASURED on this machine: 0.099 s for the
  DataCopy index PLUS the 2.37 GB library index, in ONE spawn. That is three
  orders of magnitude away from the 38 s the contract was written against, and
  the difference is entirely COUNT(*) -- which is exactly what the original
  measurement was about. }

interface

uses
  System.SysUtils
  , DragLint.Plugin.CliAsync
  ;

type
  /// <summary>How a diagnose line should read: healthy, suspicious, broken, or
  /// merely informational.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.DiagIndexes (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.DiagProcess (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.Line (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.SevOf (DragLint.Plugin.Diagnose.pas) (+2 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDiagSeverity = (dsOk, dsInfo, dsWarn, dsBad);

  /// <summary>A configuration problem this plugin can correct by itself.</summary>
  /// <remarks>
  /// Only settings with ONE unambiguous correct value belong here. A
  /// "Fix" button that guesses is worse than no button: it turns a visible
  /// warning into an invisible wrong setting.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.AboutForm.pas), declaration (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.AboutForm.TDLFixInvoker.Create (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.DescribeDiagFix (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.Line (DragLint.Plugin.Diagnose.pas) (+1 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDiagFix = (
    dfNone,       { nothing to offer                                        }
    dfExePath,    { Settings.ExePath -> the full path of the resolved engine }
    dfDbTemplate  { DbPathTemplate   -> the current _D-RAG default           }
  );

  /// <summary>One caption/value row of the diagnose report.</summary>
  /// <remarks>
  /// The About screen colours Value by Severity (dsBad = red); the
  /// text report renders the same rows with a leading marker, so both surfaces
  /// are generated from one source and cannot drift.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent.RenderGroup (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.Add (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.HasProblem (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.Line (DragLint.Plugin.Diagnose.pas) (+2 more)</para>
  /// <para>Used in units: DragLint.Plugin.AboutForm, DragLint.Plugin.Diagnose</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDiagLine = record
    Caption : string       ;
    Value   : string       ;
    Severity: TDiagSeverity;
    Fix     : TDiagFix     ;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent.RenderGroup (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.Add (DragLint.Plugin.Diagnose.pas), DragLint.Plugin.Diagnose.HasProblem (DragLint.Plugin.Diagnose.pas) (+7 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDiagLines = TArray<TDiagLine>;

/// <summary>Describes what a fix would change, WITHOUT changing it.</summary>
/// <param name="AFix">The fix to describe.</param>
/// <param name="ACurrent">Receives the current value.</param>
/// <param name="AProposed">Receives the value that would be written.</param>
/// <returns>True when the fix applies and the two values differ.</returns>
/// <remarks>
/// Separate from ApplyDiagFix so the confirmation prompt shows the
/// exact before/after. Writing to a user's registry without showing what
/// changes is not a fix, it is a surprise. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDLFixInvoker.Click (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.ApplyDiagFix (DragLint.Plugin.Diagnose.pas)</para>
/// <para>Calls: DragLint.Plugin.ExeResolver.ResolveEngine, DragLint.Plugin.Settings.DefaultSettings, DragLint.Plugin.Settings.LoadSettings, ExtractFilePath, FileExists, SameText, Trim</para>
/// <para>Returns: False; not SameText(Trim(ACurrent), Trim(AProposed))</para>
/// <para>Mutates: ACurrent (out), AProposed (out)</para>
/// <seealso cref="DragLint.Plugin.ExeResolver.ResolveEngine"/>
/// <seealso cref="DragLint.Plugin.Settings.DefaultSettings"/>
/// <seealso cref="DragLint.Plugin.Settings.LoadSettings"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DescribeDiagFix(AFix: TDiagFix; out ACurrent, AProposed: string): Boolean;

/// <summary>Applies a fix by writing the corrected setting to the registry.</summary>
/// <param name="AFix">The fix to apply.</param>
/// <param name="AError">Receives the failure reason when the result is False.</param>
/// <returns>True when the setting was written.</returns>
/// <remarks>
/// Caller is expected to have confirmed with the user first -- see
/// DescribeDiagFix. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDLFixInvoker.Click (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: DragLint.Plugin.Diagnose.DescribeDiagFix, DragLint.Plugin.Settings.LoadSettings, DragLint.Plugin.Settings.SaveSettings</para>
/// <para>Returns: False; True</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: AError (out)</para>
/// <seealso cref="DragLint.Plugin.Diagnose.DescribeDiagFix"/>
/// <seealso cref="DragLint.Plugin.Settings.LoadSettings"/>
/// <seealso cref="DragLint.Plugin.Settings.SaveSettings"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyDiagFix(AFix: TDiagFix; out AError: string): Boolean;

/// <summary>Asks the engine `info --json`, off the main thread, for what DiagVersions,
/// DiagIndexes and BuildDiagnoseReport report from it (IDE-MAINTHREAD-CLI). ADone then
/// builds the screen from the answers.</summary>
/// <param name="ASlot">The screen's slot; a newer call supersedes the run, and
/// freeing the slot means ADone never runs. The caller owns it.</param>
/// <param name="ADone">Runs once on the main thread when both answers are in, however
/// they ended; at once when there is no engine to ask.</param>
/// <remarks>
/// Main thread only. The answers replace the previous ones at the start, so
/// a screen never shows an answer older than its own request.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.DoCopyReport (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.DoDiagnose (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: ADone, DragLint.Plugin.CliAsync.TCliRunSlot.Cancel, DragLint.Plugin.DbResolver.GetPlatformAwareLibraryDbPathEx, DragLint.Plugin.DbResolver.ResolveActiveIndexDbs, DragLint.Plugin.Diagnose.EngineInfoCmd, DragLint.Plugin.Diagnose.FetchEngineInfoStep, DragLint.Plugin.Diagnose.IndexRowDbs, DragLint.Plugin.ExeResolver.EngineExeOrEmpty, DragLint.Plugin.LspClient.DebugLog, DragLint.Plugin.Settings.LoadSettings</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.CliAsync.TCliRunSlot.Cancel"/>
/// <seealso cref="DragLint.Plugin.DbResolver.GetPlatformAwareLibraryDbPathEx"/>
/// <seealso cref="DragLint.Plugin.DbResolver.ResolveActiveIndexDbs"/>
/// <seealso cref="DragLint.Plugin.Diagnose.EngineInfoCmd"/>
/// <seealso cref="DragLint.Plugin.Diagnose.FetchEngineInfoStep"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RefreshEngineInfo(ASlot: TCliRunSlot; const ADone: TProc);

/// <summary>Plugin, engine, tree-sitter and graph-viewer versions.</summary>
/// <returns>Rows for the Versions group.</returns>
/// <remarks>
/// Reads the answer RefreshEngineInfo fetched; spawns nothing. Without one
/// the engine row says so. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.BuildDiagnoseReport (DragLint.Plugin.Diagnose.pas)</para>
/// <para>Calls: DragLint.Plugin.Diagnose.Add, DragLint.Plugin.Diagnose.EngineInfoJson, DragLint.Plugin.Diagnose.Line, DragLint.Plugin.ExeResolver.EngineExeOrEmpty, ExtractFilePath, FileAge, FileExists, FormatDateTime, GetModuleName</para>
/// <para>Returns: nil</para>
/// <seealso cref="DragLint.Plugin.Diagnose.Add"/>
/// <seealso cref="DragLint.Plugin.Diagnose.EngineInfoJson"/>
/// <seealso cref="DragLint.Plugin.Diagnose.Line"/>
/// <seealso cref="DragLint.Plugin.ExeResolver.EngineExeOrEmpty"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DiagVersions: TDiagLines;

/// <summary>Versions of the sibling tools in the same family -- YADF, YADFOT,
/// YADFSetup -- read from the artefacts that are actually INSTALLED.</summary>
/// <returns>Rows for the "Related tools" group; dsInfo when a tool is simply
/// not installed, which is normal and not a fault.</returns>
/// <remarks>
/// YADFOT is located through the IDE's own Known Packages list rather
/// than a guessed path, so the row reports the package the IDE actually loads.
/// The other two are its siblings on disk. File-system reads only -- no
/// network. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: DragLint.Plugin.Diagnose.Add, DragLint.Plugin.Diagnose.DiagRelatedTools.AddTool, DragLint.Plugin.Diagnose.Line, DragLint.Plugin.Updates.FileVersionOf, DragLint.Plugin.Updates.FindKnownPackagePath, DragLint.Plugin.Updates.FindYadfTool, FileExists</para>
/// <para>Returns: nil</para>
/// <seealso cref="DragLint.Plugin.Diagnose.Add"/>
/// <seealso cref="DragLint.Plugin.Diagnose.DiagRelatedTools.AddTool"/>
/// <seealso cref="DragLint.Plugin.Diagnose.Line"/>
/// <seealso cref="DragLint.Plugin.Updates.FileVersionOf"/>
/// <seealso cref="DragLint.Plugin.Updates.FindKnownPackagePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DiagRelatedTools: TDiagLines;

/// <summary>LSP state, engine exe presence, and whether every resolved DB
/// exists on disk.</summary>
/// <returns>Rows for the Connections group; dsBad on anything not usable.</returns>
/// <remarks>
/// Never starts an LSP server -- reads the existing client only, via
/// CurrentLspClient. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.BuildDiagnoseReport (DragLint.Plugin.Diagnose.pas)</para>
/// <para>Calls: DragLint.Plugin.DbResolver.ResolveActiveIndexDbs, DragLint.Plugin.Diagnose.Add, DragLint.Plugin.Diagnose.Line, DragLint.Plugin.Editor.CurrentLspClient, DragLint.Plugin.ExeResolver.ResolveEngine, DragLint.Plugin.LspClient.DebugLog, DragLint.Plugin.LspClient.TDragLintLspClient.IsAlive, DragLint.Plugin.Settings.LoadSettings, FileExists, Format, FormatDateTime</para>
/// <para>Returns: nil</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 68 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DragLint.Plugin.DbResolver.ResolveActiveIndexDbs"/>
/// <seealso cref="DragLint.Plugin.Diagnose.Add"/>
/// <seealso cref="DragLint.Plugin.Diagnose.Line"/>
/// <seealso cref="DragLint.Plugin.Editor.CurrentLspClient"/>
/// <seealso cref="DragLint.Plugin.ExeResolver.ResolveEngine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DiagConnections: TDiagLines;

/// <summary>Free system RAM, this process's private bytes, and handle count.</summary>
/// <returns>Rows for the Process group.</returns>
/// <remarks>
/// The IDE is a 32-bit process, so its ~4 GB address space and handle
/// count are real operating limits, not trivia. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.BuildDiagnoseReport (DragLint.Plugin.Diagnose.pas)</para>
/// <para>Calls: DragLint.Plugin.Diagnose.Add, DragLint.Plugin.Diagnose.FormatBytes, DragLint.Plugin.Diagnose.GetProcessHandleCount, DragLint.Plugin.Diagnose.GetProcessMemoryInfo, DragLint.Plugin.Diagnose.Line, FillChar, Format, GlobalMemoryStatusEx, Int64, IntToStr</para>
/// <para>Returns: nil</para>
/// <seealso cref="DragLint.Plugin.Diagnose.Add"/>
/// <seealso cref="DragLint.Plugin.Diagnose.FormatBytes"/>
/// <seealso cref="DragLint.Plugin.Diagnose.GetProcessHandleCount"/>
/// <seealso cref="DragLint.Plugin.Diagnose.GetProcessMemoryInfo"/>
/// <seealso cref="DragLint.Plugin.Diagnose.Line"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DiagProcess: TDiagLines;

/// <summary>Which index files are actually in use: the library index (with the
/// rule that chose it) and every DB resolved for the active editor.</summary>
/// <returns>Rows for the Indexes group.</returns>
/// <remarks>
/// File-system facts only -- see this unit's PERFORMANCE CONTRACT.
/// Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.BuildDiagnoseReport (DragLint.Plugin.Diagnose.pas)</para>
/// <para>Calls: DragLint.Plugin.DbResolver.GetActivePlatformForLibrary, DragLint.Plugin.DbResolver.GetActiveProjectFilePath, DragLint.Plugin.DbResolver.GetPlatformAwareLibraryDbPathEx, DragLint.Plugin.DbResolver.ResolveActiveIndexDbs, DragLint.Plugin.Diagnose.Add, DragLint.Plugin.Diagnose.DescribeIndexFile, DragLint.Plugin.Diagnose.IndexRowDbs, DragLint.Plugin.Diagnose.IndexVerdicts, DragLint.Plugin.Diagnose.Line, DragLint.Plugin.Diagnose.VerdictLine, DragLint.Plugin.LspClient.DebugLog, DragLint.Plugin.Settings.LoadSettings, LowerCase, Pos, SameText</para>
/// <para>Returns: nil</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DragLint.Plugin.DbResolver.GetActivePlatformForLibrary"/>
/// <seealso cref="DragLint.Plugin.DbResolver.GetActiveProjectFilePath"/>
/// <seealso cref="DragLint.Plugin.DbResolver.GetPlatformAwareLibraryDbPathEx"/>
/// <seealso cref="DragLint.Plugin.DbResolver.ResolveActiveIndexDbs"/>
/// <seealso cref="DragLint.Plugin.Diagnose.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DiagIndexes: TDiagLines;

/// <summary>Settings that commonly misconfigure the plugin without any visible
/// symptom, checked against what the current layout actually requires.</summary>
/// <returns>Rows for the Configuration group.</returns>
/// <remarks>
/// Added because two live misconfigurations on the author's own box --
/// a bare-name ExePath and a pre-_D-RAG DbPathTemplate -- were both invisible
/// and both changed which index answered. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Diagnose.BuildDiagnoseReport (DragLint.Plugin.Diagnose.pas)</para>
/// <para>Calls: DragLint.Plugin.DbResolver.ManifestPathBesideEngine, DragLint.Plugin.Diagnose.Add, DragLint.Plugin.Diagnose.BoolLabel, DragLint.Plugin.Diagnose.Line, DragLint.Plugin.Diagnose.SevOf, DragLint.Plugin.Settings.LoadSettings, ExtractFilePath, FileExists, Format, Pos</para>
/// <para>Returns: nil</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 88 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DragLint.Plugin.DbResolver.ManifestPathBesideEngine"/>
/// <seealso cref="DragLint.Plugin.Diagnose.Add"/>
/// <seealso cref="DragLint.Plugin.Diagnose.BoolLabel"/>
/// <seealso cref="DragLint.Plugin.Diagnose.Line"/>
/// <seealso cref="DragLint.Plugin.Diagnose.SevOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DiagConfiguration: TDiagLines;

/// <summary>The full copyable "Diagnose current state" report.</summary>
/// <param name="ALogTailLines">How many trailing plugin-log lines to append.</param>
/// <returns>A plain-text report intended to be pasted into an issue.</returns>
/// <remarks>
/// Composes every DiagX group plus the log tail. Call from
/// RefreshEngineInfo's ADone. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.DoCopyReport (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.DoDiagnose (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Calls: DragLint.Plugin.Diagnose.AppendGroup, DragLint.Plugin.Diagnose.DiagConfiguration, DragLint.Plugin.Diagnose.DiagConnections, DragLint.Plugin.Diagnose.DiagIndexes, DragLint.Plugin.Diagnose.DiagProcess, DragLint.Plugin.Diagnose.DiagVersions, DragLint.Plugin.Diagnose.TailOfPluginLog, DragLint.Plugin.LspClient.GetPluginLogPath, Format, FormatDateTime, StringOfChar</para>
/// <para>Returns: Sb.ToString</para>
/// <seealso cref="DragLint.Plugin.Diagnose.AppendGroup"/>
/// <seealso cref="DragLint.Plugin.Diagnose.DiagConfiguration"/>
/// <seealso cref="DragLint.Plugin.Diagnose.DiagConnections"/>
/// <seealso cref="DragLint.Plugin.Diagnose.DiagIndexes"/>
/// <seealso cref="DragLint.Plugin.Diagnose.DiagProcess"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildDiagnoseReport(ALogTailLines: Integer = 40): string;

/// <summary>True when any row in ALines is dsBad.</summary>
/// <param name="ALines"><!-- drag-lint:auto type -->const TDiagLines</param>
/// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HasProblem(const ALines: TDiagLines): Boolean;

implementation

uses
  System.Classes
  , System.IOUtils
  , System.JSON
  , System.Generics.Collections
  , Winapi.Windows
  , ToolsAPI
  , DragLint.Plugin.Updates
  , DragLint.Plugin.Editor
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.LspClient
  , DragLint.Plugin.Settings
  , DragLint.Plugin.DbResolver
  ;

type
  { Declared locally rather than taken from Winapi.PsAPI: the extended
    (_EX) counters are not consistently exposed across Delphi versions, and this
    unit must not fail to compile over a diagnostic nicety. }
  TDLProcessMemoryCounters = record
    cb                        : DWORD ;
    PageFaultCount            : DWORD ;
    PeakWorkingSetSize        : SIZE_T;
    WorkingSetSize            : SIZE_T;
    QuotaPeakPagedPoolUsage   : SIZE_T;
    QuotaPagedPoolUsage       : SIZE_T;
    QuotaPeakNonPagedPoolUsage: SIZE_T;
    QuotaNonPagedPoolUsage    : SIZE_T;
    PagefileUsage             : SIZE_T;
    PeakPagefileUsage         : SIZE_T;
  end;

function GetProcessMemoryInfo(AProcess: THandle; var ACounters: TDLProcessMemoryCounters;
  ACb: DWORD): BOOL; stdcall; external 'psapi.dll' name 'GetProcessMemoryInfo';
function GetProcessHandleCount(AProcess: THandle;
  var APdwHandleCount: DWORD): BOOL; stdcall; external 'kernel32.dll' name 'GetProcessHandleCount';

{ ---- small helpers ---- }

function Line(const ACaption, AValue: string; ASeverity: TDiagSeverity = dsInfo;
  AFix: TDiagFix = dfNone): TDiagLine;
begin
  Result.Caption := ACaption;
  Result.Value   := AValue;
  Result.Severity:= ASeverity;
  Result.Fix     := AFix;
end;

{ ---- self-correcting configuration ---- }

function DescribeDiagFix(AFix: TDiagFix; out ACurrent, AProposed: string): Boolean;
var
  Settings: TDragLintSettings;
begin
  Result   := False;
  ACurrent := '';
  AProposed:= '';
  Settings := LoadSettings;

  case AFix of
    dfExePath:
      begin
        ACurrent := Settings.ExePath;
        { The engine we would actually run. DragLintExe already performs the
          full resolution (Win64 sibling, then beside the BPL, then PATH), so
          the proposal is not a guess -- it is the path in use right now. }
        ResolveEngine(AProposed);
        { Refuse to propose a path that is itself directory-less or absent:
          replacing one unusable value with another is not a fix. }
        if (AProposed = '') or (ExtractFilePath(AProposed) = '') then Exit;
        if not FileExists(AProposed) then Exit;
      end;
    dfDbTemplate:
      begin
        ACurrent := Settings.DbPathTemplate;
        AProposed:= DefaultSettings.DbPathTemplate;
      end;
  else
    Exit;
  end;

  Result:= not SameText(Trim(ACurrent), Trim(AProposed));
end;

function ApplyDiagFix(AFix: TDiagFix; out AError: string): Boolean;
var
  Settings: TDragLintSettings;
  Cur, Prop: string;
begin
  Result:= False;
  AError:= '';
  if not DescribeDiagFix(AFix, Cur, Prop) then
  begin
    AError:= 'nothing to change';
    Exit;
  end;
  try
    { Read-modify-write the WHOLE settings record: SaveSettings writes every
      value, so building one from scratch here would silently reset unrelated
      preferences. }
    Settings:= LoadSettings;
    case AFix of
      dfExePath   : Settings.ExePath       := Prop;
      dfDbTemplate: Settings.DbPathTemplate:= Prop;
    else
      AError:= 'unknown fix';
      Exit;
    end;
    SaveSettings(Settings);
    Result:= True;
  except
    on E: Exception do AError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure Add(var ALines: TDiagLines; const ALine: TDiagLine);
begin
  SetLength(ALines, Length(ALines) + 1);
  ALines[High(ALines)]:= ALine;
end;

function HasProblem(const ALines: TDiagLines): Boolean;
var
  L: TDiagLine;
begin
  Result:= False;
  for L in ALines do
    if L.Severity = dsBad then Exit(True);
end;

function FormatBytes(ABytes: Int64): string;
begin
  if ABytes < 0 then Exit('n/a');
  if ABytes >= Int64(1024) * 1024 * 1024 then
    Result:= Format('%.2f GB', [ABytes / (1024.0 * 1024.0 * 1024.0)])
  else if ABytes >= 1024 * 1024 then
    Result:= Format('%.1f MB', [ABytes / (1024.0 * 1024.0)])
  else
    Result:= Format('%d KB', [ABytes div 1024]);
end;

{ File size + last-write, with an age note. NEVER opens the database -- see the
  PERFORMANCE CONTRACT at the top of this unit. }
function DescribeIndexFile(const APath: string): string;
var
  Age    : TDateTime;
  Size   : Int64    ;
  Days   : Integer  ;
  Fs     : TFileStream;
begin
  if APath = '' then Exit('(none)');
  if not TFile.Exists(APath) then Exit('MISSING: ' + APath);

  Size:= -1;
  try
    Fs:= TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      Size:= Fs.Size;
    finally
      Fs.Free;
    end;
  except
    { Locked by an indexer mid-write is normal; report what we can. }
  end;

  Result:= FormatBytes(Size);
  if FileAge(APath, Age) then
  begin
    Days:= Trunc(Now - Age);
    Result:= Result + '   written ' + FormatDateTime('yyyy-mm-dd hh:nn', Age);
    if Days > 0 then Result:= Result + Format('  (%d day(s) ago)', [Days]);
  end;
end;

{ ---- Versions ---- }

type
  TEngineInfoAnswer = record
    ExitCode: Integer;
    Output  : string ;
  end;

const
  ENGINE_INFO_STALL_MS = 8000;

var
  { RefreshEngineInfo's answers by command line; main thread only. }
  GEngineInfo: TDictionary<string, TEngineInfoAnswer> = nil;

{ ONE spawn for every database. Per-db spawning would multiply the process
  cost by the number of indexes to learn facts the engine already reports
  together. }
function EngineInfoCmd(const ADbs: TArray<string>): string;
var
  Db : string;
  Exe: string;
begin
  ResolveEngine(Exe);
  Result:= '"' + Exe + '" info --json';
  for Db in ADbs do
    if Db <> '' then Result:= Result + ' --db "' + Db + '"';
end;

function PathAlreadyListed(const AList: TArray<string>; const APath: string): Boolean; forward;

{ The databases the index rows ask about, each once. DE-DUPLICATED because
  ResolveActiveIndexDbs usually ALREADY returns the library path, and a repeated --db
  makes the engine open that file twice -- 2.37 GB on this machine -- to answer a
  question it has already answered. }
function IndexRowDbs(const ADbs: TArray<string>; const ALibPath: string): TArray<string>;
var
  P: string;
begin
  Result:= nil;
  for P in ADbs do
    if (P <> '') and not PathAlreadyListed(Result, P) then Result:= Result + [P];
  if TFile.Exists(ALibPath) and not PathAlreadyListed(Result, ALibPath) then
    Result:= Result + [ALibPath];
end;

procedure FetchEngineInfoStep(ASlot: TCliRunSlot; const ACmds: TArray<string>; AIndex: Integer; const ADone: TProc);
begin
  if AIndex > High(ACmds) then
  begin
    ADone();
    Exit;
  end;
  var Cmds: TArray<string>:= ACmds;
  var Done: TProc:= ADone;
  ASlot.Start(ACmds[AIndex], ENGINE_INFO_STALL_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    var
      Answer: TEngineInfoAnswer;
    begin
      Answer.ExitCode:= AExitCode;
      Answer.Output  := AOutput;
      GEngineInfo.AddOrSetValue(Cmds[AIndex], Answer);
      FetchEngineInfoStep(ASlot, Cmds, AIndex + 1, Done);
    end);
end;

procedure RefreshEngineInfo(ASlot: TCliRunSlot; const ADone: TProc);
var
  Settings: TDragLintSettings;
  LibWhy  : string;
  LibPath : string;
  Dbs     : TArray<string>;
  Bare    : string;
  Full    : string;
  Cmds    : TArray<string>;
begin
  if GEngineInfo = nil then GEngineInfo:= TDictionary<string, TEngineInfoAnswer>.Create;
  GEngineInfo.Clear;
  ASlot.Cancel;
  if EngineExeOrEmpty = '' then
  begin
    ADone();  { EngineInfoJson names the missing exe }
    Exit;
  end;
  Dbs:= nil;
  LibPath:= '';
  Settings:= LoadSettings;
  try
    LibPath:= GetPlatformAwareLibraryDbPathEx(Settings, LibWhy);
    Dbs    := ResolveActiveIndexDbs(Settings);
  except
    on E: Exception do DebugLog('diagnose: database resolution raised -- ' + E.Message); { DiagIndexes reports it on its row }
  end;
  Bare:= EngineInfoCmd(nil);
  Full:= EngineInfoCmd(IndexRowDbs(Dbs, LibPath));
  Cmds:= [Bare];
  if Bare <> Full then Cmds:= Cmds + [Full];
  FetchEngineInfoStep(ASlot, Cmds, 0, ADone);
end;

function EngineInfoJson(out AJson: TJSONObject; out AError: string;
                        const ADbs: TArray<string> = nil): Boolean;
var
  Exe   : string ;
  Output: string ;
  Answer: TEngineInfoAnswer;
  OpenP : Integer;
  CloseP: Integer;
  Slice : string ;
  Val   : TJSONValue;
begin
  Result:= False;
  AJson := nil;
  AError:= '';
  ResolveEngine(Exe);
  if not FileExists(Exe) then
  begin
    AError:= 'engine exe not found at ' + Exe;
    Exit;
  end;
  if (GEngineInfo = nil) or not GEngineInfo.TryGetValue(EngineInfoCmd(ADbs), Answer) then
  begin
    AError:= 'the engine was not asked yet -- press Refresh';
    Exit;
  end;
  if Answer.ExitCode <> 0 then
  begin
    AError:= Format('info exited %d', [Answer.ExitCode]);
    Exit;
  end;
  Output:= Answer.Output;
  OpenP := Pos('{', Output);
  CloseP:= LastDelimiter('}', Output);
  if (OpenP = 0) or (CloseP <= OpenP) then
  begin
    AError:= 'unparseable info output';
    Exit;
  end;
  Slice:= Copy(Output, OpenP, CloseP - OpenP + 1);
  Val:= nil;
  try
    Val:= TJSONObject.ParseJSONValue(Slice);
  except
    on E: Exception do begin Val:= nil; DebugLog('diagnose: info JSON parse failed -- ' + E.Message); end;
  end;
  if not (Val is TJSONObject) then
  begin
    Val.Free;
    AError:= 'info output was not a JSON object';
    Exit;
  end;
  AJson := TJSONObject(Val);
  Result:= True;
end;

{ The sibling tools ship from the same author and the same GitHub account, and
  the plugin already drives YADF (the Format commands), so "which YADF am I
  actually running" is a question this window is the natural place to answer.

  RESOLVED FROM THE IDE'S OWN Known Packages, not from a guessed build folder:
  C:\Projects\YADF\Win32\Debug\EXE is where it happens to live today, and a
  hard-coded path would keep reporting that build long after the IDE started
  loading a different one -- the failure being reported would then be invisible
  precisely when it mattered. }
function DiagRelatedTools: TDiagLines;
var
  Bpl, Exe, Ver, BplVer: string;

  procedure AddTool(const ACaption, APath: string; const AExpectVer: string);
  var
    V: string;
  begin
    if (APath = '') or not FileExists(APath) then
    begin
      { Not installed is NORMAL for a sibling tool, so it is dsInfo, not a
        warning. A window that cries wolf about optional components trains the
        reader to skim the ones that matter. }
      Add(Result, Line(ACaption, 'not installed', dsInfo));
      Exit;
    end;
    V:= FileVersionOf(APath);
    if V = '' then
      Add(Result, Line(ACaption, '(no version resource)   ' + APath, dsWarn))
    else if (AExpectVer <> '') and (V <> AExpectVer) then
      Add(Result, Line(ACaption, V + '   ' + APath + '   (differs from the loaded YADFOT package, '
                                 + AExpectVer + ')', dsWarn))
    else
      Add(Result, Line(ACaption, V + '   ' + APath, dsOk));
  end;

begin
  Result:= nil;
  Bpl:= FindKnownPackagePath('YADFOT');
  if Bpl = '' then
  begin
    Add(Result, Line('YADFOT (IDE wizard)', 'not registered with this IDE', dsInfo));
    Exit;
  end;
  AddTool('YADFOT (IDE wizard)', Bpl, '');

  { The exes are looked for beside the BPL, then the repo's Win64\Release and
    Win64\Debug EXE folders (the IDE is 32-bit, the exes Win64-only), then PATH.
    The version is compared with the LOADED BPL's; no network call is made here
    (the About dialog's update check compares with the latest GitHub release). }
  BplVer:= FileVersionOf(Bpl);
  Exe   := FindYadfTool(Bpl, 'YADF.exe');
  AddTool('YADF', Exe, BplVer);
  AddTool('YADFSetup', FindYadfTool(Bpl, 'YADFSetup.exe'), BplVer);

  Ver:= FileVersionOf(Exe);
  if Ver <> '' then
    Add(Result, Line('YADF releases', 'github.com/Alexl-git/YADF', dsInfo));
end;
function DiagVersions: TDiagLines;
var
  ModName : string;
  Age     : TDateTime;
  Info    : TJSONObject;
  Err     : string;
  TsObj   : TJSONObject;
  GraphExe: string;
begin
  Result:= nil;

  ModName:= GetModuleName(HInstance);
  if (ModName <> '') and FileAge(ModName, Age) then
    Add(Result, Line('Plugin (BPL)', PLUGIN_VERSION + '   built ' +
      FormatDateTime('yyyy-mm-dd hh:nn:ss', Age), dsOk))
  else
    Add(Result, Line('Plugin (BPL)', PLUGIN_VERSION + '   (build time unknown)', dsWarn));
  Add(Result, Line('BPL path', ModName));

  Info:= nil;
  if EngineInfoJson(Info, Err) then
  try
    Add(Result, Line('Engine', Info.GetValue<string>('version', '?') + '   built ' +
      Info.GetValue<string>('build_date', '?') + '   (' +
      Info.GetValue<string>('platform', '?') + ')', dsOk));
    Add(Result, Line('Engine exe', Info.GetValue<string>('exe_path', EngineExeOrEmpty)));
    TsObj:= nil;
    if Info.TryGetValue<TJSONObject>('tree_sitter', TsObj) and (TsObj <> nil) then
      Add(Result, Line('tree-sitter', 'delphi13 ' + TsObj.GetValue<string>('delphi13', '?') +
        ' / dfm ' + TsObj.GetValue<string>('dfm', '?')));
  finally
    Info.Free;
  end
  else
    Add(Result, Line('Engine', 'UNAVAILABLE -- ' + Err, dsBad));

  GraphExe:= ExtractFilePath(GetModuleName(HInstance)) + 'drag_lint_graph.exe';
  if FileExists(GraphExe) then
  begin
    if FileAge(GraphExe, Age) then
      Add(Result, Line('Graph viewer', 'present, built ' + FormatDateTime('yyyy-mm-dd', Age), dsOk))
    else
      Add(Result, Line('Graph viewer', 'present', dsOk));
  end
  else
    Add(Result, Line('Graph viewer', 'not deployed beside the BPL (Graph window will not open)', dsWarn));
end;

{ ---- Connections ---- }

function DiagConnections: TDiagLines;
var
  Client : TDragLintLspClient;
  Exe    : string            ;
  Dbs    : TArray<string>    ;
  P      : string            ;
  Missing: Integer           ;
  DbsErr : string            ;
begin
  Result:= nil;

  { Deliberately CurrentLspClient, not EnsureLspClient: a status screen must
    observe, never spawn. }
  Client:= CurrentLspClient;
  if Client = nil then
    Add(Result, Line('LSP server', 'not started yet (starts on first hover / completion)', dsInfo))
  else
  begin
    case Client.State of
      dlsConnected:
        if Client.IsAlive then
          Add(Result, Line('LSP server', Format('connected   pid %d   since %s',
            [Client.ProcessId, FormatDateTime('hh:nn:ss', Client.StartedAt)]), dsOk))
        else
          Add(Result, Line('LSP server', 'handshake succeeded but the process has EXITED', dsBad));
      dlsStarting:
        Add(Result, Line('LSP server', 'starting (handshake outstanding)', dsWarn));
      dlsFailed:
        Add(Result, Line('LSP server', 'DOWN -- ' + Client.LastError, dsBad));
    else
      Add(Result, Line('LSP server', 'not started', dsInfo));
    end;
  end;

  ResolveEngine(Exe);
  if FileExists(Exe) then Add(Result, Line('Engine exe', Exe, dsOk))
  else Add(Result, Line('Engine exe', 'NOT FOUND at ' + Exe, dsBad));

  Dbs   := nil;
  DbsErr:= '';
  { Keep the REASON. An earlier version swallowed it and reported only "NONE",
    which is the same fail-open shape this whole window exists to expose: a
    resolver that raised and one that legitimately found nothing looked
    identical, in the one place whose job is to tell them apart. }
  try
    Dbs:= ResolveActiveIndexDbs(LoadSettings);
  except
    on E: Exception do
    begin
      DbsErr:= E.ClassName + ': ' + E.Message;
      DebugLog('diagnose: ResolveActiveIndexDbs raised -- ' + DbsErr);
    end;
  end;
  if DbsErr <> '' then
    Add(Result, Line('Resolved indexes', 'resolution FAILED -- ' + DbsErr, dsBad))
  else if Length(Dbs) = 0 then
    Add(Result, Line('Resolved indexes', 'NONE -- symbol features cannot answer', dsBad))
  else
  begin
    Missing:= 0;
    for P in Dbs do
      if not TFile.Exists(P) then Inc(Missing);
    if Missing = 0 then
      Add(Result, Line('Resolved indexes', Format('%d, all present', [Length(Dbs)]), dsOk))
    else
      Add(Result, Line('Resolved indexes', Format('%d resolved, %d MISSING on disk',
        [Length(Dbs), Missing]), dsBad));
  end;
end;

{ ---- Process ---- }

function DiagProcess: TDiagLines;
var
  MemStat : TMemoryStatusEx        ;
  Counters: TDLProcessMemoryCounters;
  Handles : DWORD                  ;
  Sev     : TDiagSeverity          ;
begin
  Result:= nil;

  FillChar(MemStat, SizeOf(MemStat), 0);
  MemStat.dwLength:= SizeOf(MemStat);
  if GlobalMemoryStatusEx(MemStat) then
  begin
    if MemStat.dwMemoryLoad >= 90 then Sev:= dsWarn else Sev:= dsOk;
    Add(Result, Line('System RAM', Format('%s free of %s  (%d%% in use)',
      [FormatBytes(Int64(MemStat.ullAvailPhys)), FormatBytes(Int64(MemStat.ullTotalPhys)),
       MemStat.dwMemoryLoad]), Sev));
  end
  else
    Add(Result, Line('System RAM', 'unavailable', dsWarn));

  FillChar(Counters, SizeOf(Counters), 0);
  Counters.cb:= SizeOf(Counters);
  if GetProcessMemoryInfo(GetCurrentProcess, Counters, SizeOf(Counters)) then
  begin
    { The IDE is 32-bit: ~2 GB of user address space by default, ~3-4 GB when
      large-address-aware. Past roughly 1.5 GB private bytes it starts failing in
      ways that look like unrelated bugs, so this is a real health number. }
    if Counters.PagefileUsage > Int64(1500) * 1024 * 1024 then Sev:= dsBad
    else if Counters.PagefileUsage > Int64(1200) * 1024 * 1024 then Sev:= dsWarn
    else Sev:= dsOk;
    Add(Result, Line('IDE private bytes', FormatBytes(Int64(Counters.PagefileUsage)), Sev));
    Add(Result, Line('IDE working set', FormatBytes(Int64(Counters.WorkingSetSize))));
  end
  else
    Add(Result, Line('IDE memory', 'unavailable', dsWarn));

  Handles:= 0;
  if GetProcessHandleCount(GetCurrentProcess, Handles) then
  begin
    if Handles > 20000 then Sev:= dsWarn else Sev:= dsOk;
    Add(Result, Line('IDE handles', IntToStr(Handles), Sev));
  end
  else
    Add(Result, Line('IDE handles', 'unavailable', dsWarn));
end;

{ ---- Indexes ---- }

{ A switch's label and its severity. Kept together so an "off" switch always
  reads as off in BOTH the text and the marker -- a row that says OFF while
  showing [ok] is the kind of mixed signal this screen exists to remove. }
function BoolLabel(AOn: Boolean; const AOnText, AOffText: string): string;
begin
  if AOn then Result:= AOnText else Result:= AOffText;
end;

function SevOf(AOn: Boolean): TDiagSeverity;
begin
  if AOn then Result:= dsOk else Result:= dsWarn;
end;

{ Case-insensitive membership, because these are Windows paths. Deliberately NOT
  TArray.BinarySearch or the Glob unit's MatchesAny: the first needs a sorted
  array and the second matches GLOB PATTERNS, which would treat a path
  containing [ ] or * as a wildcard rather than a name. }
function PathAlreadyListed(const AList: TArray<string>; const APath: string): Boolean;
var
  S: string;
begin
  Result:= False;
  for S in AList do
    if SameText(S, APath) then Exit(True);
end;

{ THE FRESHNESS LOOKUP. Returns `path (lowercased) = verdict` pairs, so a caller
  can ask about one index without knowing the order the engine reported them in.
  Empty on any failure -- an unanswered question must render as "unknown", never
  as "current", which is the whole defect this was added to fix: a stamp
  claiming freshness it never earned is self-concealing once written. }
function IndexVerdicts(const ADbs: TArray<string>): TStringList;
var
  Info   : TJSONObject;
  Err    : string     ;
  Arr    : TJSONArray ;
  V      : TJSONValue ;
  Obj    : TJSONObject;
  I      : Integer    ;
  P, Verd: string     ;
begin
  Result:= TStringList.Create;
  Result.CaseSensitive:= False;
  if Length(ADbs) = 0 then Exit;
  Info:= nil;
  if not EngineInfoJson(Info, Err, ADbs) then
  begin
    DebugLog('diagnose: index freshness unavailable -- ' + Err);
    Exit;
  end;
  try
    if not (Info.GetValue('indexes') is TJSONArray) then Exit;
    Arr:= TJSONArray(Info.GetValue('indexes'));
    for I:= 0 to Arr.Count - 1 do
    begin
      V:= Arr.Items[I];
      if not (V is TJSONObject) then Continue;
      Obj := TJSONObject(V);
      P   := '';
      Verd:= '';
      if Obj.GetValue('path')    <> nil then P   := Obj.GetValue('path')   .Value;
      if Obj.GetValue('verdict') <> nil then Verd:= Obj.GetValue('verdict').Value;
      if (P <> '') and (Verd <> '') then Result.Values[LowerCase(P)]:= Verd;
    end;
  finally
    Info.Free;
  end;
end;

{ A verdict's severity. `current` is the only healthy answer; the two owed
  states are deliberately NOT collapsed, because reparse-owed costs hours and
  resolve-owed costs minutes, and treating the cheap one as the expensive one is
  how a re-resolve gets deferred indefinitely. }
function VerdictLine(const AVerdict: string): TDiagLine;
begin
  if AVerdict = '' then
    Result:= Line('  freshness', 'UNKNOWN -- the engine did not answer', dsWarn)
  else if SameText(AVerdict, 'current') then
    Result:= Line('  freshness', 'current', dsOk)
  { 2.6: the last index run was stopped, crashed or was killed }
  else if SameText(AVerdict, 'incomplete') then
    Result:= Line('  freshness', AVerdict + ' -- the last index run did not finish; answers are SHORT -- index the project again', dsBad)
  else if SameText(AVerdict, 'resolve-owed') then
    Result:= Line('  freshness', AVerdict + ' -- re-resolve needed (minutes)', dsWarn)
  else if SameText(AVerdict, 'reparse-owed') then
    Result:= Line('  freshness', AVerdict + ' -- FULL REPARSE needed (hours); answers are STALE', dsBad)
  { index-newer (C2): a NEWER engine built or resolved this index. Not owed
    anything -- reads are fine -- but an index run with this engine is refused
    (a writer never downgrades), so the remedy is a newer engine, and advising
    a re-index here would name a command that fails. It used to fall through to
    the bare catch-all below and show as an unexplained warning. }
  else if SameText(AVerdict, 'index-newer') then
    Result:= Line('  freshness', AVerdict + ' -- built by a NEWER engine; reads are fine, ' +
      're-indexing with this one is refused -- deploy the newer engine', dsWarn)
  else
    Result:= Line('  freshness', AVerdict, dsWarn);
end;

function DiagIndexes: TDiagLines;
var
  Settings: TDragLintSettings;
  LibPath : string           ;
  LibWhy  : string           ;
  Plat    : string           ;
  Verdicts: TStringList      ;
  AllDbs  : TArray<string>   ;
  Proj    : string           ;
  Dbs     : TArray<string>   ;
  P       : string           ;
  Sev     : TDiagSeverity    ;
begin
  Result:= nil;
  Settings:= LoadSettings;

  Plat:= GetActivePlatformForLibrary;
  if Plat = '' then Plat:= '(no active project)';
  Proj:= GetActiveProjectFilePath;
  if Proj = '' then Proj:= '(none open)';
  Add(Result, Line('Active project', Proj));
  Add(Result, Line('Active platform', Plat));

  { THE most valuable line on this screen. When the manifest rule fires the
    answer is trustworthy; when it does not, we are on a fallback and the index
    may be from any era -- which is exactly the condition that went unnoticed
    for months. Say which one it is, in words, every time. }
  LibWhy := '';
  LibPath:= '';
try
    LibPath:= GetPlatformAwareLibraryDbPathEx(Settings, LibWhy);
  except
    on E: Exception do
    begin
      LibWhy:= 'resolution RAISED -- ' + E.ClassName + ': ' + E.Message;
      DebugLog('diagnose: library resolution raised -- ' + LibWhy);
    end;
  end;

  if not TFile.Exists(LibPath) then Sev:= dsBad
  else if Pos('manifest ', LibWhy) = 1 then Sev:= dsOk
  else Sev:= dsBad; { a fallback IS the defect, not a lesser mode }

Dbs:= nil;
  try
    Dbs:= ResolveActiveIndexDbs(Settings);
  except
    on E: Exception do
    begin
      Add(Result, Line('Index', 'resolution FAILED -- ' + E.ClassName + ': ' + E.Message, dsBad));
      DebugLog('diagnose: ResolveActiveIndexDbs raised (indexes) -- ' + E.Message);
    end;
  end;

  { Asked ONCE, for the library index and every project index together, before
    any row is emitted -- see the freshness amendment in the unit header. }
  AllDbs:= IndexRowDbs(Dbs, LibPath);
  Verdicts:= IndexVerdicts(AllDbs);
  try
    Add(Result, Line('Library index', LibPath, Sev));
    Add(Result, Line('  size / written', DescribeIndexFile(LibPath), Sev));
    if TFile.Exists(LibPath) then
      Add(Result, VerdictLine(Verdicts.Values[LowerCase(LibPath)]));
    if Sev = dsOk then
      Add(Result, Line('  chosen by', LibWhy, dsOk))
    else
      Add(Result, Line('  chosen by', 'FALLBACK -- ' + LibWhy, dsBad));

    for P in Dbs do
    begin
      if SameText(P, LibPath) then Continue; { already reported above }
      Add(Result, Line('Index', P, dsOk));
      Add(Result, Line('  size / written', DescribeIndexFile(P)));
      Add(Result, VerdictLine(Verdicts.Values[LowerCase(P)]));
    end;
  finally
    Verdicts.Free;
  end;
  if Length(Dbs) = 0 then
    Add(Result, Line('Index', 'no project index resolved for the active file', dsBad));
end;

{ ---- Configuration ---- }

function DiagConfiguration: TDiagLines;
var
  Settings: TDragLintSettings;
  Sev     : TDiagSeverity    ;
begin
  Result  := nil;
  Settings:= LoadSettings;

  { A bare exe name is the specific misconfiguration that broke library
    resolution: ExtractFilePath('drag-lint.exe') is '', so anything derived from
    the engine DIRECTORY silently resolved relative to the IDE's working
    directory. It still "works" for spawning, because PATH lookup covers that --
    which is why it survived so long. }
  if Settings.ExePath = '' then
    Add(Result, Line('Settings.ExePath', '(empty) -- engine directory unknown', dsWarn, dfExePath))
  else if ExtractFilePath(Settings.ExePath) = '' then
    Add(Result, Line('Settings.ExePath', Settings.ExePath +
      '   BARE NAME -- no directory, so manifest lookups beside the engine cannot resolve', dsWarn, dfExePath))
  else if FileExists(Settings.ExePath) then
    Add(Result, Line('Settings.ExePath', Settings.ExePath, dsOk))
  else
    Add(Result, Line('Settings.ExePath', Settings.ExePath + '   (does not exist)', dsBad, dfExePath));

  { The current layout is <projdir>\_D-RAG\<projname>.sqlite. A template without
    <projname> predates that move and resolves to a file that no longer exists,
    so project-DB resolution quietly falls through to the manifest or the
    ancestor walk. }
  if Pos('<projname>', Settings.DbPathTemplate) = 0 then Sev:= dsWarn else Sev:= dsOk;
  if Sev = dsWarn then
  begin
    Add(Result, Line('DB path template', Settings.DbPathTemplate, Sev, dfDbTemplate));
    Add(Result, Line('  note',
      'pre-_D-RAG template: has no <projname>, so it cannot name a per-project index', dsWarn));
  end
  else
    Add(Result, Line('DB path template', Settings.DbPathTemplate, Sev));

  { WHICH SEVERITIES ACTUALLY REACH THE GUTTER.

    Added 2026-09-01 after the owner reported "I still don't see icons in the
    gutter" and pasted a finding list to prove there were findings. There were.
    ShowInfoInline was 0 in his registry, info was 10 of the 12 rows he pasted,
    and the remaining two sat at lines 2028/2055 of a 2,500-line unit -- so the
    top of the file was legitimately, invisibly empty.

    A saved 0 SHADOWS the shipped default, which is True, so nobody is fixed by
    the default having been improved -- the same trap the DbPathTemplate
    migration above documents. It is NOT auto-migrated here: a dead path
    template can be recognised as dead, but a boolean cannot be told apart from
    a deliberate choice, and silently re-enabling a switch the user turned off
    is worse than leaving it off.

    So it is REPORTED instead. The failure mode is that an empty gutter and a
    filtered gutter look identical, which makes "no marks" unfalsifiable from
    the screen alone. }
  Add(Result, Line('Inline markers',
    BoolLabel(Settings.EnableInlineMarkers, 'on', 'OFF -- NO gutter marks are drawn at all'),
    SevOf(Settings.EnableInlineMarkers)));
  if Settings.EnableInlineMarkers then
  begin
    Add(Result, Line('  severities drawn',
      Format('errors %s, warnings %s, hints %s, info %s',
             [BoolLabel(Settings.ShowErrorsInline,   'on', 'OFF'),
              BoolLabel(Settings.ShowWarningsInline, 'on', 'OFF'),
              BoolLabel(Settings.ShowHintsInline,    'on', 'OFF'),
              BoolLabel(Settings.ShowInfoInline,     'on', 'OFF')]),
      SevOf(Settings.ShowErrorsInline and Settings.ShowWarningsInline
            and Settings.ShowHintsInline and Settings.ShowInfoInline)));
    if not Settings.ShowInfoInline then
      Add(Result, Line('  note',
        'info is OFF and info is the LARGEST severity class (~83% of findings) -- '
        + 'a file can report many findings and still show an empty gutter. '
        + 'drag-lint Options > Show info inline.', dsWarn));
  end;

  if Settings.IncludeLibraryDb then
    Add(Result, Line('Include library DB', 'yes', dsOk))
  else
    Add(Result, Line('Include library DB',
      'NO -- RTL/VCL symbols will not resolve; used-unit checks will over-report', dsWarn));

  { The manifest beside the BPL is what makes library resolution work at all
    once ExePath is a bare name -- so its presence is load-bearing, not trivia. }
  if TFile.Exists(ManifestPathBesideEngine) then
    Add(Result, Line('Manifest (beside BPL)', ManifestPathBesideEngine, dsOk))
  else
    Add(Result, Line('Manifest (beside BPL)',
      'MISSING at ' + ManifestPathBesideEngine + ' -- library index cannot be resolved from the manifest', dsBad));
end;

{ ---- the full report ---- }

function SeverityMark(ASeverity: TDiagSeverity): string;
begin
  case ASeverity of
    dsOk  : Result:= '[ ok ] ';
    dsWarn: Result:= '[warn] ';
    dsBad : Result:= '[BAD ] ';
  else
    Result:= '       ';
  end;
end;

procedure AppendGroup(ASb: TStringBuilder; const ATitle: string; const ALines: TDiagLines);
var
  L: TDiagLine;
begin
  ASb.AppendLine(ATitle);
  ASb.AppendLine(StringOfChar('-', Length(ATitle)));
  for L in ALines do
    ASb.AppendLine(Format('%s%-24s %s', [SeverityMark(L.Severity), L.Caption, L.Value]));
  ASb.AppendLine('');
end;

function TailOfPluginLog(ACount: Integer): string;
var
  Path : string       ;
  Lines: TStringList  ;
  I    : Integer      ;
  Sb   : TStringBuilder;
begin
  Result:= '';
  Path  := GetPluginLogPath;
  if not TFile.Exists(Path) then Exit('(no plugin log at ' + Path + ')');
  Lines:= TStringList.Create;
  try
    try
      { Share-deny-none: the log is appended to concurrently by design. }
      var Fs: TFileStream:= TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
      try
        Lines.LoadFromStream(Fs);
      finally
        Fs.Free;
      end;
    except
      on E: Exception do Exit('(plugin log unreadable: ' + E.Message + ')');
    end;
    Sb:= TStringBuilder.Create;
    try
      I:= Lines.Count - ACount;
      if I < 0 then I:= 0;
      while I < Lines.Count do
      begin
        Sb.AppendLine(Lines[I]);
        Inc(I);
      end;
      Result:= Sb.ToString;
    finally
      Sb.Free;
    end;
  finally
    Lines.Free;
  end;
end;

function BuildDiagnoseReport(ALogTailLines: Integer = 40): string;
var
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    Sb.AppendLine('drag-lint -- diagnose current state');
    Sb.AppendLine('generated ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));
    Sb.AppendLine('');

    AppendGroup(Sb, 'Versions'     , DiagVersions     );
    AppendGroup(Sb, 'Connections'  , DiagConnections  );
    AppendGroup(Sb, 'Indexes'      , DiagIndexes      );
    AppendGroup(Sb, 'Configuration', DiagConfiguration);
    AppendGroup(Sb, 'Process'      , DiagProcess      );

    Sb.AppendLine(Format('Plugin log (last %d lines) -- %s', [ALogTailLines, GetPluginLogPath]));
    Sb.AppendLine(StringOfChar('-', 60));
    Sb.AppendLine(TailOfPluginLog(ALogTailLines));

    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

initialization

finalization
  FreeAndNil(GEngineInfo);

end.
