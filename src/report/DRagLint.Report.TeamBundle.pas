unit DRagLint.Report.TeamBundle;

{ The result bundle of one project at one revision: what `team-export` writes and `team-site` reads.

  One zip, <store>\<project>\<revision>.zip (an export that names a branch: <revision>~<branch>.zip), with
    bundle.json     who and what: project, revision, branch, commit time, engine version, rule set and configuration
    findings.jsonl  one finding per line: rule, severity, relative path, line, message, fingerprint, state
    metrics.jsonl   the `metrics --save` line, with relative paths and the commit time
    coverage.json   totals of an imported coverage report; absent without one
  Nothing in a bundle names the machine or a person: paths are relative to the fingerprint root, a path outside it keeps
  its file name only, messages are scrubbed of full paths, and an author is there only when the export asked for it.
  A re-run for the same revision replaces its own file by a rename, so several build machines can share a plain folder.
  An entry name inside a zip is never used as a file name. }

interface

uses
  System.SysUtils;

const
  /// <summary>The schema name in bundle.json; a reader refuses any other.</summary>
  TEAM_BUNDLE_SCHEMA = 'team-bundle/1';
  /// <summary>The extension of a bundle file.</summary>
  TEAM_BUNDLE_EXT = '.zip';
  /// <summary>The folder a file outside the root is shown in.</summary>
  TEAM_OUTSIDE = '(outside)/';

type
  /// <summary>A bundle could not be written.</summary>
  ETeamBundle = class(Exception);

  /// <summary>One finding of a bundle.</summary>
  TTeamFinding = record
    /// <summary>The rule id.</summary>
    Rule: string;
    /// <summary>error, warning, info or hint.</summary>
    Severity: string;
    /// <summary>The file, relative to the root, with forward slashes (TeamPath).</summary>
    Path: string;
    /// <summary>The 1-based line.</summary>
    Line: Integer;
    /// <summary>The message (TeamText); '' when the export left the messages out.</summary>
    Message: string;
    /// <summary>The portable fingerprint (TBaseline, version 2).</summary>
    Fingerprint: string;
    /// <summary>True for a finding a dl:ok marker or an ignore directive accepts.</summary>
    Accepted: Boolean;
  end;

  /// <summary>The totals of an imported coverage report.</summary>
  TTeamCoverage = record
    /// <summary>False when the bundle holds no coverage.</summary>
    HasData: Boolean;
    /// <summary>Lines that ran.</summary>
    LinesCovered: Integer;
    /// <summary>Lines counted.</summary>
    LinesTotal: Integer;
    /// <summary>Routines the report names.</summary>
    Routines: Integer;
    /// <summary>Those of them with a line that ran.</summary>
    RoutinesCovered: Integer;
  end;

  /// <summary>One bundle.</summary>
  TTeamBundle = record
    /// <summary>The project name.</summary>
    Project: string;
    /// <summary>The revision: the full id of the version control tool, or the text the export was given.</summary>
    Revision: string;
    /// <summary>The branch the export named; '' for none.</summary>
    Branch: string;
    /// <summary>The commit time, UTC, as yyyy-mm-ddThh:nn:ssZ.</summary>
    CommitTime: string;
    /// <summary>The commit author; '' unless the export asked for it.</summary>
    Author: string;
    /// <summary>The engine version.</summary>
    EngineVersion: string;
    /// <summary>A digest of the rules that ran.</summary>
    RuleSet: string;
    /// <summary>How many rules ran.</summary>
    RuleCount: Integer;
    /// <summary>A digest of the lint configuration.</summary>
    ConfigDigest: string;
    /// <summary>False when the run had no library index (fewer findings can be made then).</summary>
    HasLibrary: Boolean;
    /// <summary>2.2 LSPLINT: the call edges the findings were made with, dl or dl+lsp; '' in a bundle from before 2.2
    /// (every edge then was a DL edge).</summary>
    EdgeMode: string;
    /// <summary>2.2 LSPLINT: the facts coverage (percent) of EdgeMode; -1 when the bundle records none.</summary>
    FactsCoverage: Integer;
    /// <summary>True when the working copy differed from the revision.</summary>
    LocalChanges: Boolean;
    /// <summary>The findings, sorted by path, line, rule and fingerprint.</summary>
    Findings: TArray<TTeamFinding>;
    /// <summary>The metrics.jsonl line.</summary>
    MetricsLine: string;
    /// <summary>The coverage totals.</summary>
    Coverage: TTeamCoverage;
    /// <summary>A number of the metrics line's total, for example body_loc.</summary>
    /// <param name="pMember">The JSON member of the total row.</param>
    /// <returns>The number; 0 when the line or the member is missing.</returns>
    function MetricTotal(const pMember: string): Integer;
  end;

