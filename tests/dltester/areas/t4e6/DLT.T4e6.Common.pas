unit DLT.T4e6.Common;

/// <summary>DTEST4E slice t4e6: helpers of the twins of the FIXDCC / ENGDCC runners (a runner that compiles a fixture or a harness
/// itself, or an engine verb that compiles). Holds the compiler command line of the engine (Get-CliDcc64Args, Copy-TreeSitterDlls)
/// and adds gated compile shapes DLT.T4e.Dcc does not have (a runner's own wrapper bat, dcc32).</summary>
/// <remarks>Every compiler start here holds one TT4eDcc.Slot (machine-wide gate, max 3 dcc). Callers compile in a TC4Fx scratch
/// folder, never inside the repo tree: the repo is only read (-U search paths, fixtures copied out).</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers of the t4e6 twins.</summary>
  TT4e6 = class
  public
    /// <summary>The CLI's unit search folders (absolute) for one platform, read from src\cli\drag-lint.dproj the way
    /// Get-CliDcc64Args does: every PropertyGroup not conditioned on ANOTHER platform, in document order, '$(Prop)' keeps the
    /// earlier value at that place.</summary>
    /// <param name="pPlatform">Win64 or Win32.</param>
    /// <returns>The folders.</returns>
    /// <exception cref="ET4eDcc">The .dproj holds no search path.</exception>
    class function CliSearchDirs(const pPlatform: string = 'Win64'): TArray<string>;  // dl:ok default-parameter@ab36 -- REVIEWED 2026-12-06 DTEST4E t4e6: test helper, every caller is in this area; the default is the runners own platform
    /// <summary>The CLI's unit scope names for one platform (DCC_Namespace), same evaluation as CliSearchDirs.</summary>
    /// <param name="pPlatform">Win64 or Win32.</param>
    /// <returns>The scopes.</returns>
    /// <exception cref="ET4eDcc">The .dproj holds no namespace list.</exception>
    class function CliNamespaces(const pPlatform: string = 'Win64'): TArray<string>;  // dl:ok default-parameter@550a -- REVIEWED 2026-12-06 DTEST4E t4e6: test helper, every caller is in this area; the default is the runners own platform
    /// <summary>The runners' $cli.Args: -U"dir;dir" -NS"a;b" read from src\cli\drag-lint.dproj.</summary>
    /// <param name="pPlatform">Win64 or Win32.</param>
    /// <returns>The switch text.</returns>
    class function CliDccArgs(const pPlatform: string = 'Win64'): string;  // dl:ok default-parameter@4e9c -- REVIEWED 2026-12-06 DTEST4E t4e6: test helper, every caller is in this area; the default is the runners own platform
    /// <summary>Copy-TreeSitterDlls: stages third_party\dll-win64\tree-sitter*.dll beside a harness exe (same bytes are skipped).</summary>
    /// <param name="pDest">Folder of the harness exe; created when missing.</param>
    /// <returns>Number of DLLs found.</returns>
    /// <exception cref="ET4eDcc">No tree-sitter DLL exists in the repo.</exception>
    class function CopyTreeSitterDlls(const pDest: string): Integer;
    /// <summary>Runs a runner's own wrapper bat (rsvars + cd + dcc32/dcc64/msbuild + echo BUILD_EXITCODE) holding one gate slot.</summary>
    /// <param name="pDir">Scratch folder; the bat is written here as t4e6_build.bat.</param>
    /// <param name="pLines">Bat lines AFTER the rsvars call (cd, compiler line); BUILD_EXITCODE echo is appended.</param>
    /// <returns>Exit code and output; the output ends with BUILD_EXITCODE=n.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    class function GatedBat(const pDir: string; const pLines: array of string): TDLProcResult;
    /// <summary>Records every id from pFrom on as FAIL with pWhy (a check the runner never reached after an early exit).</summary>
    /// <param name="pRec">Recorder.</param>
    /// <param name="pIds">All ids of the twin, in order.</param>
    /// <param name="pFrom">First index not reached.</param>
    /// <param name="pWhy">Reason text.</param>
    class procedure NotReached(pRec: TC4Rec; const pIds: array of string; pFrom: Integer; const pWhy: string);
    /// <summary>The last pCount lines of a text joined with ' | ' (the runners' build-log detail).</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pCount">Lines wanted.</param>
    /// <returns>The tail.</returns>
    class function Tail(const pText: string; pCount: Integer): string;
    /// <summary>The lines of a text (CRLF or LF).</summary>
    /// <param name="pText">Text.</param>
    /// <returns>The lines, empty last line dropped.</returns>
    class function Lines(const pText: string): TArray<string>;
  end;

  /// <summary>A TC4Fx whose engine calls take the PROCESS route (TDLPaths.EngineExe through TDLProcess), as the runners do,
  /// instead of the in-process engine: a spawned engine verb (cycles --fix --apply, convert-apply's re-index) and the calls before it
  /// then run the same engine build, so a DB is never written by two extractor versions.</summary>
  /// <remarks>The methods are reintroduced (static binding): declare the variable as TT4e6Fx. Parsed JSON is owned by this object.</remarks>
  TT4e6Fx = class(TC4Fx)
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
    /// <returns>Exit code, output, first JSON object (nil when none).</returns>
    function Run(const pArgs: array of string): TC4Res; reintroduce;
    /// <summary>Runs `index &lt;pPath&gt; --db &lt;pDb&gt;` (defaults: the scratch folder, fx.sqlite).</summary>
    /// <param name="pPath">Folder or file.</param>
    /// <param name="pDb">DB path.</param>
    /// <returns>The run result.</returns>
    function Index(const pPath: string = ''; const pDb: string = ''): TC4Res; reintroduce;  // dl:ok default-parameter@6191 -- REVIEWED 2026-12-06 DTEST4E t4e6: test helper, every caller is in this area; the default is the runners own platform
    /// <summary>Runs `index --project &lt;pProject&gt; --db &lt;pDb&gt;`.</summary>
    /// <param name="pProject">.dproj / .dpr.</param>
    /// <param name="pDb">DB path ('' = fx.sqlite).</param>
    /// <returns>The run result.</returns>
    function IndexProject(const pProject: string; const pDb: string = ''): TC4Res; reintroduce;  // dl:ok default-parameter@af13 -- REVIEWED 2026-12-06 DTEST4E t4e6: test helper, every caller is in this area; the default is the runners own platform
    /// <summary>Runs `convert-apply --unit --rules --db` plus extra arguments.</summary>
    /// <param name="pUnit">Unit.</param>
    /// <param name="pRules">Rules file.</param>
    /// <param name="pExtra">Extra arguments.</param>
    /// <param name="pDb">DB path ('' = fx.sqlite).</param>
    /// <returns>The run result.</returns>
    function Apply(const pUnit, pRules: string; const pExtra: array of string; const pDb: string = ''): TC4Res; reintroduce;  // dl:ok default-parameter@083c -- REVIEWED 2026-12-06 DTEST4E t4e6: test helper, every caller is in this area; the default is the runners own platform
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Compiler,
  DLT.Paths,
  DLT.T4e.Dcc;  // dl:ok uses-global-census@7525 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair

