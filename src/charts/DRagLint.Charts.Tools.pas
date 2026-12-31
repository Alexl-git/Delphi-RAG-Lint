unit DRagLint.Charts.Tools;

{ Where the chart emitters' external tool and database come from: the settings.json
  lookup, the shared "explicit -> set-by -> candidates" walk, the Graphviz dot.exe
  resolver and the clone-database guard. Each routine is a port of the named function
  in charts\src\Emit-Common.ps1 (line numbers of 2026-10-13); the PowerShell output is
  the reference (spec P3/P4), so every message is reproduced to the character.

  Not ported on purpose (triage 2026-10-13): Resolve-DragLintEngine -- an in-process
  emitter never starts drag-lint.exe (spec P5), so there is no engine to locate. }

interface

uses
  System.SysUtils;

const
  /// <summary>The environment variable that names dot.exe (step 1 of the dot walk).</summary>
  DOT_ENV_VAR = 'DRAGLINT_DOT';
  /// <summary>The last dot step: where the Graphviz Windows installer puts dot.exe. %NAME% parts
  /// are environment variables, expanded by ResolveGraphvizDot.</summary>
  /// <remarks>1.67 TAILS167: was a developer machine's own unzip folder, baked into every shipped
  /// exe. A machine with Graphviz elsewhere sets DRAGLINT_DOT or settings.json "dot", or puts
  /// dot.exe on PATH (earlier steps of the walk).</remarks>
  SHARED_DOT_DEFAULT = '%ProgramFiles%\Graphviz\bin\dot.exe';
  /// <summary>Where the 32-bit Graphviz installer puts dot.exe; looked at after pSharedDefault, by both engines.</summary>
  SHARED_DOT_DEFAULT_X86 = '%ProgramFiles(x86)%\Graphviz\bin\dot.exe';
  /// <summary>The environment variable that lets CloneDb accept a non-clone database.</summary>
  ALLOW_LIVE_DB_ENV_VAR = 'DRAGLINT_CHARTS_ALLOW_LIVE_DB';
  /// <summary>The environment variable that names the charts scripts folder (ResolveChartsHome).</summary>
  CHARTS_DIR_ENV_VAR = 'DRAGLINT_CHARTS_DIR';

type
  /// <summary>A tool or database the charts need could not be located, or was refused.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Tools.pas) ?, DRagLint.Charts.Producer.Delphi.TDelphiProducer.Produce (DRagLint.Charts.Producer.Delphi.pas) ?, DRagLint.Charts.Q.KnowledgeMap.Emit (DRagLint.Charts.Q.KnowledgeMap.pas) ?, DRagLint.Charts.Tools.CloneDb (DRagLint.Charts.Tools.pas), DRagLint.Charts.Tools.ResolveChartTool (DRagLint.Charts.Tools.pas)</para>
  /// <para>Used in units: DRagLint.Charts.Producer.Delphi, DRagLint.Charts.Q.KnowledgeMap, DRagLint.Charts.Tools</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EChartsTool = class(Exception);

  /// <summary>The tool is nowhere, and nobody named a place for it: the caller may go on without it.</summary>
  EChartsToolAbsent = class(EChartsTool);

  /// <summary>One candidate of a tool walk (an element of the PS $Steps array).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Tools.pas) ?, DRagLint.Charts.Tools.ResolveChartTool (DRagLint.Charts.Tools.pas) ?, DRagLint.Charts.Tools.ResolveGraphvizDot (DRagLint.Charts.Tools.pas)</para>
  /// <para>Used in units: DRagLint.Charts.Tools</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TToolStep = record
    /// <summary>How the candidate is named in the "Looked, in order" message.</summary>
    Caption : string;
    /// <summary>The candidate path; '' when this step has no candidate.</summary>
    Path    : string;
    /// <summary>Why Path is empty (shown in the message instead of a path).</summary>
    WhyEmpty: string;
    /// <summary>Who SET Path; non-empty makes a missing Path an error, never a skip.</summary>
    SetBy   : string;
    /// <summary>Builds a step.</summary>
    /// <param name="pCaption">The step's name in the message.</param>
    /// <param name="pPath">The candidate path or ''.</param>
    /// <param name="pWhyEmpty">Why pPath is empty.</param>
    /// <param name="pSetBy">Who set pPath; '' for a plain candidate.</param>
    /// <returns>The step.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Tools.ResolveGraphvizDot (DRagLint.Charts.Tools.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Make(const pCaption, pPath, pWhyEmpty: string; const pSetBy: string = ''): TToolStep; static;
  end;

