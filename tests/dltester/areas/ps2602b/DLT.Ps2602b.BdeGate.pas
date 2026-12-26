unit DLT.Ps2602b.BdeGate;

/// <summary>Guard of DLT.BdeGate: the search for foreign users of a 32-bit DLL sees a running 32-bit process and invents none, and a running data load keeps the gate closed.</summary>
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
    /// <summary>A running program with the name of a data load keeps the gate closed and is named. Control: before it starts none is found.</summary>
    [Test] procedure TPs2602bClosedWhileALoadRuns;
    /// <summary>The programs that count as a data load are Loader* unless the caller names others.</summary>
    [Test] procedure TPs2602bTheLoadIsTheLoader;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.BdeGate,
  DLT.Process,
  DLT.WorkDir;

const
  START_MS = 500;
  LOAD_NAME = 'dltpdxload';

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

{ The "load" is a copy of ping.exe; the gate refuses before it waits for the other BDE tests, and no BDE program starts. }
procedure TDLPs2602bBdeGateTest.TPs2602bClosedWhileALoadRuns;
begin
  var Work: string:= TDLWorkDir.New('ps2602bload');
  try
    var Name: string:= LOAD_NAME + TDLWorkDir.UniqueTag;
    var Exe: string:= TPath.Combine(Work, Name + '.exe');
    TFile.Copy(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\ping.exe'), Exe);
    Assert.AreEqual(0, Integer(Length(TDLBdeGate.Running(Name))), 'control: no such process');
    var Child: TDLAsyncProcess:= TDLAsyncProcess.Start(Exe, ['-n', '60', '127.0.0.1']);
    try
      var Why: string;
      Assert.IsFalse(Assigned(TDLBdeGate.Enter(Why, Name)), 'the gate opened beside a data load');
      Assert.StartsWith('SKIP', Why);
      Assert.Contains(Why, Format('%s.exe pid %d', [Name, Child.ProcessId]));
    finally
      Child.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2602bBdeGateTest.TPs2602bTheLoadIsTheLoader;
begin
  Assert.AreEqual('Loader', TDLBdeGate.LOAD_PROGRAM);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPs2602bBdeGateTest);

end.