/// <summary>The path of a file as a bundle shows it.</summary>
/// <param name="pPath">A full path; '' stays ''.</param>
/// <param name="pRoot">The fingerprint root, a full folder path.</param>
/// <returns>The path relative to pRoot with forward slashes and its own case; for a file outside pRoot
/// TEAM_OUTSIDE plus the file name, because the folders above the root can name a person or a machine.</returns>
function TeamPath(const pPath, pRoot: string): string;

/// <summary>A message without full paths.</summary>
/// <param name="pText">The message of a finding.</param>
/// <param name="pRoot">The fingerprint root.</param>
/// <returns>pText with every path under pRoot made relative, every other full path cut to its last name, and a
/// user's profile folder written as "~".</returns>
/// <remarks>
/// Pure: the same message in two checkouts gives the same text.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.TeamExport.BundleFindings (DRagLint.CLI.TeamExport.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Replace/4, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.StringReplace, System.SysUtils.TStringHelper.Replace/2</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Replace"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TeamText(const pText, pRoot: string): string;

/// <summary>A file name made from a project, branch or revision name.</summary>
/// <param name="pName">Any text.</param>
/// <returns>pName when it only holds A-Z a-z 0-9 '-' '_' '.' and does not start or end with a dot; else the other
/// characters replaced by '_' plus a short hash, so two names never share a file.</returns>
function TeamFileName(const pName: string): string;

/// <summary>Where a bundle belongs in a store.</summary>
/// <param name="pStore">The store folder.</param>
/// <param name="pBundle">The bundle; Project, Branch and Revision are read.</param>
/// <returns>The full path of its zip.</returns>
function TeamBundlePath(const pStore: string; const pBundle: TTeamBundle): string;

/// <summary>Writes a bundle into the store; an earlier one of the same project, branch and revision is replaced.</summary>
/// <param name="pStore">The store folder; it is created when it does not exist.</param>
/// <param name="pBundle">The bundle.</param>
/// <returns>The path written.</returns>
/// <exception cref="ETeamBundle">The folder or the file cannot be written; an earlier bundle is then unchanged.</exception>
/// <remarks>
/// Written beside its target under a temporary name and renamed, so a reader never sees half a file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.TeamExport.ExportTeamBundle (DRagLint.CLI.TeamExport.pas)</para>
/// <para>Calls: DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.Report.TeamBundle.RenameOver, DRagLint.Report.TeamBundle.TeamBundlePath, DRagLint.Report.TeamBundle.WriteZip, System.SysUtils.DeleteFile, System.SysUtils.Exception.CreateFmt, System.SysUtils.Exception.RaiseOuterException, System.SysUtils.ExtractFileDir, System.SysUtils.TGUIDHelper.NewGuid</para>
/// <para>Returns: TeamBundlePath(pStore, pBundle)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
/// <seealso cref="DRagLint.Report.TeamBundle.RenameOver"/>
/// <seealso cref="DRagLint.Report.TeamBundle.TeamBundlePath"/>
/// <seealso cref="DRagLint.Report.TeamBundle.WriteZip"/>
/// <seealso cref="System.SysUtils.DeleteFile"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SaveTeamBundle(const pStore: string; const pBundle: TTeamBundle): string;

