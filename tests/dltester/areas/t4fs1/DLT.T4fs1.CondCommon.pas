unit DLT.T4fs1.CondCommon;

/// <summary>Shared fixture world of the two COND twins of slice t4fs1 (run_cond_doc.ps1, run_cond_read.ps1; 1.67 COND-DOC / COND-READ, SPEC-COND-INDEX): the fixture tree tests\fixtures\cond_doc | cond_read copied into a TC4Fx folder, the BDS-registry fixture that makes lib\ a LIBRARY root through DRAGLINT_TEST_BDS_REGISTRY, the real-library guard (size + mtime of C:\Projects\.drag-lint\library-*.sqlite before and after, stat only), one spawned engine call returning stdout only (the runners' `2&gt;$null`), and scripted MCP / LSP sessions over several --db.</summary>
/// <remarks>The private "library" index is a scratch DB named library-Win32.sqlite in the scratch folder, never a real library DB. The registry env var is set by Create and cleared by Free (the runners' try/finally). Engine = DLTESTER_ENGINE_EXE (private copy, no drag-lint.json); cwd of every call = the scratch fixture folder. Category t4fs1.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common,
  DLT.T4f.Common;  // dl:ok uses-movable-to-implementation@3581 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1

type
  /// <summary>One engine call: exit code and stdout (stderr discarded).</summary>
  TCondRun = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>stdout lines joined by LF (the runners' `-join "`n"`).</summary>
    Out: string;
  end;

  /// <summary>The scratch world of one COND runner.</summary>
  TCondWorld = class
  strict private
    FFx: TC4Fx;
    FWork: string;
    FLib: string;
    FRealBefore: string;
    FSavedReg: string;
    function RealSnapshot: string;
  public
    /// <summary>Copies tests\fixtures\pFixture\* into the scratch folder (fx\), writes the registry fixture and sets DRAGLINT_TEST_BDS_REGISTRY.</summary>
    /// <param name="pFixture">'cond_doc' or 'cond_read'.</param>
    constructor Create(const pFixture: string);
    /// <summary>Clears the env var and drops the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>The scratch folder (the runners' $WorkDir).</summary>
    /// <returns>Absolute path.</returns>
    function Root: string;
    /// <summary>The copied fixture folder (the runners' $Work).</summary>
    property Work: string read FWork;
    /// <summary>The library root inside the fixture (the runners' $Lib).</summary>
    property Lib: string read FLib;
    /// <summary>The scratch TC4Fx (for Put / Text).</summary>
    property Fx: TC4Fx read FFx;
    /// <summary>Runs the engine under test with these arguments in the fixture folder; stdout only.</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and stdout.</returns>
    function Run(const pArgs: array of string): TCondRun;
    /// <summary>Runs another engine (e.g. DRAGLINT_COND_OLD_EXE) the same way.</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and stdout.</returns>
    function RunWith(const pExe: string; const pArgs: array of string): TCondRun;
    /// <summary>Writes the fixture's own .drag-lint.json (the runners' manifest).</summary>
    /// <param name="pText">The manifest text.</param>
    procedure SetManifest(const pText: string);
    /// <summary>The MCP `tools/call` text of one scripted serve session over the given DBs (first --db + extras).</summary>
    /// <param name="pDbs">The index DBs, project first.</param>
    /// <param name="pTool">The tool name.</param>
    /// <param name="pArgsJson">Raw JSON of the tool arguments.</param>
    /// <returns>result.content[0].text; '' when none.</returns>
    function McpText(const pDbs: array of string; const pTool, pArgsJson: string): string;
    /// <summary>True when the real platform libraries kept their size and mtime since Create (stat only).</summary>
    /// <returns>True when unchanged.</returns>
    function RealLibsUntouched: Boolean;
  end;

/// <summary>The line of a md text that starts with `- ` + pPrefix (the runners' FactLine; '' when none).</summary>
/// <param name="pMd">The markdown.</param>
/// <param name="pPrefix">The prefix after the bullet.</param>
/// <returns>The first such line.</returns>
function CondFactLine(const pMd, pPrefix: string): string;

implementation

uses
  System.IOUtils,
  System.Classes,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs1.Common;

const
  RealLibDir = 'C:\Projects\.drag-lint';  // dl:ok hardcoded-absolute-path@3b40 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1

function CondFactLine(const pMd, pPrefix: string): string;
begin
  Result:= '';
  for var L: string in pMd.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('- ' + pPrefix) then
      Exit(L);
end;

constructor TCondWorld.Create(const pFixture: string);
begin
  inherited Create;
  FFx:= TC4Fx.Create('t4fs1-' + pFixture);
  FWork:= FFx.P('fx');
  var Src: string:= TDLPaths.Repo('tests\fixtures\' + pFixture);
  for var F: string in TDirectory.GetFiles(Src, '*', TSearchOption.soAllDirectories) do
  begin
    var Dst: string:= TPath.Combine(FWork, F.Substring(Src.Length + 1));
    TDirectory.CreateDirectory(ExtractFileDir(Dst));
    TFile.Copy(F, Dst, True);
  end;
  FLib:= TPath.Combine(FWork, 'lib');
  FRealBefore:= RealSnapshot;
  var LibEsc: string:= FLib.Replace('\', '\\');
  FFx.Put('bds-registry.json', '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":{"Search Path":"' + LibEsc + '","Browsing Path":""},"Win64":{"Search Path":"' +
    LibEsc + '","Browsing Path":""}},"Environment Variables":{}}}');
  var Reg: string:= FFx.P('bds-registry.json');
  FSavedReg:= GetEnvironmentVariable('DRAGLINT_TEST_BDS_REGISTRY');
  SetEnvironmentVariable('DRAGLINT_TEST_BDS_REGISTRY', PChar(Reg));
end;

destructor TCondWorld.Destroy;
begin
  SetEnvironmentVariable('DRAGLINT_TEST_BDS_REGISTRY', (if FSavedReg = '' then nil else PChar(FSavedReg)));
  FreeAndNil(FFx);
  inherited Destroy;
end;

function TCondWorld.Root: string;
begin
  Result:= FFx.Work;
end;

function TCondWorld.RealSnapshot: string;  // dl:ok method-order@e270 -- REVIEWED 2026-12-06 DTEST4F: test twin transcribed from the runner; the shape is the runner own and kept 1:1
begin
  Result:= '';
  if TDirectory.Exists(RealLibDir) then
    for var F: string in TDirectory.GetFiles(RealLibDir, 'library-*.sqlite') do
      Result:= Result + F + '|' + IntToStr(TFile.GetSize(F)) + '|' + IntToStr(Round(TFile.GetLastWriteTimeUtc(F) * 86400000)) + ';';  // dl:ok large-magic-number@c55b, unreadable-literal@c55b, magic-literal@c55b -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
end;

function TCondWorld.RealLibsUntouched: Boolean;
begin
  Result:= RealSnapshot = FRealBefore;
end;

function TCondWorld.RunWith(const pExe: string; const pArgs: array of string): TCondRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, FWork);
  Result.Code:= R.ExitCode;
  Result.Out:= string.Join(#10, R.StdOut.Replace(#13#10, #10).TrimRight([#10]).Split([#10]));
end;

function TCondWorld.Run(const pArgs: array of string): TCondRun;
begin
  Result:= RunWith(TT3.Exe, pArgs);
end;

procedure TCondWorld.SetManifest(const pText: string);
begin
  FFx.Put('fx\.drag-lint.json', pText);
end;

function TCondWorld.McpText(const pDbs: array of string; const pTool, pArgsJson: string): string;
begin
  Result:= '';
  var Extra: TArray<string>:= nil;
  for var I: Integer:= 1 to High(pDbs) do
    Extra:= Extra + ['--db', pDbs[I]];
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, FWork, pDbs[0], ['{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},' +
    '"clientInfo":{"name":"t","version":"1"}}}', '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":' + TT4fRpc.JStr(pTool) + ',"arguments":' + pArgsJson + '}}'], Extra);
  try
    var V: TJSONValue:= R.ResultOf(1);
    var C: TArray<TJSONValue>:= TT4s1.Arr(V, 'content');
    if Length(C) > 0 then
      Result:= TT4s1.Str(C[0], 'text');
  finally
    R.Free;
  end;
end;

end.
