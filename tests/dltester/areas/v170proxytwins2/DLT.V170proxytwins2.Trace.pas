unit DLT.V170proxytwins2.Trace;

/// <summary>Twin of run_lsp_proxy_trace_guard.ps1: lsp --proxy --trace records both directions and does not perturb the relay, an answered request is traced C&gt;P before its P&gt;C reply, no trace without --trace.</summary>
/// <remarks>12 tests, 1:1 with the runner's Check lines. The runner body runs in-process in [SetupFixture] (TPxSiblings.TraceGuard, DLT.V170proxytwins.Siblings)
/// against the engine under test (DLTESTER_ENGINE_EXE) and the shared stub server; every child runs through DLT.LspProxy (piped, drained,
/// job-scoped). Category v170proxytwins2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_trace_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins2')]
  TDLV170TraceTest = class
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
    procedure T1TraceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4fs6.ProxyPlay,
  DLT.V170proxytwins.Common,
  DLT.V170proxytwins.Siblings;

const
  ID_01 = 'LspStubServer.exe built';
  ID_02 = 'a trace file is written';
  ID_03 = 'it is not empty';
  ID_04 = 'it records the CLIENT -> SERVER direction';
  ID_05 = 'it records the SERVER -> CLIENT direction';
  ID_06 = 'it contains the relayed payload verbatim';
  ID_07 = 'the traced run produced output at all';
  ID_08 = 'tracing OFF and ON relay identical bytes';
  ID_09 = 'the answered request is traced as C>P';
  ID_10 = 'its reply is traced as P>C';
  ID_11 = 'C>P comes BEFORE P>C in the trace';
  ID_12 = 'no trace file appears without --trace';

procedure TDLV170TraceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170pxtrace', FRec);
  try
    var Sink: TS6Check:= procedure(const pName: string; pOk: Boolean; const pDetail: string)
      begin
        C.Check(pName, pOk, pDetail);
      end;
    TPxSiblings.TraceGuard(C.Exe, C.Stub, C.P(''), Sink);
  finally
    C.Free;
  end;
end;

procedure TDLV170TraceTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170TraceTest.T1TraceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1TraceCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08, ID_09, ID_10, ID_11, ID_12]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170TraceTest);

end.
