unit DLT.Ps2602b.BdeGate;

/// <summary>Guard of DLT.BdeGate: the search for foreign users of a 32-bit DLL sees a running 32-bit process and invents none.</summary>
/// <remarks>Starts no BDE process. Category ps2602b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DLT.BdeGate tests.</summary>
  [TestFixture]
  [Category('ps2602b')]
  TDLPs2602bBdeGateTest = class
  public
    /// <summary>A 32-bit cmd.exe that waits is listed as a user of kernel32.dll, by its process id.</summary>
    [Test] procedure TPs2602bSees32BitUser;
    /// <summary>Control: a module nobody loads has no users.</summary>
    [Test] procedure TPs2602bInventsNoUser;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.BdeGate,
  DLT.Process;

const
  START_MS = 500;

procedure TDLPs2602bBdeGateTest.TPs2602bSees32BitUser;
begin
  var Cmd32: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'SysWOW64\cmd.exe');
  var Child: TDLAsyncProcess:= TDLAsyncProcess.Start(Cmd32, ['/c', 'ping -n 30 127.0.0.1']);
  try
    Sleep(START_MS);
    var Users: string:= string.Join(', ', TDLBdeGate.UsersOf('kernel32.dll')) + ',';
    Assert.IsTrue(Users.Contains(Format('cmd.exe pid %d,', [Child.ProcessId])), Users);
  finally
    Child.Free;
  end;
end;

procedure TDLPs2602bBdeGateTest.TPs2602bInventsNoUser;
begin
  Assert.AreEqual(0, Integer(Length(TDLBdeGate.UsersOf('dltester-no-such-module.dll'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPs2602bBdeGateTest);

end.
