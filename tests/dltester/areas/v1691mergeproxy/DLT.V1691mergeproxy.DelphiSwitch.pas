unit DLT.V1691mergeproxy.DelphiSwitch;

/// <summary>1.69.1 MERGEPROXY: `drag-lint-switch --delphi --on` makes RAD Studio use the registered server for Pascal.
/// Before, it wrote LSP\UserDefined\drag-lint only, while the IDE picks the server by the value "Insight Manager" of
/// Editor\Source Options\Borland.EditOptions.Pascal, so the IDE kept its own DelphiLSP and the switch said "on".</summary>
/// <remarks>Runs the staged drag-lint-switch.exe against a private HKCU root shaped like a RAD Studio profile and reads the
/// registry directly; no Embarcadero key is written. Each test builds the root and deletes it. Category v1691mergeproxy.</remarks>

interface

uses
  System.Win.Registry,
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>On, off and status of the RAD Studio side of the switch.</summary>
  [TestFixture]
  [Category('v1691mergeproxy')]
  TDLV1691DelphiSwitchTest = class
  strict private
    FFx : TC4Fx;
    FReg: TRegistry;
    FExe: string;
    function  Switch(const pArgs: array of string): TDLProcResult;
    function  SwitchOn: TDLProcResult;
    function  SwitchOff: TDLProcResult;
    procedure Put(const pSubKey, pName, pValue: string);
    function  Value(const pSubKey, pName: string): string;
    procedure RemoveValue(const pSubKey, pName: string);
    function  KeyThere(const pSubKey: string): Boolean;
  public
    /// <summary>A profile whose Pascal manager is the stock server.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the private root.</summary>
    [TearDown] procedure TearDown;
    /// <summary>--on selects drag-lint for Pascal and touches nothing beside it.</summary>
    [Test] procedure S1_OnSelectsTheServerForPascal;
    /// <summary>--off puts back exactly the value that was there.</summary>
    /// <param name="pBefore">The manager before --on.</param>
    [Test]
    [TestCase('stock', 'Borland.CodeInsight.LSP.Pascal')]
    [TestCase('another server', 'My Other Server')]
    [TestCase('empty', '')]
    procedure S2_OffRestoresTheValue(const pBefore: string);
    /// <summary>A value that did not exist does not exist after --off.</summary>
    [Test] procedure S3_OffRestoresAbsence;
    /// <summary>--status: not registered, then active, then registered but not active.</summary>
    [Test] procedure S4_StatusSaysWhatIsActive;
    /// <summary>The state 1.69.0 left (registered, stock manager) is completed by --on, which keeps the registration.</summary>
    [Test] procedure S5_OnCompletesARegisteredEntry;
    /// <summary>A manager chosen in the IDE after --on survives --off.</summary>
    [Test] procedure S6_OffKeepsALaterChoice;
    /// <summary>drag-lint selected by hand, nothing remembered: --off falls back to the stock server.</summary>
    [Test] procedure S7_OffWithoutMemoryGivesStock;
    /// <summary>No editor options in the profile: --on fails and registers nothing.</summary>
    [Test] procedure S8_OnWithoutEditorOptionsFails;
    /// <summary>Importing the backup of --off is the same as --on, the remembered value included.</summary>
    [Test] procedure S9_BackupRestoresTheOnState;
    /// <summary>--on twice remembers the first value, not drag-lint.</summary>
    [Test] procedure S10_SecondOnKeepsTheMemory;
    /// <summary>--profile addresses the profile of `bds -r name`.</summary>
    [Test] procedure S11_ProfileName;
    /// <summary>2.13: --on with another command line while drag-lint is on writes that command line and keeps the memory.</summary>
    [Test] procedure S12_OnWithOtherParametersChangesThem;
    /// <summary>2.13: --on with another server file alone keeps the command line.</summary>
    [Test] procedure S13_OnWithAnotherFileKeepsTheParameters;
    /// <summary>2.13: --on says that RAD Studio writes the .delphilsp.json files only while its own server is selected.</summary>
    [Test] procedure S14_OnSaysWhoWritesTheSettingsFiles;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T4fs4.SwitchCommon;