const
  CLI_DPROJ = 'src\cli\drag-lint.dproj';
  PLATFORMS: array[0..8] of string = ('Win32', 'Win64', 'Linux64', 'OSX64', 'OSXARM64', 'Android', 'Android64', 'iOSDevice64',
    'iOSSimARM64');

function Evaluate(const pPlatform, pProp: string; pAbsolute: Boolean): TArray<string>;  // dl:ok boolean-flag-parameter@9463, duplicate-code@9463 -- REVIEWED 2026-12-06 DTEST4E t4e6: the switch mirrors the same switch of the runner helper it ports; REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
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
        if (O <> pPlatform) and TRegEx.IsMatch(Cond, '(?<![A-Za-z0-9])' + O + '(?![A-Za-z0-9])') then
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

class function TT4e6.CliSearchDirs(const pPlatform: string): TArray<string>;
begin
  Result:= Evaluate(pPlatform, 'DCC_UnitSearchPath', True);
end;

class function TT4e6.CliNamespaces(const pPlatform: string): TArray<string>;
begin
  Result:= Evaluate(pPlatform, 'DCC_Namespace', False);
end;

class function TT4e6.CliDccArgs(const pPlatform: string): string;
begin
  Result:= '-U"' + string.Join(';', CliSearchDirs(pPlatform)) + '" -NS"' + string.Join(';', CliNamespaces(pPlatform)) + '"';
