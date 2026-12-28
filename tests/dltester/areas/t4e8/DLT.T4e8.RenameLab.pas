unit DLT.T4e8.RenameLab;

/// <summary>The lab helper the three rename runners (run_rename_delegation / _dotted_specifier / _recpath's sibling shape) share:
/// copy a fixture project, index it against a stub library, `rename --plan --json`, gated `rename --apply` (the engine runs the
/// compile gate itself) and a gated msbuild of the lab with the exe run afterwards.</summary>
/// <remarks>Every compile (msbuild of the lab, the engine's own compile gate) holds one TT4eDcc slot. The lab lives in the
/// scratch folder of the TT4e8Fx given to Create; nothing is written into the checkout.</remarks>

interface

uses
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T4e8.Common;

type
  /// <summary>One copied lab: the project folder, its .dproj and its DB.</summary>
  TT4e8Lab = record
    /// <summary>Project folder (scratch).</summary>
    Root: string;
    /// <summary>The .dproj in Root.</summary>
    Dproj: string;
    /// <summary>The index DB of the lab.</summary>
    Db: string;
  end;

  /// <summary>The shared lab driver of the rename twins.</summary>
  /// <remarks>Not thread-safe. Borrows the TT4e8Fx; the caller frees both.</remarks>
  TT4e8RenameLab = class
  strict private
    FFx: TT4e8Fx;
    FFixture: string;
    FProj: string;
    FUseUnit: string;
    FCount: Integer;
    FLib: string;
  public
    /// <summary>Starts a lab driver.</summary>
    /// <param name="pFx">Scratch owner (engine route).</param>
    /// <param name="pFixtureRel">Repo-relative fixture folder holding the .pas/.dpr/.dproj files and an extra\ folder.</param>
    /// <param name="pProj">Project base name (e.g. DelRen): .dproj and exe.</param>
    /// <param name="pUseUnit">The unit whose DCCReference an extra unit is inserted after.</param>
    constructor Create(pFx: TT4e8Fx; const pFixtureRel, pProj, pUseUnit: string);
    /// <summary>Indexes tests\fixtures\refactor\rename\libstub\LibStub.pas into the lab library DB.</summary>
    /// <exception cref="ET4e8">The stub library DB was not written.</exception>
    procedure IndexStubLibrary;
    /// <summary>Copies the fixture (plus one extra unit referenced from the .dproj, never compiled) and indexes it.</summary>
    /// <param name="pExtra">File name under the fixture's extra\ folder; '' for none.</param>
    /// <returns>The lab.</returns>
    function NewLab(const pExtra: string = ''): TT4e8Lab;  // dl:ok default-parameter@a850 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the default is the runner common case
    /// <summary>`rename --kind symbol --name Q --to To --plan --json` (stdout only, as the runner discards stderr).</summary>
    /// <param name="pLab">The lab.</param>
    /// <param name="pQ">Qualified name.</param>
    /// <param name="pTo">New name.</param>
    /// <returns>Exit code, stdout, parsed JSON (owned by the Fx).</returns>
    function Plan(const pLab: TT4e8Lab; const pQ, pTo: string): TC4Res;
    /// <summary>`rename ... --apply --no-backup --build-timeout 600`, the engine's compile gate run under one gate slot.</summary>
    /// <param name="pLab">The lab.</param>
    /// <param name="pQ">Qualified name.</param>
    /// <param name="pTo">New name.</param>
    /// <returns>Exit code and merged output.</returns>
    function Apply(const pLab: TT4e8Lab; const pQ, pTo: string): TDLProcResult;
    /// <summary>msbuild Debug/Win64 of the lab .dproj under the gate (Build-Lab).</summary>
    /// <param name="pRoot">Project folder.</param>
    /// <returns>The build result; its output ends with BUILD_EXITCODE=n.</returns>
    function BuildLab(const pRoot: string): TDLProcResult;
    /// <summary>Runs the newest lab exe under pRoot (Stdout-Of) and returns its merged output.</summary>
    /// <param name="pRoot">Project folder.</param>
    /// <returns>The output, or '&lt;no exe&gt;'.</returns>
    function StdoutOf(const pRoot: string): string;
    /// <summary>Reads a lab file as ASCII text.</summary>
    /// <param name="pPath">File.</param>
    /// <returns>The text.</returns>
    function TextOf(const pPath: string): string;
    /// <summary>The runners' @($json.name).Count: the array length, 1 when the property is absent or JSON is nil
    /// (PowerShell wraps $null in a one-element array).</summary>
    /// <param name="pJ">Parsed plan JSON.</param>
    /// <param name="pName">Property name.</param>
    /// <returns>The count.</returns>
    class function ArrCount(pJ: TJSONValue; const pName: string): Integer;
    /// <summary>The string elements of a JSON array property, '' for none.</summary>
    /// <param name="pJ">Parsed plan JSON.</param>
    /// <param name="pName">Property name.</param>
    /// <returns>The elements joined by ','.</returns>
    class function JoinStrings(pJ: TJSONValue; const pName: string): string;
    /// <summary>The `kind` of every refusal of a plan, joined by ','.</summary>
    /// <param name="pJ">Parsed plan JSON.</param>
    /// <returns>The kinds.</returns>
    class function RefusalKinds(pJ: TJSONValue): string;
    /// <summary>The lab library DB path.</summary>
    /// <returns>The path.</returns>
    property Lib: string read FLib;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4e.Dcc;

