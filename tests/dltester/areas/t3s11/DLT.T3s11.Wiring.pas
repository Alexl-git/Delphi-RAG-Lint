unit DLT.T3s11.Wiring;

/// <summary>Twin of run_wiring.ps1 (drag-lint wiring smoke): framework-aware edges end to end. The fixtures tests\fixtures\di_edges.pas (Spring4D DI), dfm_wiring.pas and dfm_wiring.dfm (DFM event wiring) are indexed one file per call; `wiring --qname ... --format json` must answer ImcSTATIONS implemented by TmcSTATIONS with lifetime singleton and a resolve site, the nested-generic IDataService&lt;ImcCAUSFAIL&gt; binding with the singleton-per-thread lifetime, `wiring --coverage` must flag the unresolved RegisterInstance, `wiring --qname TfrmWire` must carry the Button1Click handler, and the MCP get_wiring tool (a stdio JSON-RPC round trip, same builder as the CLI) must return TmcSTATIONS.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine. The MCP arm feeds the two JSON-RPC lines to `serve` on a redirected stdin file, as the runner's pipeline does: the twin starts cmd.exe /c with `&lt; file` (TDLProcess gives its children a NUL stdin); every path of the call is free of spaces, so cmd needs no quoting. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_wiring.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WiringTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1WiringCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  ID_IMPL = 'DI: ImcSTATIONS implemented by TmcSTATIONS';
  ID_LIFETIME = 'DI: lifetime singleton';
  ID_RESOLVED = 'DI: resolve-site captured';
  ID_NESTED = 'DI: nested-generic interface binding';
  ID_PERTHREAD = 'DI: singleton-per-thread lifetime';
  ID_UNRESOLVED = 'DI: unresolved RegisterInstance flagged';
  ID_DFM = 'DFM: TfrmWire.Button1Click event handler';
  ID_MCP = 'MCP: get_wiring returns TmcSTATIONS';
  INIT = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}';
  CALL = '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"get_wiring","arguments":{"qname":"ImcSTATIONS"}}}';

/// <summary>The runner's Run: one spawned engine, stdout only.</summary>
function Wiring(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= TT3.Go(pFx, pArgs).StdOut;
end;

procedure TDLT3s11WiringTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11wiring');
  try
    var Db: string:= Fx.P('wiring.sqlite');
    for var F: string in ['di_edges.pas', 'dfm_wiring.pas', 'dfm_wiring.dfm'] do
    begin
      TTwinKit.CopyOne(Fx, 'tests\fixtures\' + F, 'fx');
      Wiring(Fx, ['index', Fx.P('fx\' + F), '--db', Db]);  // one file per call, as the runner (a multi-file index is a no-op)
    end;

    var O: string:= Wiring(Fx, ['wiring', '--qname', 'ImcSTATIONS', '--db', Db, '--format', 'json']);
    FRec.Add(ID_IMPL, C4Rx(O, '"impl"\s*:\s*"TmcSTATIONS"'), O);
    FRec.Add(ID_LIFETIME, C4Rx(O, '"lifetime"\s*:\s*"singleton"'), O);
    FRec.Add(ID_RESOLVED, C4Rx(O, '"resolved_at"\s*:\s*\[\s*\{'), O);

    O:= Wiring(Fx, ['wiring', '--qname', 'IDataService<ImcCAUSFAIL>', '--db', Db, '--format', 'json']);
    FRec.Add(ID_NESTED, C4Rx(O, 'TDataService_CAUSFAIL_SERVER'), O);
    FRec.Add(ID_PERTHREAD, C4Rx(O, 'singleton-per-thread'), O);

    O:= Wiring(Fx, ['wiring', '--coverage', '--db', Db, '--format', 'json']);
    FRec.Add(ID_UNRESOLVED, C4Rx(O, '"method"\s*:\s*"RegisterInstance"'), O);

    O:= Wiring(Fx, ['wiring', '--qname', 'TfrmWire', '--db', Db, '--format', 'json']);
    FRec.Add(ID_DFM, C4Rx(O, '"handler"\s*:\s*"Button1Click"'), O);

    // MCP get_wiring: the two JSON-RPC lines on a redirected stdin (cmd.exe /c <exe> serve --db <db> < <file>)
    var InFile: string:= Fx.P('mcp-in.txt');
    TFile.WriteAllText(InFile, INIT + #10 + CALL + #10, TEncoding.ASCII);
    O:= TDLProcess.Run('cmd.exe', ['/c', TT3.Exe, 'serve', '--db', Db, '<', InFile], Fx.Work, 120000).StdOut;  // dl:ok large-magic-number@f6aa -- REVIEWED 2026-12-06 DTEST3: expected fixture line number or literal copied from the runner check this test twins
    FRec.Add(ID_MCP, C4Rx(O, 'TmcSTATIONS'), O);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11WiringTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WiringTest.T1WiringCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WiringCheck', [ID_IMPL, ID_LIFETIME, ID_RESOLVED, ID_NESTED, ID_PERTHREAD, ID_UNRESOLVED, ID_DFM, ID_MCP]);
  TDUnitX.RegisterTestFixture(TDLT3s11WiringTest);

end.
