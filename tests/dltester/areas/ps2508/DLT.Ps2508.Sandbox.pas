unit DLT.Ps2508.Sandbox;

/// <summary>Sandbox of the recursive DLTester runs of the PS25-08 twins (run_v166_DTEST_HYG_progress / _results / _temp_growth): the child tester is started with TEMP/TMP at &lt;sandbox&gt;\temp, DLTESTER_TEMP at &lt;sandbox&gt;\dlt and DLTESTER_RESULTS at &lt;sandbox&gt;\dlt\results.tsv, so what it leaves behind is attributable to it alone.</summary>
/// <remarks>The child is this very exe (ParamStr(0)), the runners' tests\dltester\Win64\Debug\DLTester1.exe. The environment of the CHILD is set around the one CreateProcess call (the harness child routes inherit it) and restored at once, so the parent's own TEMP redirect never stays changed; tests run one at a time. The sandbox folder is a TC4Fx scratch folder, deleted with the object. Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>One saved environment variable: restored by Leave.</summary>
  TPs2508EnvSave = record
    /// <summary>Variable name.</summary>
    Name: string;
    /// <summary>Value before the sandbox changed it.</summary>
    Value: string;
    /// <summary>False when the variable did not exist.</summary>
    WasSet: Boolean;
  end;

  /// <summary>The sandbox of one child tester run.</summary>
  TPs2508Sandbox = class
  strict private
    FFx: TC4Fx;
    FSaved: TList<TPs2508EnvSave>;
    function GetRoot: string;
    function GetTemp: string;
    function GetDlt: string;
    function GetResults: string;
    function GetXml: string;
    procedure SetVar(const pName, pValue: string; pUnset: Boolean);
    procedure Enter(const pExtra: array of string);
    procedure Leave;
  public
    /// <summary>Makes the sandbox folders (root, temp, dlt).</summary>
    /// <param name="pTag">Readable tag of the scratch folder.</param>
    constructor Create(const pTag: string);
    /// <summary>Restores nothing (Leave already did) and deletes the sandbox folder.</summary>
    destructor Destroy; override;
    /// <summary>Runs the child tester to its end and captures its output.</summary>
    /// <param name="pArgs">Command-line arguments of the tester.</param>
    /// <param name="pExtraEnv">Extra environment as NAME=value strings.</param>
    /// <param name="pTimeoutMs">Hard limit; the child tree is killed when it runs out.</param>
    /// <returns>The exit code, output and timeout flag of the child.</returns>
    function Run(const pArgs, pExtraEnv: array of string; pTimeoutMs: Cardinal): TDLProcResult;
    /// <summary>Starts the child tester without waiting.</summary>
    /// <param name="pArgs">Command-line arguments of the tester.</param>
    /// <param name="pExtraEnv">Extra environment as NAME=value strings.</param>
    /// <returns>The running child; the caller frees it (which kills a straggler).</returns>
    function Start(const pArgs, pExtraEnv: array of string): TDLAsyncProcess;
    /// <summary>Top-level names of a folder, files and folders, hidden ones included.</summary>
    /// <param name="pDir">The folder; a missing one reads empty.</param>
    /// <returns>The names.</returns>
    class function TopNames(const pDir: string): TArray<string>;
    /// <summary>The sandbox root.</summary>
    /// <returns>Absolute path.</returns>
    property Root: string read GetRoot;
    /// <summary>The child's TEMP.</summary>
    /// <returns>Absolute path.</returns>
    property Temp: string read GetTemp;
    /// <summary>The child's DLTESTER_TEMP (its run roots live here).</summary>
    /// <returns>Absolute path.</returns>
    property Dlt: string read GetDlt;
    /// <summary>The child's results.tsv.</summary>
    /// <returns>Absolute path.</returns>
    property Results: string read GetResults;
    /// <summary>The NUnit XML path handed to --xml.</summary>
    /// <returns>Absolute path.</returns>
    property Xml: string read GetXml;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils;

const
  PLANT_VARS: array[0..2] of string = ('DLTESTER_PLANT_LEAK', 'DLTESTER_HYG_SLOW_MS', 'DLTESTER_KEEP_TEMP');
  SUB_TEMP = 'temp';
  SUB_DLT = 'dlt';