end;

class function TT4e6.CopyTreeSitterDlls(const pDest: string): Integer;
begin
  var Dlls: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('third_party\dll-win64'), 'tree-sitter*.dll');
  if Length(Dlls) = 0 then
    raise ET4eDcc.Create('CliBuildPaths: no tree-sitter*.dll in third_party\dll-win64');
  TDirectory.CreateDirectory(pDest);
  for var D: string in Dlls do
  begin
    var Target: string:= TPath.Combine(pDest, TPath.GetFileName(D));
    if TFile.Exists(Target) and C4SameBytes(TFile.ReadAllBytes(Target), TFile.ReadAllBytes(D)) then
      Continue;
    TFile.Copy(D, Target, True);
  end;
  Result:= Length(Dlls);
end;

class function TT4e6.GatedBat(const pDir: string; const pLines: array of string): TDLProcResult;
begin
  TDirectory.CreateDirectory(pDir);
  var Bat: string:= TPath.Combine(pDir, 't4e6_build.bat');
  var Body: string:= '@echo off'#13#10 + StudioCall + #13#10;
  for var L: string in pLines do
    Body:= Body + L + #13#10;
  TFile.WriteAllText(Bat, Body + 'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-06 DTEST4E t4e6: the reference IS the held gate slot; dropping it releases the slot
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pDir, T4E_BUILD_TIMEOUT_MS);
  Held:= nil;
end;

class procedure TT4e6.NotReached(pRec: TC4Rec; const pIds: array of string; pFrom: Integer; const pWhy: string);
begin
  for var I: Integer:= pFrom to High(pIds) do
    pRec.Add(pIds[I], False, 'not reached: ' + pWhy);
end;

class function TT4e6.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
  if (Length(Result) > 0) and (Result[High(Result)] = '') then
    SetLength(Result, Length(Result) - 1);
end;

class function TT4e6.Tail(const pText: string; pCount: Integer): string;  // dl:ok method-order@2741 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var L: TArray<string>:= Lines(pText);
  var First: Integer:= Length(L) - pCount;
  if First < 0 then
    First:= 0;
  Result:= string.Join(' | ', L, First, Length(L) - First);
end;

constructor TT4e6Fx.Create(const pTag: string);
begin
  inherited Create(pTag);
  FJson:= TObjectList<TJSONValue>.Create(True);
end;

destructor TT4e6Fx.Destroy;
begin
  FJson.Free;
  inherited Destroy;
end;

function TT4e6Fx.Run(const pArgs: array of string): TC4Res;
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, (if Cwd = '' then Work else Cwd));
  Result.Code:= R.ExitCode;
  Result.Out:= (if OutOnly then R.StdOut else R.Both);
  Result.J:= nil;
  var A: Integer:= Result.Out.IndexOf('{');
  var B: Integer:= Result.Out.LastIndexOf('}');
  if (A >= 0) and (B > A) then
    Result.J:= TJSONObject.ParseJSONValue(Result.Out.Substring(A, B - A + 1));
  if Result.J <> nil then
    FJson.Add(Result.J);
end;

function TT4e6Fx.Index(const pPath, pDb: string): TC4Res;
begin
  Result:= Run(['index', (if pPath = '' then Work else pPath), '--db', (if pDb = '' then Db else pDb)]);
end;

function TT4e6Fx.IndexProject(const pProject, pDb: string): TC4Res;
begin
  Result:= Run(['index', '--project', pProject, '--db', (if pDb = '' then Db else pDb)]);
end;

function TT4e6Fx.Apply(const pUnit, pRules: string; const pExtra: array of string; const pDb: string): TC4Res;
begin
  var A: TArray<string>:= ['convert-apply', '--unit', pUnit, '--rules', pRules, '--db', (if pDb = '' then Db else pDb)];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= Run(A);
end;

end.