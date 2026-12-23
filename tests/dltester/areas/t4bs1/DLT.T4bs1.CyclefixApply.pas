unit DLT.T4bs1.CyclefixApply;

/// <summary>Shared helpers of the `cycles --fix --apply` twins (run_cyclefix_atomic.ps1, run_cyclefix_cancel.ps1): a circular-demo copy that is indexed, one spawned `cycles --fix` run with per-spawn environment variables and a parsed JSON document, and the byte / mtime tree hashes the rollback checks compare.</summary>
/// <remarks>Every spawn is a real child process (DLT.Process), because the checks need per-spawn environment variables and the cancel twin needs a live child. The platform library is NOT copied: every run passes a scratch copy of the platform library, as run_cyclefix_a1_reindex.ps1 does; circular-demo uses no library unit. Not thread-safe; one TCfa per fixture, owned by the creating test.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  DLT.T2c4.Common;

type
  /// <summary>One indexed copy of circular-demo.</summary>
  TCfaDemo = record
    /// <summary>Folder of the copy.</summary>
    Proj: string;
    /// <summary>CircularDemo.dproj of the copy.</summary>
    Dproj: string;
    /// <summary>Index of the copy.</summary>
    Db: string;
  end;

  /// <summary>One `cycles --fix` run.</summary>
  TCfaRun = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>stdout.</summary>
    Out: string;
    /// <summary>stderr.</summary>
    Err: string;
    /// <summary>The parsed stdout document (owned by the TCfa); nil when stdout held no JSON object.</summary>
    Json: TJSONValue;
  end;

  /// <summary>Per-fixture helper; owns the parsed JSON documents.</summary>
  TCfa = class  // dl:ok high-response@4603 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: one helper class per ported runner script calls many engine entry points by design
  strict private
    FFx: TC4Fx;
    FKeep: TObjectList<TJSONValue>;
    FLib: string;
  public
    /// <summary>The scratch copy of the platform library every run passes as --library-db; made on first use (the plan needs the ancestry of TComponent).</summary>
    /// <returns>Absolute path.</returns>
    /// <exception cref="EFileNotFoundException">The platform library is missing.</exception>
    function LibraryPath: string;
    /// <summary>Makes the helper.</summary>
    /// <param name="pFx">The scratch folder; not owned.</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>Frees the parsed documents.</summary>
    destructor Destroy; override;
    /// <summary>Copies circular-demo (sources only) and indexes the copy (the runners' New-Demo / New-BomDemo).</summary>
    /// <param name="pTag">Name of the copy.</param>
    /// <param name="pBom">True: DemoGagePort.pas gets a UTF-8 BOM, a recovery.txt is planted and every file gets a fixed old mtime before the index is built.</param>
    /// <returns>The copy.</returns>
    function NewDemo(const pTag: string; pBom: Boolean = False): TCfaDemo;  // dl:ok default-parameter@0290 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: private-style helper mirroring the runners' New-Demo / New-BomDemo pair; splitting it would duplicate the whole copy-and-index body
    /// <summary>`cycles --fix --build-timeout 1800 --project .. --db .. --library-db <copy>` plus the extra arguments, as JSON by default.</summary>
    /// <param name="pD">The copy.</param>
    /// <param name="pExtra">Extra arguments (--unit, --apply ...).</param>
    /// <param name="pEnv">Environment variables for this one spawn as NAME=VALUE.</param>
    /// <param name="pJson">True to add --format json and parse stdout.</param>
    /// <returns>The run.</returns>
    function Fix(const pD: TCfaDemo; const pExtra, pEnv: array of string; pJson: Boolean = True): TCfaRun;  // dl:ok default-parameter@ccc6 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: mirrors the runners' Run-Fix -Json switch
    /// <summary>The first cycle object of a run.</summary>
    /// <param name="pRun">The run.</param>
    /// <returns>cycles[0], or nil.</returns>
    class function Cy(const pRun: TCfaRun): TJSONValue;
    /// <summary>The runners' Get-TreeHash: every file below the folder except build output, as one comparable string.</summary>
    /// <param name="pDir">The folder.</param>
    /// <param name="pStamps">True to add the last-write ticks (the runners' Get-TreeStamps).</param>
    /// <returns>Sorted rel-path=sha256 entries joined by ';'.</returns>
    class function TreeHash(const pDir: string; pStamps: Boolean = False): string;  // dl:ok default-parameter@cc2b -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: mirrors Get-TreeHash / Get-TreeStamps, which differ by one column only
    /// <summary>SHA-256 of a file.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>Upper-case hex.</returns>
    class function Sha(const pPath: string): string;
    /// <summary>The .BCK&lt;n&gt; backups directly in a folder.</summary>
    /// <param name="pDir">The folder.</param>
    /// <returns>Full paths.</returns>
    class function Backups(const pDir: string): TArray<string>;
    /// <summary>Text of a file that another process may hold open for writing.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The text, '' when missing.</returns>
    class function SharedText(const pPath: string): string;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Defaults,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5.Common;

constructor TCfa.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FKeep:= TObjectList<TJSONValue>.Create(True);
end;

destructor TCfa.Destroy;
begin
  FKeep.Free;
  inherited Destroy;