/// <summary>The settings.json the installer writes: %APPDATA%\drag-lint\settings.json.</summary>
/// <returns>The path, or '' when APPDATA is not set.</returns>
/// <remarks>
/// Port of Get-DragLintSettingsPath (Emit-Common.ps1:98).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Ai.Remarks.AiRemarksRefusal (DRagLint.Ai.Remarks.pas), DRagLint.Ai.Verbs.RunDescribeVerbFromCommandLine (DRagLint.Ai.Verbs.pas), DRagLint.CLI.Explorer.WriteWiki (DRagLint.CLI.Explorer.pas), DRagLint.CLI.GraphRender.RenderGraphBundle (DRagLint.CLI.GraphRender.pas), DRagLint.CLI.Site.Execute (DRagLint.CLI.Site.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Charts.Tools.JoinPath, System.SysUtils.GetEnvironmentVariable</para>
/// <para>Returns: if AppData &lt;&gt; '' then JoinPath(AppData, SETTINGS_SUBPATH)</para>
/// <seealso cref="DRagLint.Charts.Tools.JoinPath"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DragLintSettingsPath: string;

/// <summary>One key of settings.json, or why it was skipped.</summary>
/// <param name="pSettingsPath">The settings file; '' means APPDATA was not set.</param>
/// <param name="pKey">The key; matched case-insensitively.</param>
/// <param name="pWhySkipped">'' when a value was found, else 'no %APPDATA%', 'file not found',
/// 'unreadable' or 'no "key" key'.</param>
/// <returns>The value as text, or '' when skipped.</returns>
/// <remarks>
/// Port of Get-DragLintSetting (Emit-Common.ps1:102). PS traps closed:
/// PSObject.Properties[$Key] is case-insensitive, so the key is too; `"$($j.$Key)"` turns a
/// number or bool into text ('True'/'False' for a bool) and a null into '', and an empty
/// value is a skip; an empty file parses to $null, which is "no key", not "unreadable"; the file is
/// decoded like [IO.File]::ReadAllText (BOM, else UTF-8). Known limit: PS 7 ConvertFrom-Json
/// refuses keys that differ only in case ("unreadable"); this port takes the first match.
/// Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Tools.ResolveGraphvizDot (DRagLint.Charts.Tools.pas)</para>
/// <para>Calls: DRagLint.Charts.Tools.IsBlank, DRagLint.Charts.Tools.IsLeaf, DRagLint.Charts.Tools.JsonValueText, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, System.JSON.TJSONObject.GetEnumerator, System.JSON.TJSONObject.TEnumerator.GetCurrent, System.JSON.TJSONObject.TEnumerator.MoveNext, System.JSON.TJSONString.Value, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Format/2, System.SysUtils.SameText/2, System.SysUtils.TEncoding.GetBufferEncoding/3, System.SysUtils.TEncoding.GetString/3, System.SysUtils.TEncoding.GetUTF8, TJSONObject</para>
/// <para>Returns: ''; JsonValueText(Pair.JsonValue)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: pWhySkipped (out)</para>
/// <seealso cref="DRagLint.Charts.Tools.IsBlank"/>
/// <seealso cref="DRagLint.Charts.Tools.IsLeaf"/>
/// <seealso cref="DRagLint.Charts.Tools.JsonValueText"/>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
/// <seealso cref="System.JSON.TJSONObject.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DragLintSetting(const pSettingsPath, pKey: string; out pWhySkipped: string): string;

