unit DLT.Ps2602b.Common;

/// <summary>Shared helpers of the ps2602b twins: private builds of the data-module exes and their test programs, scoped environment variables, and "not reached" / SKIP bookkeeping.</summary>
/// <remarks>The runners built into the checkout, where other twins (t4e10 PipemodFb, ps2509 conformance) rebuild and run the same exes at the same time. Here each bat gets an output folder of this process (its optional first argument), so no other shard can lock or replace an exe a test uses. Not thread-safe.</remarks>

interface

uses
  DLT.T2c4.Common;

type
  /// <summary>One exe a twin builds for itself.</summary>
  TPrivateExe = record
    /// <summary>Path of the exe, in the private folder.</summary>
    Path: string;
    /// <summary>True when the bat reported BUILD_EXITCODE=0 without a compiler error and the exe exists.</summary>
    Ok: Boolean;
    /// <summary>What a red build check shows; starts with SKIP when a prebuilt exe was used.</summary>
    Detail: string;
    /// <summary>Builds pName once per process (a second call returns the same exe).</summary>
    /// <param name="pBat">Repo-relative build bat; it takes the output folder as its first argument.</param>
    /// <param name="pName">Exe file name.</param>
    /// <returns>The exe.</returns>
    /// <remarks>Env DL_PS2602B_EXES names a folder with ready exes (the runners' -SkipBuild): an exe found there is used as is. The RED proofs put a stub there.</remarks>
    class function Build(const pBat, pName: string): TPrivateExe; static;
  end;

/// <summary>Sets an environment variable of this process; '' removes it.</summary>
/// <param name="pName">Variable name.</param>
/// <param name="pValue">New value.</param>
/// <returns>The previous value, '' when it was not set.</returns>
function SwapEnv(const pName, pValue: string): string;

/// <summary>Records every id from the first one the script did not reach.</summary>
/// <param name="pRec">Recorder; its checks were added in the order of pIds.</param>
/// <param name="pIds">All ids of the twin.</param>
/// <param name="pOk">True for a SKIP, False when the script stopped early.</param>
/// <param name="pWhy">Reason.</param>
procedure Rest(pRec: TC4Rec; const pIds: TArray<string>; pOk: Boolean; const pWhy: string);

/// <summary>A work folder short enough for the BDE (its net folder takes at most 126 characters): TDLWorkDir.New when that is
/// short, else a folder of its own under %LOCALAPPDATA%, whatever temp folder the run has.</summary>
/// <param name="pTag">Tag of the folder.</param>
/// <returns>The new folder; drop it with TDLWorkDir.Drop.</returns>
function NewShortWork(const pTag: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.WorkDir;

const
  ENV_EXES = 'DL_PS2602B_EXES';
  BUILD_ERROR = '\[dcc\w*\] Error|: error |Fatal: | Error: ';
  LOG_TAIL = 800;
  WORK_MAX = 60;  { leaves room for the fixture folders and the module's bde-private below it }
  EXE_SUBDIR = 'pipemod\exe';  { as deep as tests\pipemod\firebird: PipeModFirebirdTests.exe reads ..\..\fieldrepo\ from its own folder }

var
  GBuilt: TDictionary<string, TPrivateExe>;
  GDirs: TArray<string>;

function SwapEnv(const pName, pValue: string): string;
begin
  Result:= GetEnvironmentVariable(pName);
  SetEnvironmentVariable(PChar(pName), if pValue = '' then nil else PChar(pValue));
end;

procedure Rest(pRec: TC4Rec; const pIds: TArray<string>; pOk: Boolean; const pWhy: string);
begin
  for var I: Integer:= pRec.Count to High(pIds) do
    pRec.Add(pIds[I], pOk, pWhy);
end;

function NewShortWork(const pTag: string): string;
begin
  Result:= TDLWorkDir.New(pTag);
  if Length(Result) <= WORK_MAX then Exit;
  TDLWorkDir.Drop(Result);
  Result:= TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'dlt-' + pTag + '-' + TDLWorkDir.UniqueTag);
  TDirectory.CreateDirectory(Result);
end;

class function TPrivateExe.Build(const pBat, pName: string): TPrivateExe;
begin
  if GBuilt.TryGetValue(pName, Result) then
    Exit;
  var Ready: string:= GetEnvironmentVariable(ENV_EXES);
  if (Ready <> '') and TFile.Exists(TPath.Combine(Ready, pName)) then
  begin
    Result.Path:= TPath.Combine(Ready, pName);
    Result.Ok:= True;
    Result.Detail:= 'SKIP: prebuilt ' + Result.Path;
  end
  else
  begin
    var Root: string:= TDLWorkDir.New('ps2602bexe');
    GDirs:= GDirs + [Root];
    var Dir: string:= TPath.Combine(Root, EXE_SUBDIR);
    TDirectory.CreateDirectory(Dir);
    var R: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo(pBat), [Dir]);
    var Log: string:= R.Both;
    Result.Path:= TPath.Combine(Dir, pName);
    Result.Ok:= TT4eDcc.BuildOk(Log, ['BUILD_EXITCODE=0'], BUILD_ERROR) and TFile.Exists(Result.Path);
    Result.Detail:= Copy(Log, Length(Log) - LOG_TAIL, LOG_TAIL);
  end;
  GBuilt.Add(pName, Result);
end;

initialization
  GBuilt:= TDictionary<string, TPrivateExe>.Create;

finalization
  for var Dir: string in GDirs do
    TDLWorkDir.Drop(Dir);
  GBuilt.Free;

end.
