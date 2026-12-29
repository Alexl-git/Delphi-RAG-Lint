unit DLT.V311nops.Others;

/// <summary>DLT.Others finds a program by its command line and by its file, ends it, and knows the addresses of the computer.</summary>
/// <remarks>It took the place of Get-CimInstance, Get-Process and Get-NetIPAddress of PowerShell in tests that count what an engine leaves running.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Asks for a ping this test starts.</summary>
  [TestFixture]
  [Category('v311nops')]
  TV311OthersTest = class
  public
    /// <summary>The ping is found by its address and by its file, not by another address; after Stop it is gone.</summary>
    [Test]
    procedure AProgramIsFoundAndEnded;
    /// <summary>Each address has four numbers and is not one of the computer itself.</summary>
    [Test]
    procedure AddressesAreThoseOfTheNetwork;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Others,
  DLT.Process;

const
  PING = 'ping.exe';
  GONE_MS = 30_000;

procedure TV311OthersTest.AProgramIsFoundAndEnded;
begin
  var Host: string:= Format('127.%d.%d.%d', [1 + Random(200), 1 + Random(200), 1 + Random(200)]);
  var Exe: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\' + PING);
  Assert.AreEqual(0, Integer(Length(TDLOthers.Naming(PING, Host))), 'before the start');
  var Child: TDLAsyncProcess:= TDLAsyncProcess.Start(Exe, ['-n', '600', Host]);
  try
    var Found: TArray<Cardinal>:= TDLOthers.Naming(PING, Host);
    Assert.AreEqual(1, Integer(Length(Found)), 'by its address');
    Assert.AreEqual(Child.ProcessId, Found[0]);
    Assert.AreEqual(Exe.ToUpper, TDLOthers.Path(Found[0]).ToUpper);
    Assert.AreEqual(0, Integer(Length(TDLOthers.Naming(PING, Host + '9'))), 'by another address');
    Assert.AreEqual(0, Integer(Length(TDLOthers.Naming(PING, ''))), 'an empty text must not mean every ping of the computer');
    TDLOthers.Stop(Found);
    Assert.IsTrue(Child.WaitFor(GONE_MS), 'it still runs');
    Assert.AreEqual(0, Integer(Length(TDLOthers.Naming(PING, Host))), 'after the end');
  finally
    Child.Free;
  end;
end;

procedure TV311OthersTest.AddressesAreThoseOfTheNetwork;
begin
  var Address: TRegEx:= TRegEx.Create('^(?!127\.|0\.0\.0\.0)\d{1,3}(\.\d{1,3}){3}$');
  for var A: string in TDLOthers.LanAddresses do
    Assert.IsTrue(Address.IsMatch(A), A);
  Assert.IsFalse(string.Join(',', TDLOthers.LanAddresses).Contains('127.0.0.1')); // a PC without a network has none
end;

initialization
  TDUnitX.RegisterTestFixture(TV311OthersTest);

end.
