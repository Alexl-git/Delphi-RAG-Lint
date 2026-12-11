unit DLT.V1683Cycle.V1541ConsoleLsp;

/// <summary>Completes the t2i1 twin of run_v1541_CONSOLE.ps1: the runner's two LSP checks. `lsp --db --full-rules` is fed initialize / initialized / didSave / shutdown / exit over stdin; on a GUI program the writeln-in-gui-app code is published (p1, positive control), on a console program it is not, while the full rule set ran (p2).</summary>
/// <remarks>2 runner checks -> 2 tests, 1:1 (same check names as the runner). The engine is SPAWNED (TDLProcess.RunStdIn, stdin read from a file): `lsp` must not run in-process. The two project folders (g0 GUI, c1 console) are the runner's own fixtures; indexed with --library-db none so the real library DB is never opened. Category v1683cycle.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1541_CONSOLE.ps1 LSP checks twin.</summary>
  [TestFixture]
  [Category('v1683cycle')]
  TDLV1683CycleV1541ConsoleLspTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both LSP sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V1541ConsoleLspCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths;

const
  RULE = 'writeln-in-gui-app';
  LF = #10;
  LIB_NONE = 'none';
  ID_P1 = 'p1 LSP: GUI program fires (positive control)';
  ID_P2 = 'p2 LSP: console program is silent, the full rule set ran';
  UNIT_TEXT =
    'unit UUse;' + LF + LF + 'interface' + LF + LF + 'procedure RunAll;' + LF + LF + 'implementation' + LF + LF +
    'uses' + LF + '  System.SysUtils, Vcl.Forms;' + LF + LF + 'procedure RunAll;' + LF + 'begin' + LF +
    '  Application.Title:= ''x'';' + LF + '  Writeln(''title='', Application.Title);' + LF + 'end;' + LF + LF + 'end.' + LF;
  PROJ_HEAD =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + LF +
    '    <PropertyGroup>' + LF +
    '        <ProjectGuid>{5E1B6C1B-1541-4C0E-9A55-0123456789AB}</ProjectGuid>' + LF +
    '        <MainSource>App.dpr</MainSource>' + LF +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>' + LF +
    '        <Platform Condition="''$(Platform)''==''''">Win64</Platform>' + LF +
    '        <TargetedPlatforms>3</TargetedPlatforms>' + LF +
    '        <AppType>Application</AppType>' + LF +
    '    </PropertyGroup>' + LF +
    '    <ItemGroup>' + LF +
    '        <DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile>' + LF +
    '        <DCCReference Include="UUse.pas"/>' + LF +
    '    </ItemGroup>' + LF +
    '</Project>' + LF;

type
  TLspAnswer = record
    HasRule: Boolean;
    Cost: Boolean;
  end;

function LspFrame(const pJson: string): string;
begin
  Result:= 'Content-Length: ' + IntToStr(TEncoding.UTF8.GetByteCount(pJson)) + #13#10#13#10 + pJson;
end;

function MakeCase(pFx: TC4Fx; const pName, pHead: string): string;
begin
  pFx.Put(pName + '\UUse.pas', UNIT_TEXT);
  pFx.Put(pName + '\App.dpr', 'program App;' + LF + pHead + LF + 'uses' + LF + '  UUse in ''UUse.pas'';' + LF + 'begin' + LF + '  RunAll;' + LF + 'end.' + LF);
  pFx.Put(pName + '\App.dproj', PROJ_HEAD);
  Result:= pFx.P(pName + '\App.sqlite');
  pFx.Run(['index', '--project', pFx.P(pName + '\App.dproj'), '--db', Result, '--library-db', LIB_NONE]);
  if not TFile.Exists(Result) then
    raise Exception.Create('no index for case ' + pName);  // dl:ok raise-bare-exception@7962 -- REVIEWED 2026-12-11 INT-1683: test-harness setup failure: a bare Exception is enough, no caller selects on it
end;

function LspOf(pFx: TC4Fx; const pFile, pDb, pTag: string): TLspAnswer;
begin
  var Uri: string:= 'file:///' + StringReplace(pFile, '\', '/', [rfReplaceAll]);
  var Msgs: string:=
    LspFrame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}') +
    LspFrame('{"jsonrpc":"2.0","method":"initialized","params":{}}') +
    LspFrame('{"jsonrpc":"2.0","method":"textDocument/didSave","params":{"textDocument":{"uri":"' + Uri + '"}}}') +
    LspFrame('{"jsonrpc":"2.0","id":99,"method":"shutdown","params":{}}') +
    LspFrame('{"jsonrpc":"2.0","method":"exit"}');
  var InPath: string:= pFx.P(pTag + '.in');
  TFile.WriteAllBytes(InPath, TEncoding.UTF8.GetBytes(Msgs));
  var R: TDLProcResult:= TDLProcess.RunStdIn(TDLPaths.EngineExe, ['lsp', '--db', pDb, '--full-rules'], InPath, pFx.Work);
  Result.HasRule:= TRegEx.IsMatch(R.StdOut, '"code":"' + RULE + '"');
  Result.Cost:= TRegEx.IsMatch(R.StdErr, 'full-rules .+ \d+ ms \d+ findings');
end;

procedure TDLV1683CycleV1541ConsoleLspTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v1683lsp');
  try
    var DbG: string:= MakeCase(Fx, 'g0', '');
    var DbC: string:= MakeCase(Fx, 'c1', '{$APPTYPE CONSOLE}');
    var G: TLspAnswer:= LspOf(Fx, Fx.P('g0\UUse.pas'), DbG, 'lsp-g0');
    var C: TLspAnswer:= LspOf(Fx, Fx.P('c1\UUse.pas'), DbC, 'lsp-c1');
    FRec.Add(ID_P1, G.HasRule, 'rule code not published');
    FRec.Add(ID_P2, C.Cost and not C.HasRule, 'cost=' + BoolToStr(C.Cost, True) + ' rule=' + BoolToStr(C.HasRule, True));
  finally
    Fx.Free;
  end;
end;

procedure TDLV1683CycleV1541ConsoleLspTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV1683CycleV1541ConsoleLspTest.T1V1541ConsoleLspCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1541ConsoleLspCheck', [ID_P1, ID_P2]);
  TDUnitX.RegisterTestFixture(TDLV1683CycleV1541ConsoleLspTest);

end.
