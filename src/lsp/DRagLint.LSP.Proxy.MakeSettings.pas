unit DRagLint.LSP.Proxy.MakeSettings;

{ 2.16 LSP316 -- the settings of a project that has no `.delphilsp.json`, made from its .dproj, in memory only.

  WHAT DELPHILSP NEEDS (measured 2026-12-31 against bin64\DelphiLSP.exe 37.0, one field of a file RAD Studio wrote
  left out at a time): `project`, `dllname` and `dccOptions`. Without any one of them it answers nothing at all.
  `browsingPaths` adds the documentation text to a hover. The other fields changed no answer.

  WHERE dccOptions COME FROM. RAD Studio takes them from the DCC task of its own CodeGear.Delphi.Targets: the
  command line of the compiler, with -LU<packages> behind it. So msbuild is asked for that same command line. The task
  is given a text file in place of the compiler (DCC_ToolExe): it logs the line, and then Windows refuses to start the
  file (MSB6003). So no program gets these arguments, nothing is compiled and no file of the project is written: only the
  targets ResolveFiles and _PasCoreCompile run. Never put a real program there, however harmless it looks:
  hostname.exe takes an argument as the new name of the PC. }

interface

uses
  System.SysUtils;

type
  /// <summary>msbuild did not end within the limit: a busy PC, no fault of the project.</summary>
  EMakeTimeout = class(Exception);

  /// <summary>What a .dproj says about its files.</summary>
  TProjectMembers = record
    /// <summary>The main source (.dpr / .dpk), full path; '' when the file cannot be read.</summary>
    MainSource: string;
    /// <summary>The units, full paths, in the order of the file.</summary>
    Units: TArray<string>;
    /// <summary>The packages it refers to (`rtl.dcp` = rtl), in the order of the file.</summary>
    Packages: TArray<string>;
  end;

/// <summary>Reads the main source, the units and the packages of a project.</summary>
/// <param name="pProject">The .dproj, full path.</param>
/// <returns>The members. A name with an msbuild macro is left out.</returns>
/// <exception cref="Exception">The file cannot be read.</exception>
function ReadProjectMembers(const pProject: string): TProjectMembers;

/// <summary>Why msbuild is not run on a project: something of its own would run with it.</summary>
/// <param name="pProject">The .dproj, full path. The files it imports from its own folders are read too.</param>
/// <returns>The reason; '' when only the targets of RAD Studio run.</returns>
/// <remarks>Opening a unit in an editor must not start a program that a project file names. A target that hangs on a
/// step of a real build only (Build, PreBuildEvent, ...) does not run here and is no reason.</remarks>
function OwnStepOf(const pProject: string): string;

/// <summary>The compiler options in an msbuild log.</summary>
/// <param name="pLog">The text of the log.</param>
/// <returns>The options without the program and without the main source behind them; '' when there is no such line.</returns>
function OptionsInLog(const pLog: string): string;

/// <summary>A path as RAD Studio writes it into the settings: file:///C%3A/My%20Folder/a.pas.</summary>
/// <param name="pPath">Full path.</param>
/// <returns>The address.</returns>
function SettingsUri(const pPath: string): string;

/// <summary>The `settings` object DelphiLSP gets for a project, made from its .dproj.</summary>
/// <param name="pProject">The .dproj, full path.</param>
/// <param name="pWhyNot">Why there are none; '' when there are.</param>
/// <returns>JSON text; '' when they cannot be made.</returns>
/// <exception cref="EMakeTimeout">msbuild did not end in time; a later call may succeed.</exception>
/// <remarks>Runs msbuild, about a second, at most MAKE_LIMIT_MS. Writes only into a folder of its own under %TEMP%, which it
/// deletes. For the platform and configuration the .dproj names as active; Win32 and Win64 only. Any thread.</remarks>
function MakeProjectSettings(const pProject: string; out pWhyNot: string): string;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Windows,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  DRagLint.Core.JobObject,
  DRagLint.Core.NameRegEx,
  DRagLint.Core.StudioEnv,
  DRagLint.Project.DefineProfile,
  DRagLint.Project.Resolver;

