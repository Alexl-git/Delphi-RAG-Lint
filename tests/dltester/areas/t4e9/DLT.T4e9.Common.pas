unit DLT.T4e9.Common;

/// <summary>DTEST4E slice t4e9: helpers of the twins of the FIXDCC / ENGDCC runners (a runner that compiles a harness, a
/// fixture or a generated unit itself, or an engine verb that compiles). Holds the compiler command line of the engine
/// (Get-CliDcc64Args, Copy-TreeSitterDlls) after DLT.T4e6.Common, plus a gated wrapper bat, a key=value harness-output reader
/// and a background child (Start-Process -PassThru) for the runners that drive a long-running process.</summary>
/// <remarks>Every compiler start here holds one TT4eDcc.Slot (machine-wide gate, max 3 dcc). Harness builds read the repo
/// (cd to the fixture folder, -U search paths) and write the exe / dcu into a TC4Fx scratch folder, never into the tree.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>A setup step of a t4e9 twin failed the way the runner throws (index exit, missing anchor).</summary>
  ET4e9 = class(Exception);

  /// <summary>Static helpers of the t4e9 twins.</summary>
  TT4e9 = class  // dl:ok high-response@cd25 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: static helper/fixture classes call many engine entry points by design
  public
    /// <summary>The runners' (Get-CliDcc64Args).Args: -U"dir;dir" -NS"a;b" read from src\cli\drag-lint.dproj for Win64.</summary>
    /// <returns>The switch text.</returns>
    /// <exception cref="ET4eDcc">The .dproj holds no search path or no namespace list.</exception>
    class function CliDccArgs: string;
    /// <summary>Copy-TreeSitterDlls: stages third_party\dll-win64\tree-sitter*.dll beside a harness exe.</summary>
    /// <param name="pDest">Folder of the harness exe; created when missing.</param>
    /// <returns>Number of DLLs found.</returns>
    /// <exception cref="ET4eDcc">No tree-sitter DLL exists in the repo.</exception>
    class function CopyTreeSitterDlls(const pDest: string): Integer;
    /// <summary>Runs a runner's own wrapper bat (rsvars + the given lines + echo BUILD_EXITCODE) holding one gate slot.</summary>
    /// <param name="pDir">Scratch folder; the bat is written here.</param>
    /// <param name="pName">Bat file name (one per build, so a log of an earlier build stays readable).</param>
    /// <param name="pLines">Bat lines AFTER the rsvars call (cd, compiler line).</param>
    /// <returns>Exit code and output; the output ends with BUILD_EXITCODE=n.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function GatedBat(const pDir, pName: string; const pLines: array of string): TDLProcResult;
    /// <summary>The runners' harness build: cd to the harness folder, `dcc64 -CC &lt;switches&gt; -E&lt;out&gt; -N0&lt;out&gt;
    /// &lt;dpr&gt;`, gated; exe and dcu land in pOutDir.</summary>
    /// <param name="pSrcDir">Folder holding the .dpr (read only).</param>
    /// <param name="pDpr">Program file name.</param>
    /// <param name="pSwitches">-U / -NS / -B switches, written as is.</param>
    /// <param name="pOutDir">Output folder (scratch); created.</param>
    /// <returns>The build result.</returns>
    class function HarnessBuild(const pSrcDir, pDpr, pSwitches, pOutDir: string): TDLProcResult;
    /// <summary>The runners' $buildOk: stdout holds BUILD_EXITCODE=0 and no 'Error:' (PowerShell -match, any case).</summary>
    /// <param name="pR">The build result.</param>
    /// <returns>Whether the build passed.</returns>
    class function BuildOk(const pR: TDLProcResult): Boolean;
    /// <summary>Records every id from pFrom on as FAIL with pWhy (a check the runner never reached after an early exit).</summary>
    /// <param name="pRec">Recorder.</param>
    /// <param name="pIds">All ids of the twin, in order.</param>
    /// <param name="pFrom">First index not reached.</param>
    /// <param name="pWhy">Reason text.</param>
    class procedure NotReached(pRec: TC4Rec; const pIds: TArray<string>; pFrom: Integer; const pWhy: string);
    /// <summary>The lines of a text (CRLF or LF), empty last line dropped.</summary>
    /// <param name="pText">Text.</param>
    /// <returns>The lines.</returns>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>The last pCount lines of a text joined with ' | ' (the runners' build-log detail).</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pCount">Lines wanted.</param>
    /// <returns>The tail.</returns>
    class function Tail(const pText: string; pCount: Integer): string;
    /// <summary>A harness's key=value output lines as a case-insensitive map (PowerShell hashtable), later lines win.</summary>
    /// <param name="pText">The output.</param>
    /// <param name="pLoose">True: leading blanks allowed and the value trimmed (hover harness); False: the strict
    /// '^key=value$' form, value as is (diaglist harness).</param>
    /// <returns>The map; the caller frees it.</returns>
    class function KeyValues(const pText: string; pLoose: Boolean): TDictionary<string, string>;
    /// <summary>Follows the plan with the native port DLT.T170ag.Follow (no pwsh child).</summary>
    /// <param name="pPlanFile">Plan file (stdout of `cycles --plan`).</param>
    /// <param name="pCycle">Cycle number.</param>
    /// <param name="pRoot">Tree to edit.</param>
    /// <param name="pWork">Working folder.</param>
    /// <returns>The follower's result.</returns>
    class function Follow(const pPlanFile: string; pCycle: Integer; const pRoot, pWork: string): TDLProcResult;
    /// <summary>SHA1 of a file as hex (Get-FileHash -Algorithm SHA1).</summary>
    /// <param name="pPath">File.</param>
    /// <returns>The hash, '' when the file is missing.</returns>
    class function Sha1(const pPath: string): string;
    /// <summary>A text on one line: trimmed, line breaks as ' | '.</summary>
    /// <param name="pText">Text.</param>
    /// <returns>The line.</returns>
    class function OneLine(const pText: string): string;
    /// <summary>Runs a PowerShell snippet the runner itself runs (Get-CimInstance, Get-NetIPAddress) in a spawned pwsh, passed
    /// as -EncodedCommand so no quoting can break it.</summary>
    /// <param name="pScript">The script.</param>
    /// <returns>Its stdout, trimmed.</returns>
    class function Pwsh(const pScript: string): string;
    /// <summary>The text of a fixture source the runners embed (here a data file tests\dltester\areas\t4e9\data\NAME.fxsrc, copied verbatim from the runner's here-string).</summary>
    /// <param name="pName">File name without extension, e.g. FxGeneric.pas.</param>
    /// <returns>The text.</returns>
    /// <exception cref="EFileNotFoundException">The data file is missing.</exception>
    class function FixSource(const pName: string): string;
    /// <summary>The runners' Put: writes pText to pPath with CRLF line ends in Windows-1252 (7-bit here), creating the folder.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pText">Text with LF or CRLF line ends.</param>
    class procedure PutText(const pPath, pText: string);
    /// <summary>The runners' Get-Text: reads a Windows-1252 file.</summary>
    /// <param name="pPath">File.</param>
    /// <returns>The text.</returns>
    class function GetText(const pPath: string): string;
    /// <summary>The runners' Compile(): wraps a unit in a console program and compiles it with dcc32 -Q -B, gated; the unit and the program sit in one folder.</summary>
    /// <param name="pUnitPath">The unit file.</param>
    /// <returns>The dcc lines that match Error or Fatal joined with ' | '; '' when the unit compiles or dcc32 is not installed.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function Dcc32Errors(const pUnitPath: string): string;
    /// <summary>Sets (or, with an empty value, removes) an environment variable of THIS process; children started afterwards inherit it.</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">Value; empty removes the variable.</param>
    class procedure SetEnv(const pName, pValue: string);
    /// <summary>Reads a file another process still holds open for writing (a running child's stdout log).</summary>
    /// <param name="pPath">File.</param>
    /// <returns>The text ('' when missing).</returns>
    class function ReadShared(const pPath: string): string;
  end;

  /// <summary>A TC4Fx whose engine calls take the PROCESS route (TDLPaths.EngineExe through TDLProcess), as the runners do:
  /// a spawned engine verb that compiles and the calls before it then run the same engine build.</summary>
  /// <remarks>The methods are reintroduced (static binding): declare the variable as TT4e9Fx. Parsed JSON is owned by this
  /// object.</remarks>
  TT4e9Fx = class(TC4Fx)
  strict private
    FJson: TObjectList<TJSONValue>;
  public
    /// <summary>Makes the scratch folder.</summary>
    /// <param name="pTag">Folder tag.</param>
    constructor Create(const pTag: string);
    /// <summary>Frees the parsed JSON and drops the folder.</summary>
    destructor Destroy; override;
    /// <summary>Runs the engine exe with the arguments in Cwd (or the scratch folder); stdout only when OutOnly.</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code, output, first JSON object or array (nil when none).</returns>
    function Run(const pArgs: array of string): TC4Res; reintroduce;
    /// <summary>Runs `index --project &lt;pProject&gt; --db &lt;pDb&gt;` plus extra arguments.</summary>
    /// <param name="pProject">.dproj / .dpr.</param>
    /// <param name="pDb">DB path.</param>
    /// <param name="pExtra">Extra arguments.</param>
    /// <returns>The run result.</returns>
    function IndexProj(const pProject, pDb: string; const pExtra: array of string): TC4Res;
  end;

  /// <summary>A background child (Start-Process -PassThru): stdout to a file, stderr to the file + '.err'.</summary>
  /// <remarks>Destroy kills a child still running and closes the handles. Not thread-safe.</remarks>
  TT4e9Bg = class
  strict private
    FPi: TProcessInformation;
  public
    /// <summary>Starts the child.</summary>
    /// <param name="pExe">Executable.</param>
    /// <param name="pArgs">Arguments (quoted as TDLProcess does).</param>
    /// <param name="pWorkDir">Working folder.</param>
    /// <param name="pOutFile">Stdout file.</param>
    /// <exception cref="EOSError">The child could not be started.</exception>
    constructor Create(const pExe: string; const pArgs: array of string; const pWorkDir, pOutFile: string);
    /// <summary>Kills the child if it still runs; closes the handles.</summary>
    destructor Destroy; override;
    /// <summary>Whether the child has ended.</summary>
    /// <returns>True when ended.</returns>
    function HasExited: Boolean;
    /// <summary>Waits for the end.</summary>
    /// <param name="pMs">Limit.</param>
    /// <returns>True when ended within the limit.</returns>
    function WaitFor(pMs: Cardinal): Boolean;
    /// <summary>The exit code (meaningful once ended).</summary>
    /// <returns>The code.</returns>
    function ExitCode: Integer;
    /// <summary>Kills the child and waits up to 5 s for it to go.</summary>
    procedure Kill;
  end;

