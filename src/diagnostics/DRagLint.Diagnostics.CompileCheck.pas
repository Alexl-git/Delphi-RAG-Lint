unit DRagLint.Diagnostics.CompileCheck;

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.RegularExpressions
  , System.Generics.Collections
  , System.DateUtils
  , System.Win.Registry
  , Winapi.Windows
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Outcome of one compile run: the parsed findings, the compiler
  /// process exit code (0 = clean), and the raw merged stdout/stderr text (kept
  /// for diagnostics and fallback parsing).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.Diagnostics.CompileCheck.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoCompileCheck (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.Support.CompileUnitInContext (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoCheckUnit (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.DoGhostCheck (DRagLint.CLI.UsesVerbs.pas), [drag-lint]DRagLint.CLI.UsesVerbs.DoUsesFix.TryEdit (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.CLI.UsesVerbs.ErrorSignatures (DRagLint.CLI.UsesVerbs.pas) ?, [drag-lint]DRagLint.Diagnostics.CompileCheck.TCompileChecker.Run (DRagLint.Diagnostics.CompileCheck.pas), [drag-lint]DRagLint.Diagnostics.CompileCheck.TCompileChecker.RunCommand (DRagLint.Diagnostics.CompileCheck.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.Diagnostics.CompileCheck</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCompileCheckResult = record
    Findings  : TArray<TCompilerFinding>;
    ExitCode  : Integer                 ;
    StdoutText: string                  ;
  end;

  /// <summary>Compiles a Delphi target out-of-process and turns the compiler's
  /// textual output into structured findings.</summary>
  /// <remarks>
  /// Stateless and thin (class methods only): spawn -> capture -> parse.
  /// Used by the CLI compile-check / check-unit / ghost-check commands and the
  /// IDE plugin's live + ghost compile. Not thread-safe (shares no instance
  /// state, but each call spawns a process and reads its pipe synchronously).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoCompileCheck (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.Support.CompileUnitInContext (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.UsesVerbs.DoGhostCheck (DRagLint.CLI.UsesVerbs.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), [drag-lint]DRagLint.Refactor.CompileGate.DccMessages (DRagLint.Refactor.CompileGate.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Refactor.CompileGate</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCompileChecker = class
    public
      /// <summary>Compiles ATarget and returns the parsed compiler findings.</summary>
      /// <param name="ATarget">A .dproj (compiled via msbuild) or a .pas/.dpr/.dpk (via dcc64).</param>
      /// <param name="AFullBuild">When True, forces a full rebuild (msbuild /t:Build;
      /// dcc64 with -B) instead of the default incremental compile, so DCC re-emits
      /// hints/warnings for already-up-to-date units too. Defaults to False.</param>
      /// <param name="AMsbuildPath">Optional explicit msbuild path; '' uses PATH.</param>
      /// <param name="ARsvarsPath">Optional explicit rsvars.bat; '' uses the default.</param>
      /// <param name="ATargetPlatform">Optional target platform ('Win32' or 'Win64'); when given,
      /// drives msbuild /p:Platform=&lt;p> and resolves the IDE global Library Path for that
      /// platform (registry Search Path + macro expansion), minimized (compiled-DCU dirs,
      /// dedup, existence-filter) to avoid cmdline overflow, and injected via DCC_UnitSearchPath
      /// env var. Empty string means use the .dproj default (typically Win64).</param>
      /// <returns>Findings, raw stdout, and the compiler exit code.</returns>
      /// <exception cref="Exception"><!-- drag-lint:auto exc -->via DRagLint.Diagnostics.CompileCheck.TCompileChecker.SpawnAndCapture: CreatePipe failed; via DRagLint.Diagnostics.CompileCheck.TCompileChecker.SpawnAndCapture: CreateProcessW failed: %d</exception>
      /// <remarks>
      /// By default runs an INCREMENTAL compile (msbuild /t:Make; dcc64
      /// without -B): only changed units and their dependents are recompiled, so it
      /// is fast on large projects. Units that fail to compile lack a valid DCU and
      /// are always re-checked, so current errors are never skipped. Pass
      /// AFullBuild=True to force msbuild /t:Build (or dcc64 -B), recompiling every
      /// unit so findings are reported even for units DCC would otherwise skip as
      /// already up to date. Not thread-safe.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoCompileCheck (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.CLI.UsesVerbs.DoGhostCheck (DRagLint.CLI.UsesVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.StudioEnv.TStudioEnv.CompilerCommand, DRagLint.Core.StudioEnv.TStudioEnv.PreferCompiler64, DRagLint.Core.StudioEnv.TStudioEnv.RsvarsBat, DRagLint.Diagnostics.CompileCheck.TCompileChecker.ExposeUnparsedFailure, DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine, DRagLint.Diagnostics.CompileCheck.TCompileChecker.ResolveIdeLibraryPath, DRagLint.Diagnostics.CompileCheck.TCompileChecker.SpawnAndCapture, PChar, SetEnvironmentVariable (+12 more)</para>
      /// <para>Returns: Default(TCompileCheckResult)</para>
      /// <para>Complexity: 17 (cyclomatic, outer body), 102 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.StudioEnv.TStudioEnv.CompilerCommand"/>
      /// <seealso cref="DRagLint.Core.StudioEnv.TStudioEnv.PreferCompiler64"/>
      /// <seealso cref="DRagLint.Core.StudioEnv.TStudioEnv.RsvarsBat"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ExposeUnparsedFailure"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Run(const ATarget: string; const AFullBuild: Boolean = False; const AMsbuildPath: string = ''; const ARsvarsPath: string = ''; const ATargetPlatform: string = ''): TCompileCheckResult;
      /// <summary>Runs an arbitrary, already-shell-wrapped compiler command line
      /// (a cmd.exe invocation that calls rsvars then dcc and merges stderr) and
      /// parses its findings.</summary>
      /// <param name="ACmd">The full command line to execute.</param>
      /// <returns>Parsed findings, raw output, and the exit code.</returns>
      /// <exception cref="Exception"><!-- drag-lint:auto exc -->via DRagLint.Diagnostics.CompileCheck.TCompileChecker.SpawnAndCapture: CreatePipe failed; via DRagLint.Diagnostics.CompileCheck.TCompileChecker.SpawnAndCapture: CreateProcessW failed: %d</exception>
      /// <remarks>
      /// Used by check-unit for the single-unit shadow-overlay compile.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Support.CompileUnitInContext (DRagLint.CLI.Support.pas)</para>
      /// <para>Calls: Default, DRagLint.Diagnostics.CompileCheck.TCompileChecker.ExposeUnparsedFailure, DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine, DRagLint.Diagnostics.CompileCheck.TCompileChecker.SpawnAndCapture, System.Classes.TStringList.Create/0, System.Classes.TStrings.GetEnumerator, System.Classes.TStrings.SetTextStr, System.Classes.TStringsEnumerator.GetCurrent, System.Classes.TStringsEnumerator.MoveNext, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
      /// <para>Returns: Default(TCompileCheckResult)</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ExposeUnparsedFailure"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.SpawnAndCapture"/>
      /// <seealso cref="System.Classes.TStringList.Create"/>
      /// <seealso cref="System.Classes.TStrings.GetEnumerator"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function RunCommand(const ACmd: string): TCompileCheckResult;
      /// <summary>Parses one line of compiler output into a finding.</summary>
      /// <param name="ALine">A single output line.</param>
      /// <param name="AFinding">Receives the parsed finding when the line matches.</param>
      /// <returns>True if the line was a recognized finding.</returns>
      /// <remarks>
      /// Recognizes the RAD Studio msbuild dcc wrapper format
      /// (path(line[,col]): severity code: message) and the native dcc64 format
      /// (path(line) Severity: code message). COMPILE-TRUNC (1.69): dcc32 / dcc64 cut the
      /// `path(line) ` prefix of a message at 128 characters, leaving
      /// `<cut path>Error: E2003 text`; such a line is recognised too (a path-like prefix of
      /// 100+ characters, then the severity word and a code), severity and code intact.
      /// RawPath and LineNo are set only when the cut left them whole; otherwise they are
      /// '' and 0, and Message says what is unknown and quotes the cut text.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.CompileCheck.TCompileChecker.Run (DRagLint.Diagnostics.CompileCheck.pas), DRagLint.Diagnostics.CompileCheck.TCompileChecker.RunCommand (DRagLint.Diagnostics.CompileCheck.pas), DRagLint.Refactor.CompileGate.DccMessages (DRagLint.Refactor.CompileGate.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.DelphiName.TNameRegEx.Match/3, DRagLint.Diagnostics.CompileCheck.TCompileChecker.NormalizeSeverity, DRagLint.Diagnostics.CompileCheck.TCompileChecker.SeverityFromCode, System.SysUtils.Format/2, System.SysUtils.StrToIntDef, System.SysUtils.Trim, System.SysUtils.TrimRight, System.SysUtils.TStringHelper.EndsWith/1</para>
      /// <para>Returns: False; True</para>
      /// <para>Mutates: AFinding (out)</para>
      /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.NormalizeSeverity"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.SeverityFromCode"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.StrToIntDef"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ParseLine(const ALine: string; out AFinding: TCompilerFinding): Boolean;
      /// <summary>Stores the findings of ONE compile of ATarget in the symbol DB, replacing what that compile
      /// superseded: the stored rows of every unit it compiled are deleted before its findings are inserted, so
      /// `query hints` shows what the last build said, not every build since the first (1.70 lane HINTS).</summary>
      /// <param name="AStore">Open symbol store to write into.</param>
      /// <param name="AFindings">The normalised findings of the compile.</param>
      /// <param name="ATarget">The compiled .dproj / .dpr / .dpk / .pas, as handed to Run.</param>
      /// <remarks>
      /// Scope is PER UNIT, not per project: an incremental Make recompiles only units whose DCU is out of date,
      /// so a unit it skipped printed nothing and its stored warnings and hints are still true. The units whose
      /// rows are replaced: (1) ATarget itself, (2) every file that has a finding in AFindings, (3) only when the
      /// compile reported no Error / Fatal and ATarget is a project (.dproj / .dpr / .dpk): every file that holds a
      /// stored Error / Fatal -- such a unit had no DCU, so a successful build of the project recompiled it clean
      /// (the project DB is the project's compile closure). A failed compile (including the unread-failure DLX0001)
      /// never widens: dcc stops at the first failing unit, so later units were not reached and their rows stay.
      /// A unit of a single .pas compile-check that is not the target keeps its stored error until a project
      /// compile or refresh-findings covers it. Only indexed files are replaced (rows are cleared by file_id);
      /// a finding whose path is not indexed is stored with a NULL file_id and kept once by the idempotent insert.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoCompileCheck (DRagLint.CLI.OtherVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.ClearCompilerFindingsForFile, DRagLint.Core.Interfaces.ISymbolStore.FileIdsWithCompilerErrors, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.InsertCompilerFinding, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.TKeyCollection.GetEnumerator, System.Generics.Collections.TDictionary.TKeyEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TKeyEnumerator.MoveNext, System.SysUtils.ExtractFileExt, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
      /// <para>Pure</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 34 lines (full implementation)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.ClearCompilerFindingsForFile"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FileIdsWithCompilerErrors"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.InsertCompilerFinding"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure InsertFindings(const AStore: ISymbolStore; const AFindings: TArray<TCompilerFinding>; const ATarget: string);
    private
      /// <summary>Resolve IDE library paths for a given platform from the registry,
      /// minimized to compiled-DCU dirs (deduped and existence-filtered) to fit the
      /// command-line limit. Returns a semicolon-separated path list, or empty if
      /// none found or any error occurs (best-effort).</summary>
      /// <param name="APlatform"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto type -->string</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.CompileCheck.TCompileChecker.Run (DRagLint.Diagnostics.CompileCheck.pas)</para>
      /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Replace/4, DRagLint.Core.StudioEnv.TStudioEnv.RootOrEmpty, DRagLint.Diagnostics.CompileCheck.TCompileChecker.ResolveIdeLibraryPath.ShortPathOf, DWORD, GetShortPathName, PWideChar, SetString, System.Classes.TStringList.Create/0, System.Classes.TStrings.GetEnumerator, System.Classes.TStrings.SetDelimitedText (+10 more)</para>
      /// <para>Complexity: 14 (cyclomatic, outer body), 111 lines (full implementation)</para>
      /// <para>Touches: file system, registry</para>
      /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Replace"/>
      /// <seealso cref="DRagLint.Core.StudioEnv.TStudioEnv.RootOrEmpty"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ResolveIdeLibraryPath.ShortPathOf"/>
      /// <seealso cref="System.Classes.TStringList.Create"/>
      /// <seealso cref="System.Classes.TStrings.GetEnumerator"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ResolveIdeLibraryPath(const APlatform: string): string;
      /// <summary>Spawns ACmd via CreateProcessW with stdout+stderr redirected;
      /// optionally applies an environment variable block (for DCC_UnitSearchPath injection);
      /// returns the process exit code and the merged output in AOutput.</summary>
      /// <param name="ACmd"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AEnvBlock"><!-- drag-lint:auto type -->Pointer</param>
      /// <param name="AOutput"><!-- drag-lint:auto type -->out string</param>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: -1; Integer(ExitCode).</returns>
      /// <exception cref="Exception"><!-- drag-lint:auto exc -->CreatePipe failed; CreateProcessW failed: %d</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.CompileCheck.TCompileChecker.Run (DRagLint.Diagnostics.CompileCheck.pas), DRagLint.Diagnostics.CompileCheck.TCompileChecker.RunCommand (DRagLint.Diagnostics.CompileCheck.pas)</para>
      /// <para>Calls: CloseHandle, CreatePipe, CreateProcessW, FillChar, GetExitCodeProcess, GetLastError, GetStdHandle, Integer, PAnsiChar, PWideChar (+11 more)</para>
      /// <para>Mutates: AOutput (out)</para>
      /// <seealso cref="System.SysUtils.Exception.Create"/>
      /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function SpawnAndCapture(const ACmd: string; AEnvBlock: Pointer; out AOutput: string): Integer;
      /// <summary>Canonicalizes a raw severity word (error/fatal/warning/hint/
      /// information) to 'Error'/'Warning'/'Hint'/'Information'.</summary>
      /// <param name="ARaw"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: 'Error'; 'Warning'; 'Hint';
      /// 'Information'; ARaw.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine (DRagLint.Diagnostics.CompileCheck.pas)</para>
      /// <para>Calls: System.SysUtils.LowerCase/1</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ExposeUnparsedFailure"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.InsertFindings"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ResolveIdeLibraryPath"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function NormalizeSeverity(const ARaw: string): string;
      /// <summary><!-- drag-lint:auto sum -->Maps a DCC message code (e.g. 'H2219',
      /// 'W1000', 'E2003', 'F2613') to its severity WORD via the leading letter --
      /// H-&gt;hint, W-&gt;warning, E/F-&gt;error. The code letter is authoritative for
      /// msbuild lines like "Hint warning H2219" where the severity word ("warning")
      /// disagrees with the real severity (Hint). Falls back to AFallbackWord when the
      /// code is empty/unrecognized.</summary>
      /// <param name="ACode"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AFallbackWord"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: 'hint'; 'warning'; 'error';
      /// AFallbackWord.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine (DRagLint.Diagnostics.CompileCheck.pas)</para>
      /// <para>Calls: UpCase</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ExposeUnparsedFailure"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.InsertFindings"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.NormalizeSeverity"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ResolveIdeLibraryPath"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function SeverityFromCode(const ACode, AFallbackWord: string): string;
      /// <summary>Makes a failed compile visible: when the compiler exited non-zero and no Error or
      /// Fatal finding was parsed, appends one Error finding (code DLX0001, no file, line 0) saying so.</summary>
      /// <param name="AExitCode">The compiler's exit code.</param>
      /// <param name="AFindings">The parsed findings; the synthetic one is appended.</param>
      /// <remarks>
      /// A non-zero exit is never clean, whatever the output looked like (truncated or
      /// foreign message text). File and line are left empty / 0: they are unknown. Used by Run and
      /// RunCommand, so every caller sees the failure.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.CompileCheck.TCompileChecker.Run (DRagLint.Diagnostics.CompileCheck.pas), DRagLint.Diagnostics.CompileCheck.TCompileChecker.RunCommand (DRagLint.Diagnostics.CompileCheck.pas)</para>
      /// <para>Calls: Default, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
      /// <para>Mutates: AFindings (var)</para>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.InsertFindings"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.NormalizeSeverity"/>
      /// <seealso cref="DRagLint.Diagnostics.CompileCheck.TCompileChecker.ParseLine"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure ExposeUnparsedFailure(AExitCode: Integer; var AFindings: TArray<TCompilerFinding>);
  end;

