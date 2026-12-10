unit DLT.T4e8.RefactLab;

/// <summary>The project / plan / tree-hash helpers the refact runners (run_refact_redundant_cast / _narrow_param / _lazy_init)
/// share: copy a fixture project folder, index it, run an engine verb with JSON on stdout, hash a tree, count bare LF and build
/// the project with msbuild under the compile gate.</summary>
/// <remarks>The project copies live in the scratch folder of the TT4e8Fx given to Create. Every compile (msbuild here, the
/// engine's own compile gate in --apply runs) holds one TT4eDcc slot. Not thread-safe.</remarks>

interface

uses
  System.JSON,
  DLT.Process,  // dl:ok uses-movable-to-implementation@d915 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
  DLT.T2c4.Common,
  DLT.T4e8.Common;

type
  /// <summary>One copied fixture project.</summary>
  TT4e8Proj = record
    /// <summary>Project folder.</summary>
    Dir: string;
    /// <summary>The index DB (p.sqlite in Dir).</summary>
    Db: string;
    /// <summary>The .dproj.</summary>
    Proj: string;
  end;

  /// <summary>Driver of the refact twins.</summary>
  TT4e8Refact = class
  strict private
    FFx: TT4e8Fx;
    FFixture: string;
    FDproj: string;
  public
    /// <summary>Starts the driver.</summary>
    /// <param name="pFx">Scratch owner (engine route).</param>
    /// <param name="pFixtureRel">Repo-relative fixture folder.</param>
    /// <param name="pDproj">.dproj file name inside it.</param>
    constructor Create(pFx: TT4e8Fx; const pFixtureRel, pDproj: string);
    /// <summary>Copies the fixture folder (recursive) to a scratch subfolder and indexes it (New-Project).</summary>
    /// <param name="pName">Scratch subfolder name.</param>
    /// <returns>The project.</returns>
    /// <exception cref="ET4e8">The index run did not exit 0.</exception>
    function NewProject(const pName: string): TT4e8Proj;
    /// <summary>Runs the engine with stdout only (stderr dropped, as Run-Json / Plan-Json do) and parses the JSON.</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pGated">True: one TT4eDcc slot is held (an --apply that runs the compile gate).</param>
    /// <returns>Exit code, stdout, JSON (nil when none; owned by the Fx).</returns>
    function RunJson(const pArgs: array of string; pGated: Boolean = False): TC4Res;  // dl:ok default-parameter@118b -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the default is the runner common case
    /// <summary>Re-indexes a project (`index --project --db --library-db none`).</summary>
    /// <param name="pP">The project.</param>
    procedure Reindex(const pP: TT4e8Proj);
    /// <summary>The runners' Tree-Hash: name|mtime seconds|SHA1 of every file but build output, newline-joined.</summary>
    /// <param name="pDir">Folder.</param>
    /// <returns>The fingerprint.</returns>
    class function TreeHash(const pDir: string): string;
    /// <summary>Number of LF bytes not preceded by CR.</summary>
    /// <param name="pPath">File.</param>
    /// <returns>The count.</returns>
    class function BareLf(const pPath: string): Integer;
    /// <summary>msbuild Debug/Win64 of a project under the gate (Build-Project); exit code is BUILD_EXITCODE.</summary>
    /// <param name="pProj">The .dproj.</param>
    /// <param name="pTag">Distinct bat name.</param>
    /// <returns>True when msbuild exited 0.</returns>
    function Build(const pProj, pTag: string): Boolean;
    /// <summary>JSON string at a dotted path ('gate.refusal'), '' when absent.</summary>
    /// <param name="pJ">JSON.</param>
    /// <param name="pPath">Path.</param>
    /// <returns>The text.</returns>
    class function Str(pJ: TJSONValue; const pPath: string): string;
    /// <summary>JSON array at a dotted path, nil when absent.</summary>
    /// <param name="pJ">JSON.</param>
    /// <param name="pPath">Path.</param>
    /// <returns>The array (owned by the document).</returns>
    class function Arr(pJ: TJSONValue; const pPath: string): TJSONArray;
    /// <summary>Length of the array at a path; 0 when absent (the runners' @($x.arr).Count on an empty list).</summary>
    /// <param name="pJ">JSON.</param>
    /// <param name="pPath">Path.</param>
    /// <returns>The count.</returns>
    class function ArrLen(pJ: TJSONValue; const pPath: string): Integer;
    /// <summary>True when the JSON value at a path is boolean true.</summary>
    /// <param name="pJ">JSON.</param>
    /// <param name="pPath">Path.</param>
    /// <returns>Whether it is true.</returns>
    class function IsTrue(pJ: TJSONValue; const pPath: string): Boolean;
    /// <summary>Integer at a path, 0 when absent.</summary>
    /// <param name="pJ">JSON.</param>
    /// <param name="pPath">Path.</param>
    /// <returns>The number.</returns>
    class function Int(pJ: TJSONValue; const pPath: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.T4e.Dcc;

const
  SKIP_EXT: array[0..11] of string = ('.sqlite', '.dcu', '.exe', '.rsm', '.map', '.drc', '.sqlite-wal', '.sqlite-shm', '.res',
    '.identcache', '.local', '.log');

constructor TT4e8Refact.Create(pFx: TT4e8Fx; const pFixtureRel, pDproj: string);
begin
  inherited Create;
  FFx:= pFx;
  FFixture:= TDLPaths.Repo(pFixtureRel);
  FDproj:= pDproj;
end;

function TT4e8Refact.NewProject(const pName: string): TT4e8Proj;
begin
  Result.Dir:= FFx.P(pName);
  TDirectory.Copy(FFixture, Result.Dir);
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  Result.Proj:= TPath.Combine(Result.Dir, FDproj);
  var R: TC4Res:= FFx.IndexProj(Result.Proj, Result.Db, ['--library-db', 'none']);
  if R.Code <> 0 then
    raise ET4e8.Create('index ' + pName + ' exit ' + R.Code.ToString);
end;

function TT4e8Refact.RunJson(const pArgs: array of string; pGated: Boolean): TC4Res;  // dl:ok boolean-flag-parameter@2e26 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var Was: Boolean:= FFx.OutOnly;
  FFx.OutOnly:= True;
  var Held: IT4eSlot:= nil; // dl:ok write-only-local@a59a -- REVIEWED 2026-12-07 DTEST4E t4e8: the reference IS the held gate slot; dropping it releases the slot
  try
    if pGated then
      Held:= TT4eDcc.Slot(False);
    Result:= FFx.Run(pArgs);
  finally
    Held:= nil;
    FFx.OutOnly:= Was;
  end;
end;

procedure TT4e8Refact.Reindex(const pP: TT4e8Proj);
begin
  FFx.IndexProj(pP.Proj, pP.Db, ['--library-db', 'none']);
end;

class function TT4e8Refact.TreeHash(const pDir: string): string;
begin
  var Rows: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    begin
      var Ext: string:= LowerCase(TPath.GetExtension(F));
      var Skip: Boolean:= False;
      for var X: string in SKIP_EXT do
        if Ext = X then
          Skip:= True;
      if Skip or F.Contains('\Win64\') or F.Contains('\__history\') then
        Continue;
      var H: THashSHA1:= THashSHA1.Create;
      H.Update(TFile.ReadAllBytes(F));
      var Secs: Int64:= DateTimeToUnix(TFile.GetLastWriteTimeUtc(F), False);
      Rows.Add(F + '|' + Secs.ToString + '|' + H.HashAsString);
    end;
    Rows.Sort(TComparer<string>.Default);
    Result:= string.Join(#10, Rows.ToArray);
  finally
    Rows.Free;
  end;
end;

class function TT4e8Refact.BareLf(const pPath: string): Integer;
begin
  Result:= 0;
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  for var I: Integer:= 0 to High(B) do
    if (B[I] = 10) and ((I = 0) or (B[I - 1] <> 13)) then  // dl:ok magic-literal@1515 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Inc(Result);
end;

function TT4e8Refact.Build(const pProj, pTag: string): Boolean;
begin
  var R: TDLProcResult:= TT4e8.GatedBat(FFx.Work, pTag + '.bld.bat', ['cd /d "' + TPath.GetDirectoryName(pProj) + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + TPath.GetFileName(pProj) + '"']);
  Result:= R.StdOut.Contains('BUILD_EXITCODE=0');
end;

class function TT4e8Refact.Str(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if (V <> nil) and not (V is TJSONNull) then  // dl:ok is-not-operator@0faa -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner not-is shape
    Result:= V.Value;
end;

class function TT4e8Refact.Arr(pJ: TJSONValue; const pPath: string): TJSONArray;
begin
  Result:= nil;
  if pJ <> nil then
    Result:= pJ.FindValue(pPath) as TJSONArray;
end;

class function TT4e8Refact.ArrLen(pJ: TJSONValue; const pPath: string): Integer;
begin
  Result:= 0;
  var A: TJSONArray:= Arr(pJ, pPath);
  if A <> nil then
    Result:= A.Count;
end;

class function TT4e8Refact.IsTrue(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= (pJ <> nil) and (pJ.FindValue(pPath) is TJSONTrue);
end;

class function TT4e8Refact.Int(pJ: TJSONValue; const pPath: string): Integer;
begin
  Result:= StrToIntDef(Str(pJ, pPath), 0);
end;

end.
