unit DLT.T4e.FeatureGen;

/// <summary>The ONE way a DLTester unit gets featuregen.exe (INTPS26, 2.6): three areas (ps2606a, ps2606b, T4fs17) each carried a copy of
/// tools\featuregen-ensure.ps1, and two shards that found the exe stale rebuilt it at the same time, into the same dcu folder and the same exe.</summary>
/// <remarks>Check and rebuild run under one named mutex per checkout, also when the exe looks current: the linker creates the file before
/// it is complete, so a check outside the mutex could hand out a half-written exe. Lock order: this mutex, then the gate of DLT.T4e.Dcc.</remarks>

interface

uses
  System.SysUtils;

/// <summary>Why the featuregen.exe of pRepo may not be used as it is: missing, or older than its own *.pas / *.dpr or the console model unit it compiles (the rule of tools\featuregen-ensure.ps1).</summary>
/// <param name="pRepo">Root of the checkout.</param>
/// <returns>The reason, '' when the exe is current.</returns>
function FeatureGenStaleReason(const pRepo: string): string;

/// <summary>Makes the featuregen.exe of pRepo current, with one rebuild however many processes or threads ask at the same time.</summary>
/// <param name="pRepo">Root of the checkout.</param>
/// <param name="pBuild">Rebuilds the exe and returns the build output; called only when the exe is missing or stale.</param>
/// <returns>The path of the current exe.</returns>
/// <exception cref="EFileNotFoundException">The rebuild failed, or another process held the mutex for longer than the wait limit.</exception>
function EnsureFeatureGen(const pRepo: string; const pBuild: TFunc<string>): string;

/// <summary>featuregen.exe for a test: FEATUREGEN_EXE when set (its freshness is the caller's choice), else the exe of this checkout, rebuilt with build\_build_featuregen_local.bat when missing or stale.</summary>
/// <returns>The path of the exe.</returns>
/// <exception cref="EFileNotFoundException">FEATUREGEN_EXE names no file, or the rebuild failed.</exception>
/// <exception cref="ET4eDcc">The compiler gate could not be entered.</exception>
function FeatureGenExe: string;

implementation

uses
  System.IOUtils,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.T4e.Dcc;

const
  FG_DIR = 'src\tools\featuregen';
  FG_BAT = 'build\_build_featuregen_local.bat';

function FeatureGenStaleReason(const pRepo: string): string;
begin
  var Dir: string:= TPath.Combine(pRepo, FG_DIR);
  var Exe: string:= TPath.Combine(Dir, 'featuregen.exe');
  if not TFile.Exists(Exe) then Exit('featuregen.exe is missing: ' + Exe);
  var Sources: TArray<string>:= TDirectory.GetFiles(Dir, '*.pas') + TDirectory.GetFiles(Dir, '*.dpr');
  var Model: string:= TPath.Combine(pRepo, 'src\tools\dl-console\DRagLint.Console.Model.pas');
  if TFile.Exists(Model) then Sources:= Sources + [Model];
  for var F: string in Sources do
    if TFile.GetLastWriteTimeUtc(F) > TFile.GetLastWriteTimeUtc(Exe) then
      Exit('featuregen.exe is older than its sources (' + ExtractFileName(F) + '): ' + Exe);
  Result:= '';
end;

function EnsureFeatureGen(const pRepo: string; const pBuild: TFunc<string>): string;
begin
  Result:= EnsureBuilt('FeatureGen', pRepo, TPath.Combine(pRepo, FG_DIR + '\featuregen.exe'),
    function: string
    begin
      Result:= FeatureGenStaleReason(pRepo);
    end,
    function: string
    begin
      Result:= if TT4eDcc.BuildOk(pBuild(), ['BUILD_EXITCODE=0'], '\[dcc\w*\] Error|: error ') then '' else FG_BAT;
    end);
end;
function FeatureGenExe: string;
begin
  Result:= GetEnvironmentVariable('FEATUREGEN_EXE');
  if Result = '' then
    Exit(EnsureFeatureGen(TDLPaths.RepoRoot,
      function: string
      begin
        Result:= TT4eDcc.RunRepoBat(TDLPaths.Repo(FG_BAT), []).Both;
      end));
  if not TFile.Exists(Result) then raise EFileNotFoundException.Create('featuregen.exe not found: ' + Result);
end;

end.