const
  MAKE_LIMIT_MS = 20000;
  END_LIMIT_MS = 2000;
  { the text file in the compiler's place }
  STAND_IN = 'compiler-line.txt';
  TARGETS = 'ResolveFiles;_PasCoreCompile';
  { the steps of a real build; none of them runs with TARGETS }
  BUILD_STEPS: array[0..11] of string = ('Build', 'CoreBuild', 'Make', 'Clean', 'BeforeBuild', 'AfterBuild', 'PreBuildEvent', 'PreLinkEvent',
    'PostBuildEvent', 'ResourceBuild', 'BuildVersionResource', 'CreateDirectories');
  MAX_IMPORTS = 50;

{ The text of an attribute or element of a project file: XML entities, then msbuild's %xx. }
function Plain(const pText: string): string;
const
  { &amp; last: &amp;lt; is the text &lt; }
  ENTITIES: array[0..4, 0..1] of string = (('&lt;', '<'), ('&gt;', '>'), ('&quot;', '"'), ('&apos;', ''''), ('&amp;', '&'));
begin
  Result:= pText.Trim;
  for var I:= Low(ENTITIES) to High(ENTITIES) do Result:= Result.Replace(ENTITIES[I, 0], ENTITIES[I, 1]);
  for var Hit in TRegEx.Matches(pText, '%([0-9A-Fa-f]{2})') do
    Result:= Result.Replace(Hit.Value, Char(StrToInt('$' + Hit.Groups[1].Value)));
end;

function TextWithoutComments(const pFile: string): string;
begin
  Result:= TRegEx.Replace(TSourceFile.ReadAllText(pFile), '<!--.*?-->', '', [roSingleLine]);
end;

function ReadProjectMembers(const pProject: string): TProjectMembers;
var
  Dir: string;

  function Full(const pName: string): string;
  begin
    Result:= TPath.GetFullPath(TPath.Combine(Dir, Plain(pName)));
  end;

begin
  Result:= Default(TProjectMembers);
  Dir:= ExtractFilePath(pProject);
  var Text:= TextWithoutComments(pProject);
  var Main:= TRegEx.Match(Text, '<MainSource>([^<$]+\.dp[rk])\s*</MainSource>', [roIgnoreCase]);
  Result.MainSource:= if Main.Success then Full(Main.Groups[1].Value)
    else ChangeFileExt(pProject, if TFile.Exists(ChangeFileExt(pProject, '.dpk')) then '.dpk' else '.dpr');
  for var Hit in TRegEx.Matches(Text, '<DCCReference\s+Include="([^"$]+)"', [roIgnoreCase]) do
  begin
    var Name:= Hit.Groups[1].Value;
    if EndsText('.dcp', Name) then Result.Packages:= Result.Packages + [ChangeFileExt(ExtractFileName(Plain(Name)), '')]
    else if EndsText('.pas', Name) then Result.Units:= Result.Units + [Full(Name)];
  end;
end;

{ Why a target of a project file could run with TARGETS; '' = it cannot. pHead = the attributes. }
function TargetProblem(const pHead: string): string;
begin
  var Name:= TRegEx.Match(pHead, '\bName\s*=\s*["'']([^"'']*)', [roIgnoreCase]).Groups[1].Value;
  if TRegEx.IsMatch(Name, '^(_|Resolve|$)', [roIgnoreCase]) then Exit('it has its own target "' + Name + '", the name of a step of RAD Studio');
  for var Hook in TRegEx.Matches(pHead, '\b(?:Before|After)Targets\s*=\s*["'']([^"'']*)', [roIgnoreCase]) do
    for var Step in Hook.Groups[1].Value.Split([';']) do
      if (Step.Trim <> '') and not MatchText(Step.Trim, BUILD_STEPS) then
        Exit(Format('its target "%s" runs with %s', [Name, Step.Trim]));
  Result:= '';
end;

{ Why the text of one project file could run something of its own; '' = it cannot. }
function TextProblem(const pText: string): string;
const
  { TreatAsLocalProperty and UsingTask could put a program or a task of the project in the place of ours }
  REFUSED: array[0..3, 0..1] of string = (
    ('<Project\b[^>]*\bInitialTargets\s*=', 'it has InitialTargets'),
    ('<Project\b[^>]*\bTreatAsLocalProperty\s*=', 'it has TreatAsLocalProperty'),
    ('<UsingTask\b', 'it brings a build task of its own (UsingTask)'),
    ('<\w*DependsOn\w*[\s>]', 'it changes the steps of the build (DependsOn)'));
begin
  for var I:= Low(REFUSED) to High(REFUSED) do
    if TRegEx.IsMatch(pText, REFUSED[I, 0], [roIgnoreCase]) then Exit(REFUSED[I, 1]);
  Result:= '';
  for var Step in TRegEx.Matches(pText, '<Target\b([^>]*)>', [roIgnoreCase]) do
    if Result = '' then Result:= TargetProblem(Step.Groups[1].Value);
end;

function OwnStepOf(const pProject: string): string;
var
  Seen: TArray<string>;

  function Check(const pFile: string): string;
  begin
    if MatchText(pFile, Seen) or not TFile.Exists(pFile) then Exit('');
    if Length(Seen) >= MAX_IMPORTS then Exit('it imports too many files');
    Seen:= Seen + [pFile];
    var Text:= TextWithoutComments(pFile);
    Result:= TextProblem(Text);
    if Result <> '' then Exit;
    for var Hit in TRegEx.Matches(Text, '<Import\b[^>]*\bProject\s*=\s*["'']([^"'']*)', [roIgnoreCase]) do
    begin
      var Name:= Plain(Hit.Groups[1].Value);
      { RAD Studio's own files, and the user's own of this PC }
      if (StartsText('$(BDS)\', Name) or StartsText('$(APPDATA)\Embarcadero\', Name)) and not Name.Contains('..') then Continue;
      Name:= Name.Replace('$(MSBuildProjectName)', ChangeFileExt(ExtractFileName(pProject), ''), [rfReplaceAll, rfIgnoreCase])
        .Replace('$(MSBuildProjectDirectory)', ExcludeTrailingPathDelimiter(ExtractFilePath(pProject)), [rfReplaceAll, rfIgnoreCase])
        .Replace('$(MSBuildThisFileDirectory)', ExtractFilePath(pFile), [rfReplaceAll, rfIgnoreCase]);
      if Name.Contains('$(') or Name.Contains('*') then Exit('it imports ' + Name + ', whose content is not known here');
      Result:= Check(TPath.GetFullPath(TPath.Combine(ExtractFilePath(pFile), Name)));
      if Result <> '' then Exit(Result + ' (in ' + ExtractFileName(Name) + ')');
    end;
    Result:= '';
  end;

begin
  Seen:= nil;
  Result:= Check(pProject);
end;

function OptionsInLog(const pLog: string): string;
begin
  { `  C:\Temp folder\compiler-line.txt -$O- ... -NO.\Win64\Debug "My App.dpr"` }
  var Hit:= TRegEx.Match(pLog, '^[^\r\n]*?\\' + TRegEx.Escape(STAND_IN) + '"?\s+(-.*?)\s+(?:"[^"\r\n]*"|[^\s"]+)\s*$', [roMultiLine, roIgnoreCase]);
  Result:= if Hit.Success then Hit.Groups[1].Value else '';
end;

function SettingsUri(const pPath: string): string;
const
  { no letters of a name: what RFC 3986 leaves unescaped in an address, and the slash (the _ stands first for the guard of names, DLT.V311refact.Names) }
  PLAIN_CHARS = ['_', '-', '.', '~', '/', '0'..'9', 'A'..'Z', 'a'..'z'];
begin
  var Parts: TArray<string>:= nil;
  SetLength(Parts, Length(pPath));
  for var I:= 0 to High(Parts) do
  begin
    var C: Char:= if pPath.Chars[I] = '\' then '/' else pPath.Chars[I];
    { a letter outside ASCII stays as it is }
    Parts[I]:= if (C > #127) or CharInSet(C, PLAIN_CHARS) then C else '%' + IntToHex(Ord(C), 2);
  end;
  Result:= 'file:///' + string.Join('', Parts);
end;

{ The first error msbuild wrote, for the message; '' when it wrote none. }
function FirstError(const pLog: string): string;
begin
  var Hit:= TRegEx.Match(pLog, '\berror\s+\w+\s*:\s*([^\r\n]+)', [roIgnoreCase]);
  Result:= if Hit.Success then Hit.Groups[1].Value.Trim else '';
end;

{ Runs a command without a window and waits; the reason when it did not start, EMakeTimeout when it did not end. The program and all
  it started end with it. Its standard handles are its own: this process speaks LSP on its own ones. }
function RunQuietly(const pCommand: string): string;
var
  Startup: TStartupInfoW;
  Process: TProcessInformation;
begin
  Startup:= Default(TStartupInfoW);
  Startup.cb:= SizeOf(Startup);
  var Command:= pCommand;
  UniqueString(Command);
  var Job:= CreateJobObject(nil, nil);
  try
    if not CreateProcessOwnHandles(nil, PChar(Command), CREATE_NO_WINDOW or CREATE_SUSPENDED, Startup, Process) then
      Exit('msbuild did not start: ' + SysErrorMessage(GetLastError));
    try
      AssignToDragLintJob(Process.hProcess);
      if Job <> 0 then AssignProcessToJobObject(Job, Process.hProcess);
      ResumeThread(Process.hThread);
      Result:= '';
      if WaitForSingleObject(Process.hProcess, MAKE_LIMIT_MS) = WAIT_OBJECT_0 then Exit;
      if Job <> 0 then TerminateJobObject(Job, 1) else TerminateProcess(Process.hProcess, 1);
      WaitForSingleObject(Process.hProcess, END_LIMIT_MS);
      raise EMakeTimeout.CreateFmt('msbuild did not answer within %d seconds', [MAKE_LIMIT_MS div MSecsPerSec]);
    finally
      CloseHandle(Process.hThread);
      CloseHandle(Process.hProcess);
    end;
  finally
    if Job <> 0 then CloseHandle(Job);
  end;
end;

{ The compiler options of pProject, asked from msbuild; '' with the reason. }
function AskMsBuild(const pProject, pPlatform, pConfig: string; out pWhyNot: string): string;
var
  SystemDir: array[0..MAX_PATH] of Char;
begin
  Result:= '';
  var RsVars:= if TStudioEnv.RootOrEmpty = '' then '' else TStudioEnv.RsvarsBat;
  if (RsVars = '') or not TFile.Exists(RsVars) then
  begin
    pWhyNot:= 'RAD Studio 13 was not found on this PC';
    Exit;
  end;
  GetSystemDirectory(SystemDir, Length(SystemDir));
  var Dir:= TPath.Combine(TPath.GetTempPath, 'draglint_settings_' + TPath.GetGUIDFileName);
  CreateFolderIfMissing(Dir);
  try
    var Log:= TPath.Combine(Dir, 'log.txt');
    var Answers:= TPath.Combine(Dir, 'ask.rsp');
    var NoProgram:= TPath.Combine(Dir, STAND_IN);
    TFile.WriteAllText(NoProgram, 'No program. It stands in the place of the compiler, so that none is started.', TEncoding.ASCII);
    { a file: a path with a % or a letter outside the code page of the PC would not pass cmd.exe }
    TFile.WriteAllText(Answers, string.Join(sLineBreak, ['/nologo', '/noconsolelogger', '/nodeReuse:false', '/fileLogger',
      '"/fileLoggerParameters:LogFile=' + Log + ';Verbosity=normal;Encoding=UTF-8"', '/target:' + TARGETS,
      '/property:Platform=' + pPlatform, if pConfig = '' then '' else '"/property:Config=' + pConfig + '"',
      '"/property:DCC_ToolExe=' + NoProgram + '"', '/property:DCC_ForceExecute=false',
      '"' + pProject + '"', '']), TEncoding.UTF8);
    pWhyNot:= RunQuietly(Format('"%s" /s /c "call "%s" && msbuild /noautoresponse @"%s""', [TPath.Combine(SystemDir, 'cmd.exe'), RsVars, Answers]));
    if pWhyNot <> '' then Exit;
    var Text:= if TFile.Exists(Log) then TFile.ReadAllText(Log, TEncoding.UTF8) else '';
    Result:= OptionsInLog(Text);
    if Result <> '' then Exit;
    pWhyNot:= FirstError(Text);
    pWhyNot:= 'msbuild gave no compiler options' + (if pWhyNot = '' then '' else ': ' + pWhyNot);
  finally
    try
      TDirectory.Delete(Dir, True);
    except
      { a virus scanner may still read the log; a folder in %TEMP% is no reason to lose the settings }
      on E: EInOutError do Writeln(ErrOutput, 'drag-lint lsp --proxy: ' + Dir + ' stays: ' + E.Message);
    end;
  end;
end;

{ The object with the fields RAD Studio writes, in its order. }
function SettingsText(const pMembers: TProjectMembers; const pPlatform, pOptions: string): string;
var
  Resolver: TProjectResolver;
begin
  var Root:= IncludeTrailingPathDelimiter(TStudioEnv.Root);
  var Json:= TJSONObject.Create;
  try
    Json.AddPair('project', SettingsUri(pMembers.MainSource));
    Json.AddPair('dllname', if pPlatform = 'Win32' then 'dcc32370.dll' else 'dcc64370.dll');
    { RAD Studio puts the packages behind the line of the compiler, an empty -LU too }
    Json.AddPair('dccOptions', pOptions + (if TRegEx.IsMatch(pOptions, '(^|\s)-LU') then ''
      else ' -LU' + string.Join(';', pMembers.Packages) + (if pMembers.Packages = nil then '' else ';')));
    var Units:= TJSONArray.Create;
    Json.AddPair('projectFiles', Units);
    for var Name in pMembers.Units do
      Units.Add(TJSONObject.Create.AddPair('name', ChangeFileExt(ExtractFileName(Name), '')).AddPair('file', SettingsUri(Name)));
    Json.AddPair('includeDCUsInUsesCompletion', TJSONBool.Create(True));
    Json.AddPair('enableKeyWordCompletion', TJSONBool.Create(True));
    var Browsing:= TJSONArray.Create;
    Json.AddPair('browsingPaths', Browsing);
    Resolver:= TProjectResolver.Create;
    try
      for var Folder in Resolver.ReadPlatformLibraryPaths(pPlatform) do Browsing.Add(SettingsUri(Folder));
    finally
      Resolver.Free;
    end;
    Json.AddPair('CommonAppData', SettingsUri(GetEnvironmentVariable('APPDATA') + '\Embarcadero\BDS\37.0\'));
    Json.AddPair('Templates', SettingsUri(Root + 'ObjRepos\'));
    Result:= Json.ToJSON;
  finally
    Json.Free;
  end;
end;

function MakeProjectSettings(const pProject: string; out pWhyNot: string): string;
var
  Platform, Config: string;
begin
  Result:= '';
  var Members:= ReadProjectMembers(pProject);
  if not TFile.Exists(Members.MainSource) then
  begin
    pWhyNot:= 'its main source does not exist: ' + Members.MainSource;
    Exit;
  end;
  ReadDprojActiveSelection(pProject, Platform, Config);
  if Platform = '' then Platform:= 'Win32';  { what RAD Studio's own targets take }
  if not MatchText(Platform, ['Win32', 'Win64']) then
  begin
    pWhyNot:= 'its active platform is ' + Platform + '; settings are made for Win32 and Win64 only';
    Exit;
  end;
  pWhyNot:= OwnStepOf(pProject);
  if pWhyNot <> '' then Exit;
  var Options:= AskMsBuild(pProject, Platform, Config, pWhyNot);
  if Options <> '' then Result:= SettingsText(Members, Platform, Options);
end;

end.