const
  TEST_KEYS = 'Software\DragLintTest';
  OWN_KEY = TEST_KEYS + '\MergeProxy1691';
  BASE = OWN_KEY + '\37.0';
  LSP_ROOT = '\LSP\UserDefined';
  ENTRY = LSP_ROOT + '\drag-lint';
  PASCAL_OPTIONS = '\Editor\Source Options\Borland.EditOptions.Pascal';
  C_OPTIONS = '\Editor\Source Options\Borland.EditOptions.C';
  MANAGER = 'Insight Manager';
  STOCK = 'Borland.CodeInsight.LSP.Pascal';
  OURS = 'drag-lint';
  WANTED = 'lsp --proxy --merge-completion';
  EXIT_DONE = 0;
  EXIT_ALREADY = 1;
  EXIT_FAILED = 3;

procedure TDLV1691DelphiSwitchTest.Setup;
begin
  FFx:= TC4Fx.Create('v1691-delphiswitch');
  FReg:= TRegistry.Create(KEY_ALL_ACCESS);
  FReg.RootKey:= HKEY_CURRENT_USER;
  FReg.DeleteKey(BASE);
  Put(PASCAL_OPTIONS, MANAGER, STOCK);
  Put(PASCAL_OPTIONS, 'Tab Stops', '3');
  Put(C_OPTIONS, MANAGER, 'Borland.CodeInsight.Cpp');
  FExe:= FFx.P('server.exe');
  TFile.WriteAllText(FExe, 'not a real exe', TEncoding.ASCII);
end;

procedure TDLV1691DelphiSwitchTest.TearDown;
begin
  FReg.CloseKey;
  FReg.DeleteKey(OWN_KEY);
  RegDeleteKey(HKEY_CURRENT_USER, TEST_KEYS);   // refuses while another fixture still has a key there
  FreeAndNil(FReg);
  FreeAndNil(FFx);
end;