/// <summary>The shared tool walk: the explicit path, else the first existing candidate.</summary>
/// <param name="pWhat">The tool's name in messages ('Graphviz dot').</param>
/// <param name="pParamName">The PS parameter name in messages ('Dot').</param>
/// <param name="pExplicit">A path the caller passed; '' when none.</param>
/// <param name="pSteps">The candidates, in order.</param>
/// <param name="pHint">The sentence that ends the not-found message.</param>
/// <returns>The full path of the first candidate that exists as a file.</returns>
/// <exception cref="EChartsTool">pExplicit is given and missing; a step with SetBy names a
/// missing file; or nothing exists (the message lists every place looked at).</exception>
/// <remarks>
/// Port of Resolve-ChartTool (Emit-Common.ps1:111). A path is made full (against
/// the process's current directory, as the PS makes it full against its location) before it
/// is tested, and the full path is returned.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Tools.ResolveGraphvizDot (DRagLint.Charts.Tools.pas)</para>
/// <para>Calls: DRagLint.Charts.Tools.IsLeaf, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: X</para>
/// <seealso cref="DRagLint.Charts.Tools.IsLeaf"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveChartTool(const pWhat, pParamName, pExplicit: string; const pSteps: TArray<TToolStep>;
  const pHint: string): string;

/// <summary>The Graphviz dot.exe the charts run.</summary>
/// <param name="pExplicit">The -Dot value; '' walks the chain.</param>
/// <param name="pSettingsPath">settings.json (usually DragLintSettingsPath).</param>
/// <param name="pChartsRoot">The charts folder (the PS default is the folder above charts\src).</param>
/// <param name="pScriptDir">The folder of the chart scripts (the PS default is charts\src).</param>
/// <param name="pSharedDefault">The last candidate (usually SHARED_DOT_DEFAULT); each %NAME% part
/// is replaced by that environment variable's value (left as written when it is not set). %ProgramFiles% is the 64-bit
/// folder in the 32-bit engine too (2.15): Windows gives a 32-bit program the other one under this name.</param>
/// <returns>The full path of dot.exe.</returns>
/// <exception cref="EChartsTool">As ResolveChartTool.</exception>
/// <remarks>
/// Port of Resolve-GraphvizDot (Emit-Common.ps1:150). Order: explicit, DRAGLINT_DOT,
/// settings "dot", beside the scripts, installed v2, installed, dot.exe on PATH, Graphviz
/// default install (SHARED_DOT_DEFAULT; the PS script's step "shared"), then SHARED_DOT_DEFAULT_X86. PS
/// trap closed: Get-Command searches PATH only (never the current folder), so PATH is walked
/// entry by entry rather than through FileSearch, which looks in the current folder first.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Question.TQuestionArgs.Dot (DRagLint.Charts.Question.pas), DRagLint.CLI.Explorer.WriteWiki (DRagLint.CLI.Explorer.pas), DRagLint.CLI.GraphRender.RenderGraphBundle (DRagLint.CLI.GraphRender.pas), DRagLint.CLI.Site.Execute (DRagLint.CLI.Site.pas)</para>
/// <para>Calls: DRagLint.Charts.Tools.DotOnPath, DRagLint.Charts.Tools.DragLintSetting, DRagLint.Charts.Tools.ExpandEnvParts, DRagLint.Charts.Tools.JoinPath, DRagLint.Charts.Tools.ResolveChartTool, DRagLint.Charts.Tools.TToolStep.Make, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, System.SysUtils.GetEnvironmentVariable</para>
/// <seealso cref="DRagLint.Charts.Tools.DotOnPath"/>
/// <seealso cref="DRagLint.Charts.Tools.DragLintSetting"/>
/// <seealso cref="DRagLint.Charts.Tools.ExpandEnvParts"/>
/// <seealso cref="DRagLint.Charts.Tools.JoinPath"/>
/// <seealso cref="DRagLint.Charts.Tools.ResolveChartTool"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveGraphvizDot(const pExplicit, pSettingsPath, pChartsRoot, pScriptDir, pSharedDefault: string): string;