const
  BUILD_TIMEOUT_S = '600';

constructor TT4e8RenameLab.Create(pFx: TT4e8Fx; const pFixtureRel, pProj, pUseUnit: string);
begin
  inherited Create;
  FFx:= pFx;
  FFixture:= TDLPaths.Repo(pFixtureRel);
  FProj:= pProj;
  FUseUnit:= pUseUnit;
  FLib:= pFx.P('lib.sqlite');
end;

procedure TT4e8RenameLab.IndexStubLibrary;
begin
  var LibDir: string:= FFx.P('libsrc');
  TDirectory.CreateDirectory(LibDir);
  TFile.Copy(TDLPaths.Repo('tests\fixtures\refactor\rename\libstub\LibStub.pas'), TPath.Combine(LibDir, 'LibStub.pas'), True);
  FFx.Run(['index', LibDir, '--db', FLib, '--library-db', 'none']);
  if not TFile.Exists(FLib) then
    raise ET4e8.Create('stub library DB not written: ' + FLib);
end;

function TT4e8RenameLab.NewLab(const pExtra: string): TT4e8Lab;
begin
  Inc(FCount);
  Result.Root:= FFx.P('p' + FCount.ToString);
  TDirectory.CreateDirectory(Result.Root);
  for var Ext: string in ['*.pas', '*.dpr', '*.dproj'] do
    for var F: string in TDirectory.GetFiles(FFixture, Ext) do
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  Result.Dproj:= TPath.Combine(Result.Root, FProj + '.dproj');
  if pExtra <> '' then
  begin
    TFile.Copy(TPath.Combine(TPath.Combine(FFixture, 'extra'), pExtra), TPath.Combine(Result.Root, pExtra), True);
    var Ref: string:= '<DCCReference Include="' + FUseUnit + '"/>';
    TFile.WriteAllText(Result.Dproj, TFile.ReadAllText(Result.Dproj, TEncoding.ASCII).Replace(Ref,
      Ref + '<DCCReference Include="' + pExtra + '"/>'), TEncoding.ASCII);
  end;
  Result.Db:= Result.Root + '.sqlite';
  FFx.IndexProj(Result.Dproj, Result.Db, ['--library-db', 'none']);
end;

function TT4e8RenameLab.Plan(const pLab: TT4e8Lab; const pQ, pTo: string): TC4Res;
begin
  var Was: Boolean:= FFx.OutOnly;
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(['rename', '--kind', 'symbol', '--name', pQ, '--to', pTo, '--db', pLab.Db, '--library-db', FLib, '--plan',
      '--json']);
  finally
    FFx.OutOnly:= Was;
  end;
end;

function TT4e8RenameLab.Apply(const pLab: TT4e8Lab; const pQ, pTo: string): TDLProcResult;
begin
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['rename', '--kind', 'symbol', '--name', pQ, '--to', pTo, '--db', pLab.Db,
    '--library-db', FLib, '--project', pLab.Dproj, '--build-timeout', BUILD_TIMEOUT_S, '--build-in-project', '--apply', '--no-backup'], FFx.Work);
end;

function TT4e8RenameLab.BuildLab(const pRoot: string): TDLProcResult;
begin
  Result:= TT4e8.GatedBat(FFx.Work, TPath.GetFileName(pRoot) + '.bld.bat', ['cd /D "' + pRoot + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal ' + FProj + '.dproj']);
end;

function TT4e8RenameLab.StdoutOf(const pRoot: string): string;
begin
  var Best: string:= '';
  for var F: string in TDirectory.GetFiles(pRoot, FProj + '.exe', TSearchOption.soAllDirectories) do
    if (Best = '') or (TFile.GetLastWriteTime(F) > TFile.GetLastWriteTime(Best)) then
      Best:= F;
  if Best = '' then
    Exit('<no exe>');
  Result:= TDLProcess.Run(Best, [], TPath.GetDirectoryName(Best)).Both;
end;

function TT4e8RenameLab.TextOf(const pPath: string): string;  // dl:ok method-could-be-static@1150 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX fixture helper kept as an instance method so the fixture can override it
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

class function TT4e8RenameLab.ArrCount(pJ: TJSONValue; const pName: string): Integer;
begin
  Result:= 1;
  if pJ is TJSONObject then
  begin
    var A: TJSONArray:= TJSONObject(pJ).GetValue(pName) as TJSONArray;
    if A <> nil then
      Result:= A.Count;
  end;
end;

class function TT4e8RenameLab.JoinStrings(pJ: TJSONValue; const pName: string): string;
begin
  Result:= '';
  if pJ is TJSONObject then
  begin
    var A: TJSONArray:= TJSONObject(pJ).GetValue(pName) as TJSONArray;
    if A <> nil then
      for var E: TJSONValue in A do
        Result:= Result + (if Result = '' then '' else ',') + E.Value;
  end;
end;

class function TT4e8RenameLab.RefusalKinds(pJ: TJSONValue): string;
begin
  Result:= '';
  if pJ is TJSONObject then
  begin
    var A: TJSONArray:= TJSONObject(pJ).GetValue('refusals') as TJSONArray;
    if A <> nil then
      for var E: TJSONValue in A do
        Result:= Result + (if Result = '' then '' else ',') + E.GetValue<string>('kind', '');
  end;
end;
end.