end;

class function TCfa.Sha(const pPath: string): string;
begin
  Result:= THashSHA2.GetHashStringFromFile(pPath, THashSHA2.TSHA2Version.SHA256).ToUpper;
end;

class function TCfa.SharedText(const pPath: string): string;
begin
  Result:= '';
  if not TFile.Exists(pPath) then
    Exit;
  var Fs: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    var Sr: TStreamReader:= TStreamReader.Create(Fs, TEncoding.UTF8);
    try
      Result:= Sr.ReadToEnd;
    finally
      Sr.Free;
    end;
  finally
    Fs.Free;
  end;
end;

class function TCfa.Backups(const pDir: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pDir) do
    if TRegEx.IsMatch(TPath.GetFileName(F), '\.BCK\d+$') then  // dl:ok regex-created-in-loop@26f6 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
      Result:= Result + [F];
end;

class function TCfa.TreeHash(const pDir: string; pStamps: Boolean): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
  var Items: TArray<string>:= nil;
  var Root: string:= IncludeTrailingPathDelimiter(pDir);
  for var F: string in Files do
  begin
    var Rel: string:= F.Substring(Length(Root) - 1);
    if ContainsText(Rel, '\Win32\') or ContainsText(Rel, '\Win64\') or ContainsText(Rel, '\__history\') or ContainsText(Rel, '\__recovery\') then
      Continue;
    if MatchText(LowerCase(TPath.GetExtension(F)), ['.dcu', '.exe', '.res', '.identcache', '.local', '.stat', '.dsk', '.map', '.rsm', '.drc']) then
      Continue;
    var E: string:= Rel + '=' + Sha(F);
    if pStamps then
      E:= E + '@' + IntToStr(Round(TFile.GetLastWriteTimeUtc(F) * MSecsPerDay));
    Items:= Items + [E];
  end;
  TArray.Sort<string>(Items, TStringComparer.Ordinal);
  Result:= string.Join(';', Items);
end;

function TCfa.LibraryPath: string;
begin
  if FLib = '' then
  begin
    var Src: string:= 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@42ad -- REVIEWED 2026-12-23 LINTSWEEP24: the runner own default path (RAD Studio 37.0 / platform library), read-only; an env override exists where the runner had one
    if not TFile.Exists(Src) then
      raise EFileNotFoundException.Create('no platform library to copy: ' + Src);
    FLib:= FFx.P('library-copy.sqlite');
    TFile.Copy(Src, FLib, True);
  end;
  Result:= FLib;
end;

function TCfa.NewDemo(const pTag: string; pBom: Boolean): TCfaDemo;
begin
  Result.Proj:= TT3s5.Tree(FFx, 'circular-demo', pTag + '-proj', True);
  Result.Dproj:= TPath.Combine(Result.Proj, 'CircularDemo.dproj');
  Result.Db:= FFx.P(pTag + '.sqlite');
  if pBom then
  begin
    var Gp: string:= TPath.Combine(Result.Proj, 'DemoGagePort.pas');
    var Hdr: TBytes:= [$EF, $BB, $BF];
    TFile.WriteAllBytes(Gp, Hdr + TFile.ReadAllBytes(Gp));
    TFile.WriteAllText(TPath.Combine(Result.Proj, 'recovery.txt'), '[2020-01-01 00:00:00] an earlier run'#13#10, TEncoding.ASCII);
    for var F: string in TDirectory.GetFiles(Result.Proj) do
      TFile.SetLastWriteTimeUtc(F, EncodeDate(2021, 3, 4) + EncodeTime(5, 6, 7, 0));
  end;
  TT3.Go(FFx, ['index', '--project', Result.Dproj, '--db', Result.Db]);
end;

function TCfa.Fix(const pD: TCfaDemo; const pExtra, pEnv: array of string; pJson: Boolean): TCfaRun;
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', '1800', '--project', pD.Dproj, '--db', pD.Db, '--library-db', LibraryPath];
  for var S: string in pExtra do
    A:= A + [S];
  if pJson then
    A:= A + ['--format', 'json'];
  for var E: string in pEnv do
    SetEnvironmentVariable(PChar(E.Substring(0, E.IndexOf('='))), PChar(E.Substring(E.IndexOf('=') + 1)));
  var R: TDLProcResult;
  try
    R:= TDLProcess.Run(TT3.Exe, A, FFx.Work, 900000);  // dl:ok large-magic-number@9d59, magic-literal@9d59 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: generous child limit (a build runs inside)
  finally
    for var E: string in pEnv do
      SetEnvironmentVariable(PChar(E.Substring(0, E.IndexOf('='))), nil);
  end;
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.Json:= nil;
  if pJson then
  begin
    var B: Integer:= R.StdOut.IndexOf('{');
    if B >= 0 then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
      if Assigned(J) then
      begin
        FKeep.Add(J);
        Result.Json:= J;
      end;
    end;
  end;
end;

class function TCfa.Cy(const pRun: TCfaRun): TJSONValue;
begin
  Result:= nil;
  if Assigned(pRun.Json) then
    Result:= pRun.Json.FindValue('cycles[0]');
end;

end.
