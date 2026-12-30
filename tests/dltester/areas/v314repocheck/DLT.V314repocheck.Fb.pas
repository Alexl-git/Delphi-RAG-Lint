unit DLT.V314repocheck.Fb;

/// <summary>A private embedded Firebird 4 with the engine beside it, and one work folder per test.</summary>

interface

uses
  DLT.Process;

type
  /// <summary>The scratch Firebird of one fixture.</summary>
  /// <remarks>The client files are copied from an installed Firebird 4; nothing is written there. FIREBIRD and LOCALAPPDATA of the
  /// process point into the folder until Destroy.</remarks>
  TScratchFb = class
  strict private
    FHome: string;
    FWork: string;
    FOldFirebird: string;
    FOldLocal: string;
    procedure CopyClient(const pInstalled: string);
    procedure CopyEngine;
  public
    /// <summary>Makes the folder.</summary>
    /// <param name="pTag">Name of the work folder.</param>
    constructor Create(const pTag: string);
    /// <summary>Restores the environment and drops the folder.</summary>
    destructor Destroy; override;
    /// <summary>Is a Firebird 4 installed on this machine?</summary>
    /// <returns>False = the live tests cannot run.</returns>
    class function Available: Boolean;
    /// <summary>A new empty folder for one test; later calls use it as the current directory.</summary>
    procedure NewWork;
    /// <summary>Full path of a file in the work folder.</summary>
    /// <param name="pName">File name.</param>
    /// <returns>The path.</returns>
    function P(const pName: string): string;
    /// <summary>Creates a database in the work folder and runs statements in it.</summary>
    /// <param name="pName">File name, e.g. 'a.fdb'.</param>
    /// <param name="pSql">Statements for isql.</param>
    procedure Make(const pName, pSql: string);
    /// <summary>Runs statements in an existing database.</summary>
    /// <param name="pName">File name.</param>
    /// <param name="pSql">Statements for isql.</param>
    /// <exception cref="EInvalidOpException">isql reported an error.</exception>
    procedure Sql(const pName, pSql: string);
    /// <summary>The --connection value of a database of the work folder.</summary>
    /// <param name="pName">File name.</param>
    /// <returns>With the user SYSDBA and the password PW.</returns>
    function Connection(const pName: string): string;
    /// <summary>Runs `drag-lint repo ...` in the work folder.</summary>
    /// <param name="pArgs">The sub-verb and its arguments.</param>
    /// <returns>Exit code and output.</returns>
    function Repo(const pArgs: TArray<string>): TDLProcResult;
  end;

const
  /// <summary>The password of the scratch connections; it must not show in any output.</summary>
  PW = 'Kx3s3cr3tPw';

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.WorkDir;

const
  FB_HOMES: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl-hyg:ok an installed Firebird 4 the test copies files FROM (read only); nothing is written there  // dl:ok hardcoded-absolute-path@2ea9 -- REVIEWED 2026-12-30 REPOCHECK314: as DLT.T3s8.RepoCliAlter
  ENGINE_DLL = 'plugins\engine13.dll';
  LIMIT_MS = 300000;

function InstalledHome: string;
var
  VHome: string;
begin
  Result := '';
  for VHome in FB_HOMES do
    if TFile.Exists(TPath.Combine(VHome, ENGINE_DLL)) then
      Exit(VHome);
end;

procedure SetOrClear(const pName, pValue: string);
begin
  SetEnvironmentVariable(PChar(pName), if pValue = '' then nil else PChar(pValue));
end;

class function TScratchFb.Available: Boolean;
begin
  Result := InstalledHome <> '';
end;

constructor TScratchFb.Create(const pTag: string);
begin
  inherited Create;
  FHome := TDLWorkDir.New(pTag);
  FOldFirebird := GetEnvironmentVariable('FIREBIRD');
  FOldLocal := GetEnvironmentVariable('LOCALAPPDATA');
  CopyClient(InstalledHome);
  CopyEngine;
  TDirectory.CreateDirectory(P('local'));
  SetOrClear('FIREBIRD', FHome);
  SetOrClear('LOCALAPPDATA', TPath.Combine(FHome, 'local'));
