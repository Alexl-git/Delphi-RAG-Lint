unit DLT.T4fs6.LspProxyByteIdentityGuard;

/// <summary>Twin of run_lsp_proxy_byte_identity_guard.ps1 (spec 2026-08-18-lsp-merge-proxy-design.md, criterion 2): the recorded LSP session
/// tests\autotest\fixtures\lspproxy\session-basic.txt, played through `drag-lint lsp --proxy`, yields the same reply bytes as played straight into RAD
/// Studio's bin64\DelphiLSP.exe. Case A: the reference is stable (two direct runs reply, identically, with exit codes from the pinned set 0 /
/// 0xC0000005); case B: the proxied run replies, byte-identical to a direct run, with a known exit code; case C: the identical streams are not
/// identically empty (capabilities, completion, shutdown id 4, at least four Content-Length headers).</summary>
/// <remarks>Check for check with the runner (11 labels), spawning the real DelphiLSP.exe; runs only when bin64\DelphiLSP.exe is installed (the runner
/// prints SKIP and exits 0 otherwise). The guard body is TS6Play.IdentityGuard (DLT.T4fs6.ProxyPlay). Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_byte_identity_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6LspProxyByteIdentityGuardTest = class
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
    procedure T1LspProxyByteIdentityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.ProxyPlay;

procedure TDLT4fs6LspProxyByteIdentityGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6bi');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    TS6Play.IdentityGuard(TS2.Exe, procedure(const pName: string; pOk: Boolean; const pDetail: string)
      begin
        FRec.Add(pName, pOk, pDetail);
      end);
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6LspProxyByteIdentityGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6LspProxyByteIdentityGuardTest.T1LspProxyByteIdentityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function IdentityIds: TArray<string>;
begin
  Result:= nil;
  if TFile.Exists(TPath.Combine(TS6Play.Studio, 'bin64\DelphiLSP.exe')) then
    Result:= ['direct run 1 produced replies', 'direct run 2 produced replies', 'DelphiLSP is deterministic for this session',
      'the reference produces only exit codes this guard knows about', 'proxied run produced replies',
      'reply stream is byte-identical to a direct connection', 'the relay does not invent an exit code of its own',
      'carries the initialize capabilities reply', 'carries a real completion result', 'carries the shutdown reply',
      'framing survived: every reply has a Content-Length header'];
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspProxyByteIdentityCheck', IdentityIds);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6LspProxyByteIdentityGuardTest);

end.