/// <summary>Reads a bundle.</summary>
/// <param name="pPath">The zip.</param>
/// <param name="pHeaderOnly">True reads bundle.json only.</param>
/// <param name="pBundle">The bundle on success.</param>
/// <param name="pError">Why not; '' on success.</param>
/// <returns>False when the file is no zip, lacks a part, or is not a TEAM_BUNDLE_SCHEMA bundle.</returns>
function LoadTeamBundle(const pPath: string; pHeaderOnly: Boolean; out pBundle: TTeamBundle; out pError: string): Boolean;

implementation

uses
  DRagLint.Core.DirWalk,
  Winapi.Windows, System.Classes, System.JSON, System.IOUtils, System.Zip, System.Hash, System.StrUtils, System.RegularExpressions, DRagLint.Core.NameRegEx,
  System.Generics.Collections, System.Generics.Defaults;

const
  LF = #10;
  SLASH = '/';
  ENTRY_BUNDLE = 'bundle.json';
  ENTRY_FINDINGS = 'findings.jsonl';
  ENTRY_METRICS = 'metrics.jsonl';
  ENTRY_COVERAGE = 'coverage.json';
  COVERAGE_SCHEMA = 'coverage-summary/1';
  STATE_OPEN = 'open';
  STATE_ACCEPTED = 'ok-marker';
  NAME_HASH_CHARS = 8;
  { the rename is tried again while a reader or a virus scanner holds the old file }
  RENAME_TRIES = 20;
  RENAME_WAIT_MS = 100;
  { a profile folder with its user name; then any other full path up to its last name }
  RE_PROFILE = '(?i)(?<![A-Za-z0-9])[A-Z]:[\\/]+(?:Users|Documents and Settings)[\\/]+[^\\/:*?"<>|\r\n'',;)]+';
  RE_FULL_PATH = '(?<![A-Za-z0-9])(?:[A-Za-z]:[\\/]+|\\\\[^\\/:*?"<>|\s]+[\\/]+)(?:[^\\/:*?"<>|\r\n'']+[\\/]+)*';
  RE_UNDER_PROFILE = '~[\\/]+(?:[^\\/:*?"<>|\r\n'']+[\\/]+)*';
  RE_PLAIN_NAME = '^[A-Za-z0-9_-](?:[A-Za-z0-9._-]*[A-Za-z0-9_-])?$';
  RE_DEVICE_NAME = '(?i)^(?:con|prn|aux|nul|com[0-9]|lpt[0-9])(?:\.|$)';