/// <summary>Where the charts' files live: the charts folder (report-pairs.json, the clone root)
/// and the scripts folder (graphviz\bin beside it in an installed copy).</summary>
/// <param name="pExplicit">A file or folder the caller insists on ('' skips this step): a file
/// names its folder as the scripts folder, a folder names itself.</param>
/// <param name="pChartsRoot">The folder above the scripts folder.</param>
/// <param name="pScriptDir">The scripts folder, full path.</param>
/// <param name="pWhy">'' on success; otherwise the place that was insisted on and is missing.</param>
/// <returns>False only when pExplicit, or the environment variable DRAGLINT_CHARTS_DIR, names a
/// path that does not exist. Otherwise the first of: pExplicit; DRAGLINT_CHARTS_DIR;
/// ..\charts from the exe folder (installed v2, {app}\charts beside {app}\bin); ..\..\charts\src
/// (the repo's third_party\dll-win64); ..\..\..\..\charts\src (the repo's src\cli\Win64\Debug);
/// the exe folder itself (installed, scripts flat beside the engine) -- which always exists.</returns>
/// <remarks>
/// Replaces the Ask-Report.ps1 lookup the in-process producer used as its anchor
/// (2026-10-18): the engine ships no PowerShell, so the folder is found by layout, never by a
/// script in it. Reads the environment; otherwise pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Pairs.RefuseUnpaired (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.ResolveReportPairsFile (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Producer.Delphi.TDelphiProducer.Produce (DRagLint.Charts.Producer.Delphi.pas)</para>
/// <para>Calls: DRagLint.Charts.Tools.ScriptFolderOf, ParamStr, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileDir, System.SysUtils.ExtractFilePath, System.SysUtils.GetEnvironmentVariable</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: pChartsRoot (out), pScriptDir (out), pWhy (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Tools.ScriptFolderOf"/>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFileDir"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveChartsHome(const pExplicit: string; out pChartsRoot, pScriptDir, pWhy: string): Boolean;

/// <summary>A database path made full, refusing anything but a live clone.</summary>
/// <param name="pPath">The database path.</param>
/// <param name="pCloneRoot">The clone folder (the PS uses charts\scratch\db).</param>
/// <param name="pNote">'' or the note the PS prints when DRAGLINT_CHARTS_ALLOW_LIVE_DB=1 let
/// a non-clone through.</param>
/// <returns>The full path.</returns>
/// <exception cref="EChartsTool">Blank or missing path; a name not ending in .sqlite (a history
/// copy); a path outside pCloneRoot without the override.</exception>
/// <remarks>
/// Port of Get-CloneDb (Emit-Common.ps1:231). The suffix rule is checked BEFORE the
/// override, as in the PS. PS traps closed: Test-Path without -PathType accepts a folder too;
/// EndsWith/StartsWith are OrdinalIgnoreCase; `-eq '1'` on the variable.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.ArchDelta.Emit (DRagLint.Charts.Q.ArchDelta.pas), DRagLint.Charts.Q.Consumers.TConsumersChart.Create (DRagLint.Charts.Q.Consumers.pas), DRagLint.Charts.Q.CrossesBoundary.FarRows (DRagLint.Charts.Q.CrossesBoundary.pas), DRagLint.Charts.Q.FeedsFrom.TFeedsFromChart.Create (DRagLint.Charts.Q.FeedsFrom.pas), DRagLint.Charts.Q.LandsWhere.TLandsWhereChart.Create (DRagLint.Charts.Q.LandsWhere.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Charts.Tools.IsBlank, System.SysUtils.DirectoryExists, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExpandFileName, System.SysUtils.FileExists, System.SysUtils.Format/2, System.SysUtils.GetEnvironmentVariable, System.SysUtils.TStringHelper.EndsWith/2, System.SysUtils.TStringHelper.StartsWith/2</para>
/// <para>Returns: Full</para>
/// <para>Mutates: pNote (out)</para>
/// <seealso cref="DRagLint.Charts.Tools.IsBlank"/>
/// <seealso cref="System.SysUtils.DirectoryExists"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CloneDb(const pPath, pCloneRoot: string; out pNote: string): string;

implementation

uses
  DRagLint.Core.Encoding,
  System.IOUtils, System.JSON, System.Character;

