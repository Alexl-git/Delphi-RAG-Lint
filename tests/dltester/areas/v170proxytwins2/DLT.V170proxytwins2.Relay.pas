unit DLT.V170proxytwins2.Relay;

/// <summary>Twin of run_lsp_proxy_relay_guard.ps1: the relay's byte identity with a direct stub connection across a write split inside the second header, preamble / messages / trailer named, child stderr and exit 0 after shutdown, an unspawnable child fails, the default child is bin64\DelphiLSP.exe, a 300 KB message survives.</summary>
/// <remarks>18 tests, 1:1 with the runner's Check lines. The runner body runs in-process in [SetupFixture] (TPxSiblings.RelayGuard, DLT.V170proxytwins.Siblings)
/// against the engine under test (DLTESTER_ENGINE_EXE) and the shared stub server; every child runs through DLT.LspProxy (piped, drained,
/// job-scoped). Category v170proxytwins2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_relay_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins2')]
  TDLV170RelayTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner body once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RelayCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4fs6.ProxyPlay,
  DLT.V170proxytwins.Common,
  DLT.V170proxytwins.Siblings;

const
  ID_01 = 'LspStubServer.dpr builds (Win64)';
  ID_02 = 'direct run produced output';
  ID_03 = 'proxy  run produced output';
  ID_04 = 'stdout is byte-identical to a direct connection';
  ID_05 = 'the child-to-client direction carried the preamble';
  ID_06 = 'the client-to-child direction carried message 1';
  ID_07 = 'the client-to-child direction carried message 2 across the split';
  ID_08 = 'the stream ended with the trailer';
  ID_09 = 'the child stderr line reached the client';
  ID_10 = 'after shutdown the proxy exits 0';
  ID_11 = 'stderr names the child''s exit code 0x0000002A';
  ID_12 = 'exit code is non-zero';
  ID_13 = 'a diagnostic naming the path went to stderr';
  ID_14 = 'nothing was written to stdout';
  ID_15 = 'bin64\DelphiLSP.exe is present on this machine';
  ID_16 = 'the large message survived the relay intact';
  ID_17 = 'nothing was truncated';
  ID_18 = 'the whole 300 KB body came back';

procedure TDLV170RelayTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170pxrelay', FRec);
  try
    var Sink: TS6Check:= procedure(const pName: string; pOk: Boolean; const pDetail: string)
      begin
        C.Check(pName, pOk, pDetail);
      end;
    TPxSiblings.RelayGuard(C.Exe, C.Stub, C.P(''), Sink);
  finally
    C.Free;
  end;
end;

procedure TDLV170RelayTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170RelayTest.T1RelayCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1RelayCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08, ID_09, ID_10, ID_11, ID_12, ID_13, ID_14, ID_15, ID_16, ID_17,
    ID_18]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170RelayTest);

end.
