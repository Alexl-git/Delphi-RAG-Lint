unit DLT.V210rulemod.RootCertificate;

/// <summary>Tests of root-certificate-added.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210RootCertificateTest = class
  public
    /// <summary>Adding to the ROOT store is reported through every call shape; other stores, reads and a changing store are not.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: root-certificate-added
procedure TDLV210RootCertificateTest.HitsAndNegatives;
begin
  TModernFixture.Check('root-certificate-added', [
    'unit uFx;',
    'interface',
    'implementation',
    'const',
    '  STORE_NAME = ''Root'';',
    'procedure P(C: Pointer; N: PChar);',
    'var',
    '  H, M, R: Pointer;',
    'begin',
    '  H:= CertOpenSystemStore(0, ''ROOT'');',
    '  CertAddCertificateContextToStore(H, C, 3, nil);  // HIT',
    '  CertAddEncodedCertificateToStore(CertOpenStore(10, 0, 0, 65536, PChar(STORE_NAME)), 1, C, 5, 3, nil);  // HIT',
    '  CertAddEncodedCertificateToSystemStore(''ROOT'', C, 5);  // HIT',
    '  Run(''certutil.exe -f -addstore "Root" ca.cer'');  // HIT',
    '  M:= CertOpenSystemStore(0, ''MY'');',
    '  CertAddCertificateContextToStore(M, C, 3, nil);',
    '  CertAddEncodedCertificateToSystemStore(N, C, 5);',
    '  CertEnumCertificatesInStore(H, nil);',
    '  Run(''certutil -addstore My ca.cer'');',
    '  Run(''certutil -store root'');',
    '  R:= CertOpenSystemStore(0, ''ROOT'');',
    '  R:= CertOpenSystemStore(0, N);',
    '  CertAddCertificateContextToStore(R, C, 3, nil);',
    'end;',
    'end.'], False, False);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210RootCertificateTest);

end.