implementation

uses
  DLT.Compiler,
  DLT.Temp,
  System.IOUtils,
  System.Classes,
  System.Hash,
  System.Generics.Defaults,
  System.NetEncoding,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T170ag.Follow,
  DLT.T4e.Dcc;  // dl:ok uses-global-census@7525 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair

const
  CLI_DPROJ = 'src\cli\drag-lint.dproj';
  PLATFORM_NAME = 'Win64';
  PLATFORMS: array[0..8] of string = ('Win32', 'Win64', 'Linux64', 'OSX64', 'OSXARM64', 'Android', 'Android64', 'iOSDevice64',
    'iOSSimARM64');
  KILL_WAIT_MS = 5000;

function Evaluate(const pProp: string; pAbsolute: Boolean): TArray<string>;  // dl:ok boolean-flag-parameter@37f2, duplicate-code@37f2 -- REVIEWED 2026-12-06 DTEST4E t4e9: the switch mirrors the same switch of the runner helper it ports; REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Path: string:= TDLPaths.Repo(CLI_DPROJ);
  var CliDir: string:= TPath.GetDirectoryName(Path);
  var Xml: string:= TFile.ReadAllText(Path);
  var Vals: TStringList:= TStringList.Create;
  try
    for var Pg: TMatch in TRegEx.Matches(Xml, '<PropertyGroup\b([^>]*)>(.*?)</PropertyGroup>', [roSingleLine]) do
    begin
      var Cond: string:= Pg.Groups[1].Value;
      var Skip: Boolean:= False;
      for var O: string in PLATFORMS do
        if (O <> PLATFORM_NAME) and TRegEx.IsMatch(Cond, '(?<![A-Za-z0-9])' + O + '(?![A-Za-z0-9])') then
          Skip:= True;
      if Skip then
        Continue;
      var M: TMatch:= TRegEx.Match(Pg.Groups[2].Value, '<' + pProp + '>(.*?)</' + pProp + '>', [roSingleLine]);
      if not M.Success then
        Continue;
      var NewList: TStringList:= TStringList.Create;
      try
        for var Part: string in M.Groups[1].Value.Replace('&amp;', '&').Split([';']) do
        begin
          var T: string:= Part.Trim;
          if T = '' then
            Continue;
          if SameText(T, '$(' + pProp + ')') then
          begin
            for var Old: string in Vals do
              if NewList.IndexOf(Old) < 0 then
                NewList.Add(Old);
            Continue;
          end;
          if T.StartsWith('$(') then
            Continue;
          if pAbsolute then
            T:= TPath.GetFullPath(TPath.Combine(CliDir, T));
          if NewList.IndexOf(T) < 0 then
            NewList.Add(T);
        end;
        Vals.Assign(NewList);
      finally
        NewList.Free;
      end;
    end;
    if Vals.Count = 0 then
      raise ET4eDcc.Create('CliBuildPaths: no ' + pProp + ' read from ' + Path);
    Result:= Vals.ToStringArray;
  finally
    Vals.Free;
  end;