const
  SETTINGS_SUBPATH = 'drag-lint\settings.json';
  DOT_SETTING_KEY = 'dot';
  DOT_EXE = 'dot.exe';
  GRAPHVIZ_DOT_SUBPATH = 'graphviz\bin\dot.exe';
  SQLITE_EXT = '.sqlite';
  ALLOW_LIVE_ON = '1';
  PATH_LIST_SEP = ';';
  { the folder layouts, relative to the exe folder, in the order ResolveChartsHome tries them }
  CHARTS_LAYOUTS: array[0..2] of string = ('..\charts', '..\..\charts\src', '..\..\..\..\charts\src');
  { what pWhy calls each insisted-on source, in ResolveChartsHome's order: the explicit path, then the env var }
  INSIST_LABELS: array[0..1] of string = ('explicit path', 'environment variable ' + CHARTS_DIR_ENV_VAR);

{ A file names its folder, a folder names itself; '' when the path does not exist. }
function ScriptFolderOf(const pPath: string): string;
begin
  var Full:= ExpandFileName(pPath);
  if TFile.Exists(Full) then Exit(ExtractFileDir(Full));
  if TDirectory.Exists(Full) then Exit(ExcludeTrailingPathDelimiter(Full));
  Result:= '';
end;

function ResolveChartsHome(const pExplicit: string; out pChartsRoot, pScriptDir, pWhy: string): Boolean;
begin
  pChartsRoot:= '';
  pScriptDir:= '';
  pWhy:= '';
  var Insisted:= TArray<string>.Create(pExplicit, GetEnvironmentVariable(CHARTS_DIR_ENV_VAR));
  for var I:= 0 to High(Insisted) do
    if Insisted[I] <> '' then
    begin
      pScriptDir:= ScriptFolderOf(Insisted[I]);
      if pScriptDir = '' then
      begin
        pWhy:= INSIST_LABELS[I] + ': ' + Insisted[I] + ' (not found)';
        Exit(False);
      end;
      Break;
    end;
  var ExeDir:= ExtractFilePath(ParamStr(0));
  if pScriptDir = '' then
    for var Rel in CHARTS_LAYOUTS do
      if TDirectory.Exists(ExeDir + Rel) then
      begin
        pScriptDir:= ExcludeTrailingPathDelimiter(ExpandFileName(ExeDir + Rel));
        Break;
      end;
  if pScriptDir = '' then
    pScriptDir:= ExcludeTrailingPathDelimiter(ExeDir);
  pChartsRoot:= ExtractFileDir(pScriptDir);
  Result:= True;
end;

function IsBlank(const pS: string): Boolean;
begin
  { [string]::IsNullOrWhiteSpace: Char.IsWhiteSpace, not Delphi Trim's <= #32 }
  for var C in pS do
    if not C.IsWhiteSpace then
      Exit(False);
  Result:= True;
end;

function JoinPath(const pDir, pChild: string): string;
begin
  { Join-Path: one separator between the two, whatever the folder ends in }
  if pDir = '' then
    Exit(pChild);
  Result:= IncludeTrailingPathDelimiter(pDir) + pChild;
end;

function IsLeaf(const pPath: string): Boolean;
begin
  Result:= (pPath <> '') and FileExists(pPath) and not DirectoryExists(pPath);
end;

class function TToolStep.Make(const pCaption, pPath, pWhyEmpty, pSetBy: string): TToolStep;
begin
  Result.Caption:= pCaption;
  Result.Path:= pPath;
  Result.WhyEmpty:= pWhyEmpty;
  Result.SetBy:= pSetBy;
end;

function DragLintSettingsPath: string;
begin
  var AppData:= GetEnvironmentVariable('APPDATA');
  Result:= if AppData <> '' then JoinPath(AppData, SETTINGS_SUBPATH) else '';
end;

function JsonValueText(pValue: TJSONValue): string;
begin
  if (pValue = nil) or (pValue is TJSONNull) then
    Exit('');
  if pValue is TJSONBool then
    Exit(if TJSONBool(pValue).AsBoolean then 'True' else 'False');
  if pValue is TJSONString then
    Exit(TJSONString(pValue).Value);
  Result:= pValue.ToJSON;
end;

function DragLintSetting(const pSettingsPath, pKey: string; out pWhySkipped: string): string;
begin
  Result:= '';
  if pSettingsPath = '' then
  begin
    pWhySkipped:= 'no %APPDATA%';
    Exit;
  end;
  if not IsLeaf(pSettingsPath) then
  begin
    pWhySkipped:= 'file not found';
    Exit;
  end;
  var Text: string;
  var Json: TJSONValue:= nil;
  try
    var Bytes:= TSourceFile.ReadAllBytes(pSettingsPath);
    var Enc: TEncoding:= nil;
    var Skip:= TEncoding.GetBufferEncoding(Bytes, Enc, TEncoding.UTF8);
    Text:= Enc.GetString(Bytes, Skip, Length(Bytes) - Skip);
    if not IsBlank(Text) then
      Json:= TJSONValue.ParseJSONValue(Text, False, True);
  except
    { the PS catch is untyped: a read, decode or parse failure all read as 'unreadable' }
    on E: Exception do
    begin
      pWhySkipped:= 'unreadable';
      Exit;
    end;
  end;
  try
    pWhySkipped:= Format('no "%s" key', [pKey]);
    if (Json is not TJSONObject) then
      Exit;
    for var Pair in TJSONObject(Json) do
      if SameText(Pair.JsonString.Value, pKey) then
      begin
        Result:= JsonValueText(Pair.JsonValue);
        Break;
      end;
    if Result <> '' then
      pWhySkipped:= '';
  finally
    Json.Free;
  end;
end;

function ResolveChartTool(const pWhat, pParamName, pExplicit: string; const pSteps: TArray<TToolStep>;
  const pHint: string): string;
begin
  if pExplicit <> '' then
  begin
    var X:= ExpandFileName(pExplicit);
    if IsLeaf(X) then
      Exit(X);
    raise EChartsTool.CreateFmt('%s not found: -%s %s does not exist (%s)', [pWhat, pParamName, pExplicit, X]);
  end;
  var Looked: TArray<string>:= [Format('-%s (not given)', [pParamName])];
  for var S in pSteps do
  begin
    if S.Path <> '' then
    begin
      var X:= ExpandFileName(S.Path);
      if IsLeaf(X) then
        Exit(X);
      if S.SetBy <> '' then
        raise EChartsTool.CreateFmt('%s not found: %s names %s, which does not exist (%s) -- fix or remove it',
          [pWhat, S.SetBy, S.Path, X]);
      Looked:= Looked + [Format('%s %s (does not exist)', [S.Caption, S.Path])];
    end
    else
      Looked:= Looked + [Format('%s (%s)', [S.Caption, S.WhyEmpty])];
  end;
  for var K:= 0 to Length(Looked) - 1 do
    Looked[K]:= Format('%d) %s', [K + 1, Looked[K]]);
  raise EChartsToolAbsent.CreateFmt('%s not found. Looked, in order: %s. %s', [pWhat, string.Join('; ', Looked), pHint]);
end;

function DotOnPath: string;
begin
  for var Dir in GetEnvironmentVariable('PATH').Split([PATH_LIST_SEP]) do
  begin
    if Trim(Dir) = '' then
      Continue;
    var Candidate:= JoinPath(Dir, DOT_EXE);
    if IsLeaf(Candidate) then
      Exit(Candidate);
  end;
  Result:= '';
end;

{ The value of an environment variable; for ProgramFiles the 64-bit folder, whatever this program is. }
function EnvPart(const AName: string): string;
const
  OWN_PROGRAMS   = 'ProgramFiles';
  PROGRAMS_64BIT = 'ProgramW6432';
begin
  Result:= if SameText(AName, OWN_PROGRAMS) then GetEnvironmentVariable(PROGRAMS_64BIT) else '';
  if Result = '' then Result:= GetEnvironmentVariable(AName);
end;

{ Each %NAME% part of APath replaced by that environment variable's value; a part whose variable
  is not set (or a lone %) stays as written, so the step names a path that does not exist. }
function ExpandEnvParts(const APath: string): string;
begin
  Result:= '';
  var Rest:= APath;
  var Open:= Pos('%', Rest);
  while Open > 0 do
  begin
    var Close:= Pos('%', Rest, Open + 1);
    if Close = 0 then Break;
    var Value:= EnvPart(Copy(Rest, Open + 1, Close - Open - 1));
    if Value = '' then
    begin
      Result:= Result + Copy(Rest, 1, Close - 1);  // dl:ok concat-in-loop@2642 -- REVIEWED 2026-12-05 TAILS167: one pass per %NAME% part of a dot.exe path (one or two); a builder would cost more than it saves
      Delete(Rest, 1, Close - 1);
    end
    else
    begin
      Result:= Result + Copy(Rest, 1, Open - 1) + Value;
      Delete(Rest, 1, Close);
    end;
    Open:= Pos('%', Rest);
  end;
  Result:= Result + Rest;
end;

function ResolveGraphvizDot(const pExplicit, pSettingsPath, pChartsRoot, pScriptDir, pSharedDefault: string): string;
begin
  var Why: string;
  var SetValue:= DragLintSetting(pSettingsPath, DOT_SETTING_KEY, Why);
  var App:= ExpandFileName(JoinPath(pChartsRoot, '..'));
  var OnPath:= DotOnPath;
  var SettingsName:= if pSettingsPath <> '' then 'settings ' + pSettingsPath else 'settings.json';
  var HintFile:= if pSettingsPath <> '' then pSettingsPath else 'settings.json';
  Result:= ResolveChartTool('Graphviz dot', 'Dot', pExplicit, [
    TToolStep.Make('$env:' + DOT_ENV_VAR, GetEnvironmentVariable(DOT_ENV_VAR), 'not set', '$env:' + DOT_ENV_VAR),
    TToolStep.Make(SettingsName + ' "dot"', SetValue, Why, Format('settings.json %s key "dot"', [pSettingsPath])),
    TToolStep.Make('beside the scripts', JoinPath(pScriptDir, GRAPHVIZ_DOT_SUBPATH), ''),
    TToolStep.Make('installed v2', ExpandFileName(JoinPath(pScriptDir, '..\' + GRAPHVIZ_DOT_SUBPATH)), ''),
    TToolStep.Make('installed', JoinPath(App, GRAPHVIZ_DOT_SUBPATH), ''),
    TToolStep.Make('dot.exe on PATH', OnPath, 'not on PATH'),
    TToolStep.Make('Graphviz default install', ExpandEnvParts(pSharedDefault), ''),
    TToolStep.Make('Graphviz default install, 32-bit', ExpandEnvParts(SHARED_DOT_DEFAULT_X86), '')],
    Format('Pass -Dot, set %s, or add "dot" to %s.', [DOT_ENV_VAR, HintFile]));
end;

function CloneDb(const pPath, pCloneRoot: string; out pNote: string): string;
begin
  pNote:= '';
  if IsBlank(pPath) then
    raise EChartsTool.Create('Get-CloneDb: no database path given');
  var Root:= ExpandFileName(pCloneRoot);
  if not (FileExists(pPath) or DirectoryExists(pPath)) then
    raise EChartsTool.CreateFmt('database not found: %s (clones live in %s)', [pPath, Root]);
  var Full:= ExpandFileName(pPath);
  if not Full.EndsWith(SQLITE_EXT, True) then
    raise EChartsTool.Create('refusing a database whose name does not end in .sqlite: ' + Full + ' -- the clone root keeps ' +
      'history copies (*.sqlite.pre-1.10, *.sqlite.pre-1.9, *.sqlite.pre-1.19, *.sqlite.pre-1.18, *.sqlite.pre-reindex-0530) beside the live clones, and ' +
      'they answer with an OLDER parse. Point at the *.sqlite clone itself.');
  if Full.StartsWith(Root + PathDelim, True) then
    Exit(Full);
  if GetEnvironmentVariable(ALLOW_LIVE_DB_ENV_VAR) = ALLOW_LIVE_ON then
  begin
    pNote:= Format('  NOTE: %s=1 -- using a NON-CLONE database: %s', [ALLOW_LIVE_DB_ENV_VAR, Full]);
    Exit(Full);
  end;
  raise EChartsTool.Create('refusing a non-clone database: ' + Full + ' -- charts run against the clones in ' + Root + '. ' +
    'A live DB can be re-indexed mid-run, so an asserted count would not be reproducible; ' +
    'the clones (v=1.20.0-alpha / r=1.11.0-alpha) freeze it. Set ' + ALLOW_LIVE_DB_ENV_VAR + '=1 ' +
    'to override deliberately.');
end;

end.
