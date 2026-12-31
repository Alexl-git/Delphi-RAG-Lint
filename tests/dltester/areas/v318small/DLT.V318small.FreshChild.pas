unit DLT.V318small.FreshChild;

/// <summary>A child of `index --all --fresh` belongs to the job of the run from its first moment: a run that is ended
/// while it starts a child leaves none behind.</summary>
/// <remarks>Category v318small. DRAGLINT_TEST_FRESH_HELD holds the run between the start of a child and all that
/// follows. The engine is a copy in the work folder with its own drag-lint.json.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The children of the fresh library rebuild.</summary>
  [TestFixture]
  [Category('v318small')]
  TDLTV318FreshChildTest = class
  strict private
    FWork: string;
    FExe: string;
  public
    /// <summary>Copies the engine and writes one platform library of slow units.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The run is ended while it is held at the start of its child: the child ends too.</summary>
    [Test] procedure EndedRun_LeavesNoChild;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  Winapi.TlHelp32,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.WorkDir;

const
  ENV_HELD = 'DRAGLINT_TEST_FRESH_HELD';
  ENV_DELAY = 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS';
  ENV_MB = 'DRAGLINT_FRESH_MB_PER_JOB';
  PROGRAM_NAME = 'drag-lint.exe';
  UNITS = 60;
  SLOW_MS = '2000';
  START_WAIT_MS = 60000;
  END_WAIT_MS = 15000;
  POLL_MS = 100;

{ The first drag-lint child of APid, opened; 0 = none. }
function ChildOf(APid: Cardinal): THandle;
begin
  Result:= 0;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    var Entry: TProcessEntry32;
    Entry.dwSize:= SizeOf(Entry);
    var More: Boolean:= Process32First(Snap, Entry);
    while More and (Result = 0) do
    begin
      if (Entry.th32ParentProcessID = APid) and ContainsText(Entry.szExeFile, 'drag-lint') then
        Result:= OpenProcess(SYNCHRONIZE or PROCESS_TERMINATE, False, Entry.th32ProcessID);
      More:= Process32Next(Snap, Entry);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

procedure TDLTV318FreshChildTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v318fresh');
  var Eng: string:= TPath.Combine(FWork, 'eng');
  var Lib: string:= TPath.Combine(FWork, 'lib');
  TDirectory.CreateDirectory(Eng);
  TDirectory.CreateDirectory(Lib);
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'out'));
  var Source: string:= ExtractFileDir(TT3.Exe);
  FExe:= TPath.Combine(Eng, PROGRAM_NAME);
  TFile.Copy(TT3.Exe, FExe);
  for var Dll in TDirectory.GetFiles(Source, '*.dll') do
    TFile.Copy(Dll, TPath.Combine(Eng, ExtractFileName(Dll)));
  if TDirectory.Exists(TPath.Combine(Source, 'rules')) then
    TDirectory.Copy(TPath.Combine(Source, 'rules'), TPath.Combine(Eng, 'rules'));
  for var I: Integer:= 1 to UNITS do
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Lib, Format('Slow%d.pas', [I])),
      Format('unit Slow%d;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, [I]));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Eng, 'drag-lint.json'),
    '{ "settings": { "defaultPlatform": "FakeA", "maxJobs": 1 }, "indexes": { "outDir": "' + TPath.Combine(FWork, 'out').Replace('\', '/') +
    '", "sections": [ { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["FakeA"], "include": ["' +
    Lib.Replace('\', '/') + '"] } ] } }');
end;

procedure TDLTV318FreshChildTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV318FreshChildTest.EndedRun_LeavesNoChild;
begin
  var SavedMb: string:= GetEnvironmentVariable(ENV_MB);
  var Child: THandle:= 0;
  var Run: TDLAsyncProcess:= nil;
  try
    SetEnvironmentVariable(ENV_MB, '1');
    SetEnvironmentVariable(ENV_DELAY, SLOW_MS);
    SetEnvironmentVariable(ENV_HELD, '1');
    Run:= TDLAsyncProcess.Start(FExe, ['index', '--all', '--fresh', '--platform', 'FakeA'], FWork);
    SetEnvironmentVariable(ENV_DELAY, nil);
    SetEnvironmentVariable(ENV_HELD, nil);
    while Run.Running and (Run.ElapsedMs < START_WAIT_MS) and (Child = 0) do
    begin
      Sleep(POLL_MS);
      Child:= ChildOf(Run.ProcessId);
    end;
    Assert.IsTrue((Child <> 0) and Run.Running, 'the run was not found with its child');
    Run.KillRoot;
    var Ended: Boolean:= WaitForSingleObject(Child, END_WAIT_MS) = WAIT_OBJECT_0;
    if not Ended then TerminateProcess(Child, 1); { nobody else would }
    Assert.IsTrue(Ended, 'the child of the ended run still runs');
  finally
    SetEnvironmentVariable(ENV_DELAY, nil);
    SetEnvironmentVariable(ENV_HELD, nil);
    SetEnvironmentVariable(ENV_MB, if SavedMb = '' then nil else PChar(SavedMb));
    if Child <> 0 then CloseHandle(Child);
    Run.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318FreshChildTest);

end.