function TDLV1691DelphiSwitchTest.Switch(const pArgs: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['--delphi', '--reg-root', BASE + LSP_ROOT];
  for var Arg in pArgs do Args:= Args + [Arg];
  Result:= TS4Switch.Run(Args, FFx.Work);
end;

function TDLV1691DelphiSwitchTest.SwitchOn: TDLProcResult;
begin
  Result:= Switch(['--on', '--exe', FExe, '--params', WANTED]);
end;

function TDLV1691DelphiSwitchTest.SwitchOff: TDLProcResult;
begin
  Result:= Switch(['--off', '--backup-dir', FFx.Work]);
end;

procedure TDLV1691DelphiSwitchTest.Put(const pSubKey, pName, pValue: string);
begin
  Assert.IsTrue(FReg.OpenKey(BASE + pSubKey, True), pSubKey);
  try
    FReg.WriteString(pName, pValue);
  finally
    FReg.CloseKey;
  end;
end;

function TDLV1691DelphiSwitchTest.Value(const pSubKey, pName: string): string;
begin
  Result:= '<absent>';
  if not FReg.OpenKeyReadOnly(BASE + pSubKey) then Exit;
  try
    if FReg.ValueExists(pName) then Result:= FReg.ReadString(pName);
  finally
    FReg.CloseKey;
  end;
end;

procedure TDLV1691DelphiSwitchTest.RemoveValue(const pSubKey, pName: string);
begin
  Assert.IsTrue(FReg.OpenKey(BASE + pSubKey, False), pSubKey);
  try
    Assert.IsTrue(FReg.DeleteValue(pName), pName);
  finally
    FReg.CloseKey;
  end;
end;

function TDLV1691DelphiSwitchTest.KeyThere(const pSubKey: string): Boolean;
begin
  Result:= FReg.KeyExists(BASE + pSubKey);
end;

procedure TDLV1691DelphiSwitchTest.S1_OnSelectsTheServerForPascal;
begin
  var R: TDLProcResult:= SwitchOn;
  Assert.AreEqual(EXIT_DONE, R.ExitCode, R.Both);
  Assert.AreEqual(OURS, Value(PASCAL_OPTIONS, MANAGER), 'the manager of Pascal');
  Assert.AreEqual(WANTED, Value(ENTRY, 'Parameters'));
  Assert.AreEqual('Borland.CodeInsight.Cpp', Value(C_OPTIONS, MANAGER), 'C is not ours');
  Assert.AreEqual('3', Value(PASCAL_OPTIONS, 'Tab Stops'), 'other Pascal options stay');
end;

procedure TDLV1691DelphiSwitchTest.S2_OffRestoresTheValue(const pBefore: string);
begin
  Put(PASCAL_OPTIONS, MANAGER, pBefore);
  SwitchOn;
  Assert.AreEqual(OURS, Value(PASCAL_OPTIONS, MANAGER), 'control: --on changed it');
  var R: TDLProcResult:= SwitchOff;
  Assert.AreEqual(EXIT_DONE, R.ExitCode, R.Both);
  Assert.AreEqual(pBefore, Value(PASCAL_OPTIONS, MANAGER));
  Assert.IsFalse(KeyThere(ENTRY), 'the entry is gone');
  Assert.AreEqual(EXIT_ALREADY, SwitchOff.ExitCode, 'a second --off has nothing to do');
end;

procedure TDLV1691DelphiSwitchTest.S3_OffRestoresAbsence;
begin
  RemoveValue(PASCAL_OPTIONS, MANAGER);
  SwitchOn;
  Assert.AreEqual(OURS, Value(PASCAL_OPTIONS, MANAGER), 'control: --on wrote it');
  SwitchOff;
  Assert.AreEqual('<absent>', Value(PASCAL_OPTIONS, MANAGER));
end;

procedure TDLV1691DelphiSwitchTest.S4_StatusSaysWhatIsActive;
begin
  var Before: string:= Switch(['--status']).Both;
  Assert.Contains(Before, 'active for Pascal: no');
  Assert.Contains(Before, STOCK);
  SwitchOn;
  var Active: string:= Switch(['--status']).Both;
  Assert.Contains(Active, 'active for Pascal: YES');
  Assert.Contains(Active, WANTED);
  Put(PASCAL_OPTIONS, MANAGER, STOCK);
  var Half: string:= Switch(['--status']).Both;
  Assert.Contains(Half, 'drag-lint registered: YES');
  Assert.Contains(Half, 'active for Pascal: no');
  Put(PASCAL_OPTIONS, MANAGER, OURS);
  TFile.Delete(FExe);
  Assert.Contains(Switch(['--status']).Both, 'active for Pascal: no', 'the registered exe is missing');
end;

procedure TDLV1691DelphiSwitchTest.S5_OnCompletesARegisteredEntry;
begin
  SwitchOn;
  Put(PASCAL_OPTIONS, MANAGER, 'My Other Server');
  var R: TDLProcResult:= Switch(['--on']);
  Assert.AreEqual(EXIT_DONE, R.ExitCode, R.Both);
  Assert.AreEqual(OURS, Value(PASCAL_OPTIONS, MANAGER));
  Assert.AreEqual(WANTED, Value(ENTRY, 'Parameters'), 'the registration is kept');
  SwitchOff;
  Assert.AreEqual('My Other Server', Value(PASCAL_OPTIONS, MANAGER), 'the value seen by the last --on');
end;

procedure TDLV1691DelphiSwitchTest.S6_OffKeepsALaterChoice;
begin
  SwitchOn;
  Put(PASCAL_OPTIONS, MANAGER, 'Chosen In The IDE');
  Assert.AreEqual(EXIT_DONE, SwitchOff.ExitCode);
  Assert.AreEqual('Chosen In The IDE', Value(PASCAL_OPTIONS, MANAGER));
  Assert.IsFalse(KeyThere(ENTRY));
end;

procedure TDLV1691DelphiSwitchTest.S7_OffWithoutMemoryGivesStock;
begin
  Put(PASCAL_OPTIONS, MANAGER, OURS);
  var R: TDLProcResult:= SwitchOff;
  Assert.AreEqual(EXIT_DONE, R.ExitCode, R.Both);
  Assert.AreEqual(STOCK, Value(PASCAL_OPTIONS, MANAGER));
end;

procedure TDLV1691DelphiSwitchTest.S8_OnWithoutEditorOptionsFails;
begin
  FReg.DeleteKey(BASE + PASCAL_OPTIONS);
  var R: TDLProcResult:= SwitchOn;
  Assert.AreEqual(EXIT_FAILED, R.ExitCode, R.Both);
  Assert.IsFalse(KeyThere(ENTRY), 'nothing registered');
  Assert.IsFalse(KeyThere(PASCAL_OPTIONS), 'no options key made up');
end;

procedure TDLV1691DelphiSwitchTest.S9_BackupRestoresTheOnState;
begin
  Put(PASCAL_OPTIONS, MANAGER, 'My Other Server');
  SwitchOn;
  SwitchOff;
  var Files: TArray<string>:= TDirectory.GetFiles(FFx.Work, '*.reg');
  Assert.AreEqual<Integer>(1, Length(Files), 'one backup');
  Assert.AreEqual(0, TDLProcess.Run(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\reg.exe'), ['import', Files[0]], FFx.Work).ExitCode, 'reg import');
  Assert.AreEqual(OURS, Value(PASCAL_OPTIONS, MANAGER));
  Assert.AreEqual(WANTED, Value(ENTRY, 'Parameters'));
  SwitchOff;
  Assert.AreEqual('My Other Server', Value(PASCAL_OPTIONS, MANAGER));
end;

procedure TDLV1691DelphiSwitchTest.S10_SecondOnKeepsTheMemory;
begin
  Put(PASCAL_OPTIONS, MANAGER, 'My Other Server');
  SwitchOn;
  Assert.AreEqual(EXIT_ALREADY, SwitchOn.ExitCode, 'already on');
  SwitchOff;
  Assert.AreEqual('My Other Server', Value(PASCAL_OPTIONS, MANAGER));
end;

procedure TDLV1691DelphiSwitchTest.S11_ProfileName;
const
  NO_SUCH = 'DLTester1691NoSuchProfile';
begin
  var R: TDLProcResult:= TS4Switch.Run(['--delphi', '--status', '--profile', NO_SUCH], FFx.Work);
  Assert.AreEqual(EXIT_DONE, R.ExitCode, R.Both);
  Assert.Contains(R.Both, 'Software\Embarcadero\' + NO_SUCH + '\37.0');
  Assert.Contains(R.Both, 'active for Pascal: no');
  Assert.IsFalse(FReg.KeyExists('Software\Embarcadero\' + NO_SUCH), '--status created nothing');
end;

procedure TDLV1691DelphiSwitchTest.S12_OnWithOtherParametersChangesThem;
const
  OTHER = 'lsp --proxy --merge-hover';
begin
  Put(PASCAL_OPTIONS, MANAGER, 'My Other Server');
  SwitchOn;
  var R: TDLProcResult:= Switch(['--on', '--params', OTHER]);
  Assert.AreEqual(EXIT_DONE, R.ExitCode, R.Both);
  Assert.AreEqual(OTHER, Value(ENTRY, 'Parameters'));
  Assert.AreEqual(FExe, Value(ENTRY, 'FileName'), 'the file stays');
  Assert.AreEqual(EXIT_ALREADY, Switch(['--on', '--params', OTHER]).ExitCode, 'control: the same again has nothing to do');
  SwitchOff;
  Assert.AreEqual('My Other Server', Value(PASCAL_OPTIONS, MANAGER), 'the first manager is still remembered');
end;

procedure TDLV1691DelphiSwitchTest.S13_OnWithAnotherFileKeepsTheParameters;
begin
  SwitchOn;
  var Other: string:= FFx.P('server2.exe');
  TFile.WriteAllText(Other, 'not a real exe', TEncoding.ASCII);
  var R: TDLProcResult:= Switch(['--on', '--exe', Other]);
  Assert.AreEqual(EXIT_DONE, R.ExitCode, R.Both);
  Assert.AreEqual(Other, Value(ENTRY, 'FileName'));
  Assert.AreEqual(WANTED, Value(ENTRY, 'Parameters'), 'the command line stays');
end;

procedure TDLV1691DelphiSwitchTest.S14_OnSaysWhoWritesTheSettingsFiles;
begin
  var R: TDLProcResult:= SwitchOn;
  Assert.AreEqual(EXIT_DONE, R.ExitCode, R.Both);
  Assert.Contains(R.Both, '.delphilsp.json');
  Assert.Contains(R.Both, 'only while its own server is selected');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV1691DelphiSwitchTest);

end.