constructor TPs2508Sandbox.Create(const pTag: string);
begin
  inherited Create;
  FFx:= TC4Fx.Create(pTag);
  FSaved:= TList<TPs2508EnvSave>.Create;
  TDirectory.CreateDirectory(GetTemp);
  TDirectory.CreateDirectory(GetDlt);
end;

destructor TPs2508Sandbox.Destroy;
begin
  Leave;
  FSaved.Free;
  FFx.Free;
  inherited;
end;

function TPs2508Sandbox.GetRoot: string;  // dl:ok method-order@8b1e -- REVIEWED 2026-12-23 PS25-08: constructor / destructor first, then the private getters, the DLTester unit house order
begin
  Result:= FFx.Work;
end;

function TPs2508Sandbox.GetTemp: string;
begin
  Result:= TPath.Combine(FFx.Work, SUB_TEMP);
end;

function TPs2508Sandbox.GetDlt: string;
begin
  Result:= TPath.Combine(FFx.Work, SUB_DLT);
end;

function TPs2508Sandbox.GetResults: string;
begin
  Result:= TPath.Combine(GetDlt, 'results.tsv');
end;

function TPs2508Sandbox.GetXml: string;
begin
  Result:= TPath.Combine(FFx.Work, 'results.xml');
end;

procedure TPs2508Sandbox.SetVar(const pName, pValue: string; pUnset: Boolean);  // dl:ok boolean-flag-parameter@e35b -- REVIEWED 2026-12-23 PS25-08: one private helper that saves the old value either way; set and unset differ in one API argument
begin
  var Save: TPs2508EnvSave;
  Save.Name:= pName;
  Save.WasSet:= GetEnvironmentVariable(PChar(pName), nil, 0) > 0;
  Save.Value:= if Save.WasSet then GetEnvironmentVariable(pName) else '';
  FSaved.Add(Save);
  if pUnset then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

procedure TPs2508Sandbox.Enter(const pExtra: array of string);
begin
  SetVar('TEMP', GetTemp, False);
  SetVar('TMP', GetTemp, False);
  SetVar('DLTESTER_TEMP', GetDlt, False);
  SetVar('DLTESTER_RESULTS', GetResults, False);
  for var Plant: string in PLANT_VARS do
    SetVar(Plant, '', True);
  for var Pair: string in pExtra do
  begin
    var Eq: Integer:= Pair.IndexOf('=');
    SetVar(Pair.Substring(0, Eq), Pair.Substring(Eq + 1), False);
  end;
end;

procedure TPs2508Sandbox.Leave;
begin
  for var I: Integer:= FSaved.Count - 1 downto 0 do
  begin
    var Save: TPs2508EnvSave:= FSaved[I];
    if Save.WasSet then
      SetEnvironmentVariable(PChar(Save.Name), PChar(Save.Value))
    else
      SetEnvironmentVariable(PChar(Save.Name), nil);
  end;
  FSaved.Clear;
end;

function TPs2508Sandbox.Run(const pArgs, pExtraEnv: array of string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  Enter(pExtraEnv);
  try
    Result:= TDLProcess.Run(ParamStr(0), pArgs, FFx.Work, pTimeoutMs);
  finally
    Leave;
  end;
end;

function TPs2508Sandbox.Start(const pArgs, pExtraEnv: array of string): TDLAsyncProcess;
begin
  Enter(pExtraEnv);
  try
    Result:= TDLAsyncProcess.Start(ParamStr(0), pArgs, FFx.Work);
  finally
    Leave;
  end;
end;

class function TPs2508Sandbox.TopNames(const pDir: string): TArray<string>;
begin
  SetLength(Result, 0);
  if not TDirectory.Exists(pDir) then
    Exit;
  var All: TArray<string>:= TDirectory.GetFileSystemEntries(pDir);
  SetLength(Result, Length(All));
  for var I: Integer:= 0 to High(All) do
    Result[I]:= TPath.GetFileName(All[I]);
end;

end.