end;

class function TT4e9.CliDccArgs: string;
begin
  Result:= '-U"' + string.Join(';', Evaluate('DCC_UnitSearchPath', True)) + '" -NS"' +
    string.Join(';', Evaluate('DCC_Namespace', False)) + '"';
end;

class function TT4e9.CopyTreeSitterDlls(const pDest: string): Integer;  // dl:ok duplicate-code@03c0 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Dlls: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('third_party\dll-win64'), 'tree-sitter*.dll');
  if Length(Dlls) = 0 then
    raise ET4eDcc.Create('CliBuildPaths: no tree-sitter*.dll in third_party\dll-win64');
  TDirectory.CreateDirectory(pDest);
  for var D: string in Dlls do
    TFile.Copy(D, TPath.Combine(pDest, TPath.GetFileName(D)), True);
  Result:= Length(Dlls);
end;

class function TT4e9.GatedBat(const pDir, pName: string; const pLines: array of string): TDLProcResult;  // dl:ok duplicate-code@8fa0 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  TDirectory.CreateDirectory(pDir);
  var Bat: string:= TPath.Combine(pDir, pName);
  var Body: string:= '@echo off'#13#10 + StudioCall + #13#10;
  for var L: string in pLines do
    Body:= Body + L + #13#10;
  TFile.WriteAllText(Bat, Body + 'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-06 DTEST4E t4e9: the reference IS the held gate slot; dropping it releases the slot
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pDir, T4E_BUILD_TIMEOUT_MS);
  Held:= nil;