function TeamPath(const pPath, pRoot: string): string;
begin
  if pPath = '' then
    Exit('');
  var Full:= ExpandFileName(pPath.Replace(SLASH, '\'));
  var Root:= IncludeTrailingPathDelimiter(pRoot);
  Result:= if (pRoot <> '') and StartsText(Root, Full) then Full.Substring(Length(Root)).Replace('\', SLASH)
    else TEAM_OUTSIDE + ExtractFileName(Full);
end;

function TeamText(const pText, pRoot: string): string;
begin
  Result:= pText;
  if pRoot <> '' then
  begin
    var Root:= IncludeTrailingPathDelimiter(pRoot);
    Result:= StringReplace(Result, Root, '', [rfReplaceAll, rfIgnoreCase]);
    Result:= StringReplace(Result, Root.Replace('\', SLASH), '', [rfReplaceAll, rfIgnoreCase]);
  end;
  Result:= TRegEx.Replace(Result, RE_PROFILE, '~');
  Result:= TRegEx.Replace(Result, RE_UNDER_PROFILE, '~' + SLASH);
  Result:= TRegEx.Replace(Result, RE_FULL_PATH, '');
end;

function TeamFileName(const pName: string): string;
begin
  if TRegEx.IsMatch(pName, RE_PLAIN_NAME) and not TRegEx.IsMatch(pName, RE_DEVICE_NAME) then
    Exit(pName);
  Result:= 'n_' + TRegEx.Replace(pName, '[^A-Za-z0-9_-]', '_') + '-' +
    THashSHA2.GetHashString(pName).Substring(0, NAME_HASH_CHARS);
end;

function TeamBundlePath(const pStore: string; const pBundle: TTeamBundle): string;
begin
  var Name:= TeamFileName(pBundle.Revision);
  if pBundle.Branch <> '' then
    Name:= Name + '~' + TeamFileName(pBundle.Branch);
  Result:= TPath.Combine(TPath.Combine(pStore, TeamFileName(pBundle.Project)), Name + TEAM_BUNDLE_EXT);
end;

function CoverageJson(const pCoverage: TTeamCoverage): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', COVERAGE_SCHEMA);
    Root.AddPair('lines_covered', TJSONNumber.Create(pCoverage.LinesCovered));
    Root.AddPair('lines_total', TJSONNumber.Create(pCoverage.LinesTotal));
    Root.AddPair('routines', TJSONNumber.Create(pCoverage.Routines));
    Root.AddPair('routines_covered', TJSONNumber.Create(pCoverage.RoutinesCovered));
    Result:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function BundleJson(const pBundle: TTeamBundle): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', TEAM_BUNDLE_SCHEMA);
    Root.AddPair('project', pBundle.Project);
    Root.AddPair('revision', pBundle.Revision);
    Root.AddPair('branch', pBundle.Branch);
    Root.AddPair('commit_time', pBundle.CommitTime);
    if pBundle.Author <> '' then
      Root.AddPair('author', pBundle.Author);
    Root.AddPair('local_changes', TJSONBool.Create(pBundle.LocalChanges));
    Root.AddPair('engine_version', pBundle.EngineVersion);
    Root.AddPair('rule_set', pBundle.RuleSet);
    Root.AddPair('rule_count', TJSONNumber.Create(pBundle.RuleCount));
    Root.AddPair('config_digest', pBundle.ConfigDigest);
    Root.AddPair('library_index', TJSONBool.Create(pBundle.HasLibrary));
    if pBundle.EdgeMode <> '' then { 2.2 LSPLINT: pr-report --previous compares like with like }
    begin
      Root.AddPair('edge_mode', pBundle.EdgeMode);
      Root.AddPair('facts_coverage', TJSONNumber.Create(pBundle.FactsCoverage));
    end;
    Result:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function FindingJson(const pFinding: TTeamFinding): string;
begin
  var Row:= TJSONObject.Create;
  try
    Row.AddPair('rule', pFinding.Rule);
    Row.AddPair('severity', pFinding.Severity);
    Row.AddPair('path', pFinding.Path);
    Row.AddPair('line', TJSONNumber.Create(pFinding.Line));
    if pFinding.Message <> '' then
      Row.AddPair('message', pFinding.Message);
    Row.AddPair('fingerprint', pFinding.Fingerprint);
    Row.AddPair('state', if pFinding.Accepted then STATE_ACCEPTED else STATE_OPEN);
    Result:= Row.ToJSON;
  finally
    Row.Free;
  end;
end;

function CompareFindings(const pLeft, pRight: TTeamFinding): Integer;
begin
  Result:= CompareStr(pLeft.Path, pRight.Path);
  if Result = 0 then
    Result:= pLeft.Line - pRight.Line;
  if Result = 0 then
    Result:= CompareStr(pLeft.Rule, pRight.Rule);
  if Result = 0 then
    Result:= CompareStr(pLeft.Fingerprint, pRight.Fingerprint);
end;

function FindingLines(const pFindings: TArray<TTeamFinding>): string;
begin
  var Sorted:= Copy(pFindings);
  TArray.Sort<TTeamFinding>(Sorted, TComparer<TTeamFinding>.Construct(CompareFindings));
  var SB:= TStringBuilder.Create;
  try
    for var Finding in Sorted do
      SB.Append(FindingJson(Finding)).Append(LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure WriteZip(const pPath: string; const pBundle: TTeamBundle);

  procedure Put(pZip: TZipFile; const pEntry, pText: string);
  begin
    pZip.Add(TEncoding.UTF8.GetBytes(pText), pEntry);
  end;

begin
  var Zip:= TZipFile.Create;
  try
    Zip.Open(pPath, zmWrite);
    Put(Zip, ENTRY_BUNDLE, BundleJson(pBundle));
    Put(Zip, ENTRY_FINDINGS, FindingLines(pBundle.Findings));
    Put(Zip, ENTRY_METRICS, pBundle.MetricsLine + LF);
    if pBundle.Coverage.HasData then
      Put(Zip, ENTRY_COVERAGE, CoverageJson(pBundle.Coverage));
    Zip.Close;
  finally
    Zip.Free;
  end;
end;

{ renames pFrom over pTo; '' on success, else the reason }
function RenameOver(const pFrom, pTo: string): string;
begin
  Result:= '';
  for var Attempt:= 1 to RENAME_TRIES do
  begin
    if MoveFileEx(PChar(pFrom), PChar(pTo), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      Exit('');
    Result:= SysErrorMessage(GetLastError);
    Sleep(RENAME_WAIT_MS);
  end;
end;

function SaveTeamBundle(const pStore: string; const pBundle: TTeamBundle): string;
begin
  Result:= TeamBundlePath(pStore, pBundle);
  var Temp:= Result + '.' + TGUID.NewGuid.ToString.Trim(['{', '}']) + '.tmp';
  try
    CreateFolderIfMissing(ExtractFileDir(Result));
    WriteZip(Temp, pBundle);
  except
    on E: Exception do
    begin
      System.SysUtils.DeleteFile(Temp);
      Exception.RaiseOuterException(ETeamBundle.CreateFmt('cannot write %s: %s', [Result, E.Message]));
    end;
  end;
  var Why:= RenameOver(Temp, Result);
  if Why <> '' then
  begin
    System.SysUtils.DeleteFile(Temp);
    raise ETeamBundle.CreateFmt('cannot replace %s: %s', [Result, Why]);
  end;
end;

{ ---- reading ---- }

function ReadEntry(pZip: TZipFile; const pEntry: string; out pText: string): Boolean;
begin
  pText:= '';
  Result:= pZip.IndexOf(pEntry) >= 0;
  if not Result then
    Exit;
  var Bytes: TBytes;
  pZip.Read(pEntry, Bytes);
  pText:= TEncoding.UTF8.GetString(Bytes);
end;

{ pText as a JSON object the caller frees; raises when it is none }
function ParseObject(const pText, pWhat: string): TJSONObject;
begin
  var Value:= TJSONObject.ParseJSONValue(pText);
  if Value is TJSONObject then
    Exit(TJSONObject(Value));
  Value.Free;
  raise ETeamBundle.Create(pWhat + ' is not valid');
end;

procedure ParseHeader(const pText: string; var pBundle: TTeamBundle);
begin
  var Root:= ParseObject(pText, ENTRY_BUNDLE);
  try
    var Schema:= Root.GetValue<string>('schema', '');
    if Schema <> TEAM_BUNDLE_SCHEMA then
      raise ETeamBundle.CreateFmt('its schema is "%s", this engine reads "%s"', [Schema, TEAM_BUNDLE_SCHEMA]);
    pBundle.Project:= Root.GetValue<string>('project', '');
    pBundle.Revision:= Root.GetValue<string>('revision', '');
    pBundle.Branch:= Root.GetValue<string>('branch', '');
    pBundle.CommitTime:= Root.GetValue<string>('commit_time', '');
    pBundle.Author:= Root.GetValue<string>('author', '');
    pBundle.LocalChanges:= Root.GetValue<Boolean>('local_changes', False);
    pBundle.EngineVersion:= Root.GetValue<string>('engine_version', '');
    pBundle.RuleSet:= Root.GetValue<string>('rule_set', '');
    pBundle.RuleCount:= Root.GetValue<Integer>('rule_count', 0);
    pBundle.ConfigDigest:= Root.GetValue<string>('config_digest', '');
    pBundle.HasLibrary:= Root.GetValue<Boolean>('library_index', True);
    pBundle.EdgeMode:= Root.GetValue<string>('edge_mode', '');
    pBundle.FactsCoverage:= Root.GetValue<Integer>('facts_coverage', -1);
  finally
    Root.Free;
  end;
  if (pBundle.Project = '') or (pBundle.Revision = '') or (pBundle.CommitTime = '') then
    raise ETeamBundle.Create(ENTRY_BUNDLE + ' names no project, revision or commit time');
end;

function ParseFinding(const pLine: string): TTeamFinding;
begin
  var Row:= ParseObject(pLine, ENTRY_FINDINGS);
  try
    Result.Rule:= Row.GetValue<string>('rule', '');
    Result.Severity:= Row.GetValue<string>('severity', '');
    Result.Path:= Row.GetValue<string>('path', '');
    Result.Line:= Row.GetValue<Integer>('line', 0);
    Result.Message:= Row.GetValue<string>('message', '');
    Result.Fingerprint:= Row.GetValue<string>('fingerprint', '');
    Result.Accepted:= Row.GetValue<string>('state', STATE_OPEN) = STATE_ACCEPTED;
  finally
    Row.Free;
  end;
end;

procedure ParseFindings(const pText: string; var pBundle: TTeamBundle);
begin
  var List:= TList<TTeamFinding>.Create;
  try
    for var Line in pText.Split([LF]) do
      if Trim(Line) <> '' then
        List.Add(ParseFinding(Line));
    pBundle.Findings:= List.ToArray;
  finally
    List.Free;
  end;
end;

procedure ParseCoverage(const pText: string; var pBundle: TTeamBundle);
begin
  var Root:= ParseObject(pText, ENTRY_COVERAGE);
  try
    pBundle.Coverage.LinesCovered:= Root.GetValue<Integer>('lines_covered', 0);
    pBundle.Coverage.LinesTotal:= Root.GetValue<Integer>('lines_total', 0);
    pBundle.Coverage.Routines:= Root.GetValue<Integer>('routines', 0);
    pBundle.Coverage.RoutinesCovered:= Root.GetValue<Integer>('routines_covered', 0);
    pBundle.Coverage.HasData:= pBundle.Coverage.LinesTotal > 0;
  finally
    Root.Free;
  end;
end;

function LoadTeamBundle(const pPath: string; pHeaderOnly: Boolean; out pBundle: TTeamBundle; out pError: string): Boolean;
begin
  pBundle:= Default(TTeamBundle);
  pError:= '';
  var Zip:= TZipFile.Create;
  try
    try
      Zip.Open(pPath, zmRead);
      var Text: string;
      if not ReadEntry(Zip, ENTRY_BUNDLE, Text) then
        raise ETeamBundle.Create('it holds no ' + ENTRY_BUNDLE);
      ParseHeader(Text, pBundle);
      if not pHeaderOnly then
      begin
        if not ReadEntry(Zip, ENTRY_FINDINGS, Text) then
          raise ETeamBundle.Create('it holds no ' + ENTRY_FINDINGS);
        ParseFindings(Text, pBundle);
        if ReadEntry(Zip, ENTRY_METRICS, Text) then
          pBundle.MetricsLine:= Trim(Text);
        if ReadEntry(Zip, ENTRY_COVERAGE, Text) then
          ParseCoverage(Text, pBundle);
      end;
    except
      on E: Exception do
        pError:= E.Message;
    end;
  finally
    Zip.Free;
  end;
  Result:= pError = '';
end;

function TTeamBundle.MetricTotal(const pMember: string): Integer;
begin
  Result:= 0;
  var Line:= TJSONObject.ParseJSONValue(MetricsLine);
  try
    if Line is TJSONObject then
      Result:= Line.GetValue<Integer>('total.' + pMember, 0);
  finally
    Line.Free;
  end;
end;

end.