implementation

uses
  DRagLint.Core.NameRegEx,
  DRagLint.Core.StudioEnv;

  { TCompileChecker }

  class function TCompileChecker.ResolveIdeLibraryPath(const APlatform: string): string;
  var
    Reg       : TRegistry;
    Paths     : TStringList;
    SearchPath: string;
    Path      : string;
    Low       : string;
    PlatKey   : string;
    Seen      : TDictionary<string, Boolean>;
    IsCompiled: Boolean;
    BdsRoot   : string;

    { 8.3-shorten a dir; returns the input unchanged if no short name exists
      (e.g. 8dot3 disabled on the volume). Roughly halves each entry's length. }
    function ShortPathOf(const P: string): string;
    var
      Buf: array[0..1023] of WideChar;
      N  : DWORD;
    begin
      N:= GetShortPathName(PWideChar(P), PWideChar(@Buf[0]), Length(Buf));
      if (N > 0) and (N < DWORD(Length(Buf))) then SetString(Result, PWideChar(@Buf[0]), N)
      else Result:= P;
    end;

  begin
    Result:= '';
    if APlatform = '' then Exit;

    { Resolved ONCE for the whole loop, and non-raising because this function is
      best-effort: with no Studio, BdsRoot stays empty, the $(BDS) replace below
      is skipped, and the generic $(NAME) blanking then drops those entries at
      the existence check -- exactly what the comment below already prescribes
      for an unresolved macro. }
    BdsRoot:= TStudioEnv.RootOrEmpty;

    { Query the IDE registry for the global Library Path:
        HKCU\Software\Embarcadero\BDS\37.0\Library\<Platform>\Search Path
      The raw value is long (often 5k+ chars, 90+ entries). msbuild expands it into
      several dcc flags (-U/-I/-R/...), so it is repeated ~4x on the dcc command
      line; injecting it verbatim overflows the ~32k Windows command-line limit
      (MSB6003 "filename or extension too long" -> dcc never runs). To fit, MINIMIZE:
        - expand $(BDS)/$(Platform); blank any other $(NAME) so it drops below;
        - existence-filter (dead dirs only bloat);
        - drop dirs under \Embarcadero\Studio\37.0\ (RAD defaults already on dcc's
          baseline path via rsvars -- re-injecting them is pure duplication);
        - keep compiled library dirs, drop source dirs (their DCUs cover them, and
          source trees -- esp. DevExpress's ~40 \Sources dirs -- dominate the size);
        - 8.3-shorten each entry; dedup case-insensitively, preserving order.
      NOTE: only the two common macros are expanded here; vendor macros like
      $(DXVCL) are blanked (their dirs then drop). Adequate for Win32 (literal
      paths); a fuller expansion would reuse TProjectResolver. }
    Reg:= TRegistry.Create(KEY_READ);
    Paths:= TStringList.Create;
    Seen:= TDictionary<string, Boolean>.Create;
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      PlatKey:= 'Software\Embarcadero\BDS\37.0\Library\' + APlatform;

      if Reg.OpenKey(PlatKey, False) then
      try
        if Reg.ValueExists('Search Path') then
        begin
          SearchPath:= Reg.ReadString('Search Path');
          { Split ONLY on ';' -- StrictDelimiter stops DelimitedText from also
            breaking on the spaces in paths like 'C:\Program Files (x86)\...'. }
          Paths.Delimiter:= ';';
          Paths.StrictDelimiter:= True;
          Paths.DelimitedText:= SearchPath;

          for var LItem in Paths do
          begin
            Path:= Trim(LItem);
            if Path = '' then Continue;

            { Expand the two common macros; blank any remaining $(NAME) so an
              unresolved-macro path becomes invalid and is dropped by the
              existence check below. }
            if BdsRoot <> '' then
              Path:= StringReplace(Path, '$(BDS)', BdsRoot, [rfReplaceAll, rfIgnoreCase]);
            Path:= StringReplace(Path, '$(Platform)', APlatform, [rfReplaceAll, rfIgnoreCase]);
            Path:= TRegEx.Replace(Path, '\$\([A-Za-z0-9_]+\)', '');

            if not TDirectory.Exists(Path) then Continue;

            Low:= LowerCase(Path);
            { Drop RAD-provided dirs -- already on dcc's baseline search path. }
            if Low.Contains('\embarcadero\studio\37.0\') then Continue;
            { Keep compiled-DCU library dirs; otherwise drop source trees. }
            IsCompiled:= (Low.Contains('\library\rs')) or (Low.Contains('\library\win'));
            if (not IsCompiled) and ((Low.Contains('\source')) or (Low.Contains('\src'))) then Continue;

            Path:= ShortPathOf(Path);

            { Dedup case-insensitively, preserving first-seen order (dcc uses the
              first match, so order is significant). }
            Low:= LowerCase(Path);
            if Seen.ContainsKey(Low) then Continue;
            Seen.Add(Low, True);

            if Result <> '' then Result:= Result + ';';  // dl:ok concat-in-loop@fd40 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
            Result:= Result + Path;  // dl:ok concat-in-loop@fce4 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
          end;
        end;
      finally
        Reg.CloseKey;
      end;
    finally
      Seen.Free;
      Paths.Free;
      Reg.Free;
    end;
  end;

  class function TCompileChecker.NormalizeSeverity(const ARaw: string): string;
var
  L: string;
begin
  L:= LowerCase(ARaw);
  if (L = 'error') or (L = 'fatal') then Result:= 'Error'
  else if L = 'warning'     then Result:= 'Warning'
  else if L = 'hint'        then Result:= 'Hint'
  else if L = 'information' then Result:= 'Information'
  else Result:= ARaw;
end;

// Maps a DCC message code (e.g. 'H2219', 'W1000', 'E2003', 'F2613') to its
// severity WORD via the leading letter -- H->hint, W->warning, E/F->error.
// The code letter is authoritative for msbuild lines like "Hint warning H2219"
// where the severity word ("warning") disagrees with the real severity (Hint).
// Falls back to AFallbackWord when the code is empty/unrecognized.
class function TCompileChecker.SeverityFromCode(const ACode, AFallbackWord: string): string;
begin
  if ACode = '' then Exit(AFallbackWord);
  case UpCase(ACode[1]) of
    'H': Result:= 'hint';
    'W': Result:= 'warning';
    'E', 'F': Result:= 'error';
  else
    Result:= AFallbackWord;
  end;
end;

// Spawn ACmd via CreateProcessW with redirected stdout+stderr.
// AEnvBlock: optional environment variable block (nil = inherit parent process).
// Returns process exit code. AOutput receives the merged output.
class function TCompileChecker.SpawnAndCapture(const ACmd: string; AEnvBlock: Pointer; out AOutput: string): Integer;
var
  SA       : TSecurityAttributes       ;
  ReadPipe : THandle                   ;
  WritePipe: THandle                   ;
  SI       : TStartupInfoW             ;
  PI       : TProcessInformation       ;
  Buf      : array[0..4095] of AnsiChar;
  BytesRead: DWORD                     ;
  ExitCode : DWORD                     ;
  SB       : TStringBuilder            ;
  WideCmd  : string                    ;
begin
  Result:= -1;
  AOutput:= '';
  SA.nLength:= SizeOf(SA);
  SA.bInheritHandle:= True;
  SA.lpSecurityDescriptor:= nil;
  if not CreatePipe(ReadPipe, WritePipe, @SA, 0) then raise Exception.Create('CreatePipe failed');  // dl:ok raise-bare-exception@20d2 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  try
    SetHandleInformation(ReadPipe, HANDLE_FLAG_INHERIT, 0);
    FillChar(SI, SizeOf(SI), 0);
    SI.cb:= SizeOf(SI);
    SI.dwFlags   := STARTF_USESTDHANDLES;
    SI.hStdOutput:= WritePipe;
    SI.hStdError := WritePipe;
    SI.hStdInput:= GetStdHandle(STD_INPUT_HANDLE);
    FillChar(PI, SizeOf(PI), 0);
    WideCmd:= ACmd;
    UniqueString(WideCmd);
    if not CreateProcessW(nil, PWideChar(WideCmd), nil, nil, True, CREATE_NO_WINDOW, AEnvBlock, nil, SI, PI) then
    begin
      var LCode: Cardinal:= GetLastError; { before CloseHandle, which can replace it }
      CloseHandle(WritePipe);
      raise Exception.CreateFmt('CreateProcessW failed: %d', [LCode]);  // dl:ok raise-bare-exception@2b82 -- REVIEWED 2026-11-21 SLZ-S04: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    end;
    CloseHandle(WritePipe);
    SB:= TStringBuilder.Create;
    try
      repeat
        BytesRead:= 0;
        if not ReadFile(ReadPipe, Buf[0], SizeOf(Buf) - 1, BytesRead, nil) then Break;
        if BytesRead = 0 then Break;
        { dcc ends a prefix it cut with a #0; read as a C string, that would lose the message and all after it }
        var Part: AnsiString;
        SetString(Part, PAnsiChar(@Buf[0]), BytesRead);
        SB.Append(string(Part).Replace(#0, ''));
      until False;
      AOutput:= SB.ToString;
    finally
      SB.Free;
    end;
    WaitForSingleObject(PI.hProcess, INFINITE);
    GetExitCodeProcess (PI.hProcess, ExitCode);
    Result:= Integer(ExitCode);
    CloseHandle(PI.hProcess);
    CloseHandle(PI.hThread );
  finally
    CloseHandle(ReadPipe);
  end; // try
end; // function

class procedure TCompileChecker.ExposeUnparsedFailure(AExitCode: Integer; var AFindings: TArray<TCompilerFinding>);
var
  F: TCompilerFinding;
begin
  if AExitCode = 0 then Exit;
  for F in AFindings do
    if SameText(F.Severity, 'Error') or SameText(F.Severity, 'Fatal') then Exit;
  F:= Default(TCompilerFinding);
  F.FileId  := -1;
  F.Severity:= 'Error';
  F.Code    := 'DLX0001';
  F.Message := Format('the compiler exited with code %d but no error message could be read from its output (file and line unknown)', [AExitCode]);
  AFindings:= AFindings + [F];
end;

class function TCompileChecker.ParseLine(const ALine: string; out AFinding: TCompilerFinding): Boolean;
const
  // dcc64 native: path(line) Severity: [Code] message
  // Example: C:\foo\Bar.pas(42) Warning: W1002 Symbol "Foo" is specific to a platform
  DCC_PATTERN = '^(.+?\.(?:pas|dpr|dpk|inc))\((\d+)\)\s+(Hint|Warning|Error|Fatal|Information):' + '\s*([HWEF]\d+)?\s*(.*)$';

  // msbuild: [indent]path(line[,col]): severity code: message
  // The RAD Studio msbuild dcc wrapper omits the column for most findings and
  // indents the summary copy, e.g.:
  //   Blueprint4.pas(1348): error E2003: Undeclared identifier: 'FOperNames'
  //     Blueprint4.pas(1348): error E2003: ...        (indented duplicate)
  //   C:\foo\Bar.pas(99,5): error E2003: ...          (column sometimes present)
  // CRITICAL: the wrapper emits DCC HINTS with TWO severity words --
  //   uMain.pas(74): Hint warning H2219: Private symbol 'X' declared but never used
  // The leading DCC severity ("Hint ") is optional and precedes the msbuild
  // severity word. Without tolerating it, EVERY hint (H-code) is silently
  // dropped -- so make that first word optional, then derive the true severity
  // from the [HWEF] code letter (authoritative), not the possibly-misleading
  // second word ("warning" in "Hint warning H2219").
  // So: tolerate leading whitespace, an optional leading severity word, and an
  // optional column.
  MSB_PATTERN = '^\s*(.+?\.(?:pas|dpr|dpk|inc))\((\d+)(?:,(\d+))?\):\s+' + '(?:(?:hint|warning|error|fatal|information)\s+)?(error|warning|hint|fatal|information)\s+([HWEF]\d+):\s+(.*)$';

  // dcc32 / dcc64 cut the `path(line) ` prefix at 128 characters (measured on 37.0), so a long
  // path loses its tail and the severity word follows the cut text directly:
  //   C:\...\very\long\pathError: E2003 Undeclared identifier: 'X'
  // (dcc prints the path as given, absolute or relative to its cwd.) Only a prefix of 100..160
  // characters holding a path separator, followed by the severity word and a code, is taken,
  // so ordinary tool chatter containing "Error:" is not read as a finding.
  CUT_PATTERN = '^\s*(?=.{0,160}[\\/])(\S.{99,159}?)(Hint|Warning|Error|Fatal|Information):\s*([HWEF]\d+)\s+(.*)$';
  // what the cut left whole: the file name up to its extension, and the line only with its `)`
  CUT_FILE_PATTERN = '^(.+\.(?:pas|dpr|dpk|inc))(?:\((\d*)\)?)?$';
var
  M: TMatch;
begin
  Result:= False;
  AFinding:= Default(TCompilerFinding);

  // Try msbuild format first (more specific)
  M:= TRegEx.Match(ALine, MSB_PATTERN, [roIgnoreCase]);
  if M.Success then
  begin
    AFinding.RawPath:= M.Groups[1].Value;
    AFinding.LineNo:= StrToIntDef(M.Groups[2].Value, 0);
    AFinding.ColNo := StrToIntDef(M.Groups[3].Value, 0);
    AFinding.Code:= M.Groups[5].Value;
    { Derive severity from the [HWEF] code letter, NOT the severity word: the
      msbuild wrapper writes hints as "Hint warning H2219", where the matched
      word (Group 4) is "warning" but the finding is really a Hint. The code
      letter (H/W/E/F) is authoritative. Fall back to the word if the code is
      somehow empty. }
    AFinding.Severity:= NormalizeSeverity(SeverityFromCode(AFinding.Code, M.Groups[4].Value));
    AFinding.Message:= Trim(M.Groups[6].Value);
    AFinding.FileId:= -1;
    Exit(True);
  end;

  // Try dcc64 native format
  M:= TRegEx.Match(ALine, DCC_PATTERN, [roIgnoreCase]);
  if M.Success then
  begin
    AFinding.RawPath:= M.Groups[1].Value;
    AFinding.LineNo:= StrToIntDef(M.Groups[2].Value, 0);
    AFinding.ColNo:= 0;
    AFinding.Severity:= NormalizeSeverity(M.Groups[3].Value);
    AFinding.Code    := Trim             (M.Groups[4].Value);
    AFinding.Message := Trim             (M.Groups[5].Value);
    AFinding.FileId:= -1;
    Exit(True);
  end;

  // dcc64 with the path(line) prefix cut short (COMPILE-TRUNC): severity, code and text survive.
  M:= TRegEx.Match(ALine, CUT_PATTERN, [roIgnoreCase]);
  if M.Success then
  begin
    var CutText: string:= TrimRight(M.Groups[1].Value);
    AFinding.Severity:= NormalizeSeverity(M.Groups[2].Value);
    AFinding.Code    := M.Groups[3].Value;
    AFinding.Message := Trim(M.Groups[4].Value);
    AFinding.FileId  := -1;
    var CutFile: TMatch:= TRegEx.Match(CutText, CUT_FILE_PATTERN, [roIgnoreCase]);
    if CutFile.Success then
    begin
      AFinding.RawPath:= CutFile.Groups[1].Value;
      if CutText.EndsWith(')') then AFinding.LineNo:= StrToIntDef(CutFile.Groups[2].Value, 0); // the number is whole
    end;
    if AFinding.LineNo = 0 then
      AFinding.Message:= AFinding.Message + Format(' (%s unknown: the compiler cut its message after "%s")',
        [if AFinding.RawPath = '' then 'file and line' else 'line', CutText]);
    Exit(True);
  end;
end; // function

class function TCompileChecker.Run(const ATarget: string; const AFullBuild: Boolean = False; const AMsbuildPath: string = ''; const ARsvarsPath: string = ''; const ATargetPlatform: string = ''): TCompileCheckResult;
var
  RsVars   : string                 ;
  Cmd      : string                 ;
  RawOutput: string                 ;
  Line     : string                 ;
  Lines    : TStringList            ;
  F        : TCompilerFinding       ;
  Findings : TList<TCompilerFinding>;
  Ext      : string                 ;
  LibPath  : string                 ;
  Plat     : string                 ;
begin
  Result:= Default(TCompileCheckResult);
  RsVars:= ARsvarsPath;
  { An explicit --rsvars wins; otherwise compose it from the one Studio root.
    TStudioEnv.RsvarsBat raises EStudioNotFound when no Studio resolves at all,
    which is the correct outcome here -- there is nothing to compile with. }
  if RsVars = '' then RsVars:= TStudioEnv.RsvarsBat;
  TStudioEnv.PreferCompiler64(RsVars);

  { RAD Studio's DCC msbuild task rejects a lower-case platform ("Platform not
    supported:win32", MSB4018) before dcc even runs -- it wants the exact-case
    name. --platform typically arrives lower-cased, so normalize the two Windows
    targets before building /p:Platform. }
  Plat:= ATargetPlatform;
  if SameText(Plat, 'Win32') then Plat:= 'Win32'
  else if SameText(Plat, 'Win64') then Plat:= 'Win64';

  Ext:= LowerCase(ExtractFileExt(ATarget));
  if Ext = '.dproj' then
  begin
    if AFullBuild then
    begin
      { Full Build (/t:Build): recompiles EVERY unit regardless of DCU freshness,
        so DCC re-emits hints/warnings for already-up-to-date units too. Slower
        than Make on a large project; used by refresh-findings to keep
        compiler_findings complete rather than just delta-updated. }
      if AMsbuildPath <> '' then
        Cmd:= if ATargetPlatform <> '' then Format('cmd.exe /c "call "%s" && "%s" "%s" /v:normal /t:Build /p:Platform=%s /nologo"', [RsVars, AMsbuildPath, ATarget, Plat]) else Format('cmd.exe /c "call "%s" && "%s" "%s" /v:normal /t:Build /nologo"', [RsVars, AMsbuildPath, ATarget])
      else
        if ATargetPlatform <> '' then
          Cmd:= Format('cmd.exe /c "call "%s" && msbuild "%s" /v:normal /t:Build /p:Platform=%s /nologo"', [RsVars, ATarget, Plat])
        else
          Cmd:= Format('cmd.exe /c "call "%s" && msbuild "%s" /v:normal /t:Build /nologo"', [RsVars, ATarget]);
    end
    else
    begin
      { Incremental Compile (/t:Make), NOT a full Build (/t:Build): Make only
        recompiles changed units + their dependents, reusing existing DCUs --
        seconds vs minutes on a large project. A unit that fails to compile has no
        valid DCU, so Make always re-checks it; current errors are never missed. }
      if AMsbuildPath <> '' then
        Cmd:= if ATargetPlatform <> '' then Format('cmd.exe /c "call "%s" && "%s" "%s" /v:normal /t:Make /p:Platform=%s /nologo"', [RsVars, AMsbuildPath, ATarget, Plat]) else Format('cmd.exe /c "call "%s" && "%s" "%s" /v:normal /t:Make /nologo"', [RsVars, AMsbuildPath, ATarget])
      else
        if ATargetPlatform <> '' then
          Cmd:= Format('cmd.exe /c "call "%s" && msbuild "%s" /v:normal /t:Make /p:Platform=%s /nologo"', [RsVars, ATarget, Plat])
        else
          Cmd:= Format('cmd.exe /c "call "%s" && msbuild "%s" /v:normal /t:Make /nologo"', [RsVars, ATarget]);
    end;
  end
  else
  begin
    if AFullBuild then
    begin
      { -B: full build, recompiling every unit so DCC re-emits hints even for
        units it would otherwise treat as already up to date. }
      Cmd:= Format('cmd.exe /c "call "%s" && %s -B -Q "%s" 2>&1"', [RsVars, TStudioEnv.CompilerCommand(RsVars, 'dcc64'), ATarget]);
    end
    else
    begin
      { -Q quiet, no -B: incremental compile (reuse DCUs), not build-all-units. }
      Cmd:= Format('cmd.exe /c "call "%s" && %s -Q "%s" 2>&1"', [RsVars, TStudioEnv.CompilerCommand(RsVars, 'dcc64'), ATarget]);
    end;
  end;

  { Resolve and inject IDE library paths if a platform is specified and building a .dproj.
    Set DCC_UnitSearchPath in the current process; it will be inherited by the spawned child.
    The .dproj's DCC_UnitSearchPath property ends with `;$(DCC_UnitSearchPath)`, so the env
    var is appended cleanly without requiring .dproj edits. }
  if (ATargetPlatform <> '') and (Ext = '.dproj') then
  begin
    LibPath:= ResolveIdeLibraryPath(Plat);
    if LibPath <> '' then
      SetEnvironmentVariable(PChar('DCC_UnitSearchPath'), PChar(LibPath));
  end;

  Result.ExitCode:= SpawnAndCapture(Cmd, nil, RawOutput);
  Result.StdoutText:= RawOutput;

  Lines:= TStringList.Create;
  Findings:= TList<TCompilerFinding>.Create;
  try
    Lines.Text:= RawOutput;
    for Line in Lines do
      if ParseLine(Line, F) then Findings.Add(F);
    Result.Findings:= Findings.ToArray;
    ExposeUnparsedFailure(Result.ExitCode, Result.Findings);
  finally
    Lines.Free;
    Findings.Free;
  end;
end; // function

class function TCompileChecker.RunCommand(const ACmd: string): TCompileCheckResult;
var
  RawOutput: string                 ;
  Line     : string                 ;
  Lines    : TStringList            ;
  F        : TCompilerFinding       ;
  Findings : TList<TCompilerFinding>;
begin
  Result:= Default(TCompileCheckResult);
  Result.ExitCode:= SpawnAndCapture(ACmd, nil, RawOutput);
  Result.StdoutText:= RawOutput;

  Lines:= TStringList.Create;
  Findings:= TList<TCompilerFinding>.Create;
  try
    Lines.Text:= RawOutput;
    for Line in Lines do
      if ParseLine(Line, F) then Findings.Add(F);
    Result.Findings:= Findings.ToArray;
    ExposeUnparsedFailure(Result.ExitCode, Result.Findings);
  finally
    Lines.Free;
    Findings.Free;
  end;
end; // function

class procedure TCompileChecker.InsertFindings(const AStore: ISymbolStore; const AFindings: TArray<TCompilerFinding>; const ATarget: string);
var
  F       : TCompilerFinding           ;
  FileId  : Int64                      ;
  Recs    : TArray<TCompilerFinding>   ;
  I       : Integer                    ;
  HasError: Boolean                    ;
  Ext     : string                     ;
  Covered : TDictionary<Int64, Boolean>;
begin
  SetLength(Recs, Length(AFindings));
  HasError:= False;
  Covered:= TDictionary<Int64, Boolean>.Create;
  try
    FileId:= AStore.FindFileIdByPath(ATarget);
    if FileId > 0 then Covered.AddOrSetValue(FileId, True);
    for I:= 0 to High(AFindings) do
    begin
      F:= AFindings[I];
      if SameText(F.Severity, 'Error') or SameText(F.Severity, 'Fatal') then HasError:= True;
      // Resolve file_id from the indexed files table; -1 stores a NULL file_id (not indexed).
      FileId:= AStore.FindFileIdByPath(F.RawPath);
      F.FileId:= if FileId > 0 then FileId else -1;
      if FileId > 0 then Covered.AddOrSetValue(FileId, True);
      Recs[I]:= F;
    end;
    Ext:= LowerCase(ExtractFileExt(ATarget));
    if (not HasError) and ((Ext = '.dproj') or (Ext = '.dpr') or (Ext = '.dpk')) then
      for FileId in AStore.FileIdsWithCompilerErrors do Covered.AddOrSetValue(FileId, True);
    for FileId in Covered.Keys do AStore.ClearCompilerFindingsForFile(FileId);
  finally
    Covered.Free;
  end; // try
  for F in Recs do AStore.InsertCompilerFinding(F);
end;

end.