end;

class function TT4e9.HarnessBuild(const pSrcDir, pDpr, pSwitches, pOutDir: string): TDLProcResult;
begin
  TDirectory.CreateDirectory(pOutDir);
  Result:= GatedBat(TPath.GetDirectoryName(pOutDir), 'build_' + TPath.GetFileNameWithoutExtension(pDpr) + '.bat',
    ['cd /d "' + pSrcDir + '"', 'dcc64 -CC ' + pSwitches + ' -E"' + pOutDir + '" -N0"' + pOutDir + '" ' + pDpr]);
end;

class function TT4e9.BuildOk(const pR: TDLProcResult): Boolean;
begin
  Result:= C4Rx(pR.StdOut, 'BUILD_EXITCODE=0') and not C4Rx(pR.StdOut, 'Error:');
end;

class procedure TT4e9.NotReached(pRec: TC4Rec; const pIds: TArray<string>; pFrom: Integer; const pWhy: string);
begin
  for var I: Integer:= pFrom to High(pIds) do
    pRec.Add(pIds[I], False, 'not reached: ' + pWhy);
end;

class function TT4e9.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
  if (Length(Result) > 0) and (Result[High(Result)] = '') then
    SetLength(Result, Length(Result) - 1);
end;

class function TT4e9.Tail(const pText: string; pCount: Integer): string;
begin
  var L: TArray<string>:= Lines(pText);
  var First: Integer:= Length(L) - pCount;
  if First < 0 then
    First:= 0;
  Result:= string.Join(' | ', L, First, Length(L) - First);