end;

destructor TScratchFb.Destroy;
begin
  SetOrClear('FIREBIRD', FOldFirebird);
  SetOrClear('LOCALAPPDATA', FOldLocal);
  TDLWorkDir.Drop(FHome);
  inherited;
end;

procedure TScratchFb.CopyClient(const pInstalled: string);
var
  VName: string;
begin
  FWork := FHome;
  TDirectory.CreateDirectory(TPath.Combine(FHome, 'plugins'));
  for VName in ['fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe', ENGINE_DLL] do
    TFile.Copy(TPath.Combine(pInstalled, VName), TPath.Combine(FHome, VName), True);
  for VName in ['intl', 'tzdata'] do
    TDirectory.Copy(TPath.Combine(pInstalled, VName), TPath.Combine(FHome, VName));
  for VName in TDirectory.GetFiles(pInstalled, '*.*') do
    if StartsText('icu', ExtractFileName(VName)) or StartsText('msvcp', ExtractFileName(VName)) or
      StartsText('vcruntime', ExtractFileName(VName)) or StartsText('zlib', ExtractFileName(VName)) then
      TDLWorkDir.CopyInto(VName, FHome);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FHome, 'firebird.conf'), 'Providers = Engine13'#10'ServerMode = Super'#10'DefaultDbCachePages = 256'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FHome, 'databases.conf'), '');
end;

{ The engine loads the fbclient.dll beside it. }
procedure TScratchFb.CopyEngine;
var
  VFile: string;
begin
  for VFile in TDirectory.GetFiles(ExtractFilePath(TDLPaths.EngineExe), '*.dll') do
    TFile.Copy(VFile, TPath.Combine(FHome, ExtractFileName(VFile)), True);
  TFile.Copy(TDLPaths.EngineExe, TPath.Combine(FHome, 'drag-lint.exe'), True);
end;

procedure TScratchFb.NewWork;
begin
  FWork := TPath.Combine(FHome, 'w' + TDLWorkDir.UniqueTag);
  TDirectory.CreateDirectory(FWork);
end;

function TScratchFb.P(const pName: string): string;
begin
  Result := TPath.Combine(FWork, pName);
end;

procedure TScratchFb.Make(const pName, pSql: string);
var
  VScript: string;
begin
  VScript := P('create.sql');
  TDLWorkDir.WriteAsciiCrlf(VScript, 'CREATE DATABASE ''' + P(pName) + ''' USER ''SYSDBA'' PAGE_SIZE 8192 DEFAULT CHARACTER SET UTF8;'#10);
  TDLProcess.Run(TPath.Combine(FHome, 'isql.exe'), ['-q', '-i', VScript], FWork, LIMIT_MS);
  Sql(pName, pSql);
end;

procedure TScratchFb.Sql(const pName, pSql: string);
var
  VScript: string;
  VRun: TDLProcResult;
begin
  VScript := P('run.sql');
  TDLWorkDir.WriteAsciiCrlf(VScript, 'SET BAIL ON;'#10 + pSql + #10'COMMIT;'#10);
  VRun := TDLProcess.Run(TPath.Combine(FHome, 'isql.exe'), ['-q', '-user', 'SYSDBA', '-i', VScript, P(pName)], FWork, LIMIT_MS);
  if (VRun.ExitCode <> 0) or VRun.Both.Contains('Statement failed') then
    raise EInvalidOpException.Create('isql: ' + VRun.Both);
end;

function TScratchFb.Connection(const pName: string): string;
begin
  Result := 'Database=' + P(pName) + ';User_Name=SYSDBA;Password=' + PW;
end;

function TScratchFb.Repo(const pArgs: TArray<string>): TDLProcResult;
begin
  Result := TDLProcess.Run(TPath.Combine(FHome, 'drag-lint.exe'), TArray<string>.Create('repo') + pArgs, FWork, LIMIT_MS);
end;

end.