end;

class function TT4e9.KeyValues(const pText: string; pLoose: Boolean): TDictionary<string, string>;  // dl:ok duplicate-code@3c25 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var Rx: string:= (if pLoose then '^\s*([A-Za-z0-9_.]+)=(.*)$' else '^([A-Za-z0-9_.]+)=(.*)$');
  for var L: string in Lines(pText) do
  begin
    var M: TMatch:= TRegEx.Match(L, Rx);
    if M.Success then
      Result.AddOrSetValue(M.Groups[1].Value, (if pLoose then M.Groups[2].Value.Trim else M.Groups[2].Value));
  end;
end;

class function TT4e9.Follow(const pPlanFile: string; pCycle: Integer; const pRoot, pWork: string): TDLProcResult;
begin
  Result:= TCycleFollow.RunAsProc(pPlanFile, pCycle, pRoot);
end;

class function TT4e9.Sha1(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then
    Exit('');
  var H: THashSHA1:= THashSHA1.Create;
  H.Update(TFile.ReadAllBytes(pPath));
  Result:= H.HashAsString;
end;

class function TT4e9.OneLine(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText.Trim, '\r?\n', ' | ');
end;

class function TT4e9.Pwsh(const pScript: string): string;
begin
  var Enc: TBase64Encoding:= TBase64Encoding.Create(0);
  try
    Result:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-NonInteractive', '-EncodedCommand',
      Enc.EncodeBytesToString(TEncoding.Unicode.GetBytes(pScript))], TDLTemp.Run.Root).StdOut.Trim;
  finally
    Enc.Free;
  end;
end;

class function TT4e9.FixSource(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4e9\data\' + pName + '.fxsrc'), TEncoding.ASCII);
end;

class procedure TT4e9.PutText(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.GetEncoding(1252));  // dl:ok magic-literal@08bf, large-magic-number@08bf -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
end;

class function TT4e9.GetText(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.GetEncoding(1252));  // dl:ok magic-literal@e5ea, large-magic-number@e5ea -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
end;

class function TT4e9.Dcc32Errors(const pUnitPath: string): string;  // dl:ok duplicate-code@1df6 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= '';
  if not TFile.Exists(TPath.Combine(TPath.GetDirectoryName(T4E_RSVARS), 'dcc32.exe')) then
    Exit;
  var U: string:= TPath.GetFileNameWithoutExtension(pUnitPath);
  var Dir: string:= TPath.GetDirectoryName(pUnitPath);
  PutText(TPath.Combine(Dir, 'P_' + U + '.dpr'), 'program P_' + U + ';'#13#10'{$APPTYPE CONSOLE}'#13#10'uses ' + U + ' in ''' + U +
    '.pas'';'#13#10'begin end.'#13#10);
  var R: TDLProcResult:= GatedBat(Dir, 'c_' + U + '.bat', ['cd /d "' + Dir + '"', 'dcc32 -Q -B P_' + U + '.dpr "-E' + Dir + '" "-N' + Dir + '"']);
  for var L: string in Lines(R.StdOut) do
    if C4Rx(L, '(Error|Fatal)') then
      Result:= Result + (if Result = '' then '' else ' | ') + L;
end;

class procedure TT4e9.SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

class function TT4e9.ReadShared(const pPath: string): string;  // dl:ok duplicate-code@3c26 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  if not TFile.Exists(pPath) then
    Exit('');
  var S: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    var B: TBytes;
    SetLength(B, S.Size);
    if Length(B) > 0 then
      S.ReadBuffer(B[0], Length(B));
    Result:= TEncoding.ANSI.GetString(B);
  finally
    S.Free;
  end;
end;

constructor TT4e9Fx.Create(const pTag: string);
begin
  inherited Create(pTag);
  FJson:= TObjectList<TJSONValue>.Create(True);
end;

destructor TT4e9Fx.Destroy;
begin
  FJson.Free;
  inherited Destroy;
end;

function TT4e9Fx.Run(const pArgs: array of string): TC4Res;  // dl:ok duplicate-code@d4b4 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, (if Cwd = '' then Work else Cwd));
  Result.Code:= R.ExitCode;
  Result.Out:= (if OutOnly then R.StdOut else R.Both);
  Result.J:= nil;
  var T: string:= Result.Out.Trim;
  var A: Integer:= T.IndexOf('{');
  var B: Integer:= T.LastIndexOf('}');
  if T.StartsWith('[') then
    Result.J:= TJSONObject.ParseJSONValue(T)
  else if (A >= 0) and (B > A) then
    Result.J:= TJSONObject.ParseJSONValue(T.Substring(A, B - A + 1));
  if Result.J <> nil then
    FJson.Add(Result.J);
end;

function TT4e9Fx.IndexProj(const pProject, pDb: string; const pExtra: array of string): TC4Res;
begin
  var A: TArray<string>:= ['index', '--project', pProject, '--db', pDb];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= Run(A);
end;

constructor TT4e9Bg.Create(const pExe: string; const pArgs: array of string; const pWorkDir, pOutFile: string);  // dl:ok duplicate-code@83a6 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  inherited Create;
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var HOut: THandle:= CreateFile(PChar(pOutFile), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, CREATE_ALWAYS,
    FILE_ATTRIBUTE_NORMAL, 0);
  var HErr: THandle:= CreateFile(PChar(pOutFile + '.err'), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa,
    CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  try
    var Cmd: string:= TDLProcess.QuoteArg(pExe);
    { as TDLProcess.Run does: a run beside it must judge by the same rules }
    for var A: string in TDLProcess.WithRulesBefore28(TDLProcess.WithRulesOff(pArgs)) do
      Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
    var Si: TStartupInfo;
    FillChar(Si, SizeOf(Si), 0);
    Si.cb:= SizeOf(Si);
    Si.dwFlags:= STARTF_USESTDHANDLES;
    Si.hStdInput:= 0;
    Si.hStdOutput:= HOut;
    Si.hStdError:= HErr;
    FillChar(FPi, SizeOf(FPi), 0);
    UniqueString(Cmd);
    if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pWorkDir), Si, FPi) then
      RaiseLastOSError;
  finally
    CloseHandle(HOut);
    CloseHandle(HErr);
  end;
end;

destructor TT4e9Bg.Destroy;
begin
  if FPi.hProcess <> 0 then
  begin
    if not HasExited then
      Kill;
    CloseHandle(FPi.hThread);
    CloseHandle(FPi.hProcess);
  end;
  inherited Destroy;
end;

function TT4e9Bg.HasExited: Boolean;
begin
  Result:= WaitForSingleObject(FPi.hProcess, 0) = WAIT_OBJECT_0;
end;

function TT4e9Bg.WaitFor(pMs: Cardinal): Boolean;
begin
  Result:= WaitForSingleObject(FPi.hProcess, pMs) = WAIT_OBJECT_0;
end;

function TT4e9Bg.ExitCode: Integer;
begin
  var C: DWORD:= 0;
  GetExitCodeProcess(FPi.hProcess, C);
  Result:= Integer(C);
end;

procedure TT4e9Bg.Kill;
begin
  TerminateProcess(FPi.hProcess, 1);
  WaitFor(KILL_WAIT_MS);
end;

end.
