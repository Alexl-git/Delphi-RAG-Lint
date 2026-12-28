unit DLT.Dlbattery.MachineData;

/// <summary>The repository is public: no tracked file holds the name, the addresses, the user or the home folder of the computer the tests run on.</summary>
/// <remarks>Category dlbattery. A failure names the kind of value and the files, never the value: a report is copied into notes and mails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Compares the tracked files with this computer.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryMachineDataTest = class
  public
    /// <summary>No tracked file of the repository holds a value of this computer. Control: every value is found, in both spellings of a path, in a planted
    /// file by the same search.</summary>
    [Test] procedure TrackedFilesHoldNothingOfThisComputer;
    /// <summary>A user or computer name that is an ordinary word (admin, test) is not looked for: it would be found in any source text.</summary>
    [Test] procedure OrdinaryNamesAreNotLookedFor;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.OwnHosts,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

type
  TMachineValue = record
    Kind: string;
    Text: string;
  end;

const
  MIN_NAME_CHARS = 6;
  LOOPBACK = '127.';
  GIT_LIMIT_MS = 300_000;
  GIT_FOUND = 0;
  GIT_NOTHING = 1;
  ORDINARY: array[0..7] of string = ('administrator', 'developer', 'runneradmin', 'localhost', 'default', 'public', 'system', 'someone');

{ True = specific enough to be looked for as a word in source text. }
function IsTelling(const pName: string): Boolean;
begin
  Result := (Length(pName) >= MIN_NAME_CHARS) and not MatchText(pName, ORDINARY);
end;

function ShortPath(const pPath: string): string;
var
  Buffer: array[0..MAX_PATH] of Char;
begin
  Result := if GetShortPathName(PChar(pPath), @Buffer[0], Length(Buffer)) > 0 then string(PChar(@Buffer[0])) else '';
end;

function MachineValues: TArray<TMachineValue>;

  function V(const pKind, pText: string): TMachineValue;
  begin
    Result.Kind := pKind;
    Result.Text := pText;
  end;

begin
  Result := [];
  var Home: string := GetEnvironmentVariable('USERPROFILE');
  Result := Result + [V('home folder', Home), V('home folder with doubled backslashes', Home.Replace('\', '\\')), V('home folder with slashes', Home.Replace('\', '/'))];
  var Short: string := TPath.GetFileName(ShortPath(Home));
  if Short.Contains('~') then
    Result := Result + [V('short name of the home folder', Short)];
  if IsTelling(GetEnvironmentVariable('USERNAME')) then
    Result := Result + [V('user name', GetEnvironmentVariable('USERNAME'))];
  var Hosts: TArray<string> := OwnHosts;
  if IsTelling(Hosts[0]) then
    Result := Result + [V('computer name', Hosts[0])];
  for var I: Integer := 1 to High(Hosts) do
    if not Hosts[I].StartsWith(LOOPBACK) then
      Result := Result + [V('network address', Hosts[I])];
end;

{ The text files below pFolder that hold pText as a word; pMore says which files git looks at. }
function FilesWith(const pFolder, pText: string; const pMore: TArray<string>): string;
begin
  var Args: TArray<string> := ['-C', pFolder, 'grep'];
  Args := Args + pMore + ['-I', '-i', '-w', '-l', '-F', '-e', pText];
  var Run: TDLProcResult := TDLProcess.Run('git.exe', Args, pFolder, GIT_LIMIT_MS);
  Assert.IsTrue(Run.ExitCode in [GIT_FOUND, GIT_NOTHING], 'git grep did not work: ' + Run.StdErr);
  Result := Run.StdOut.Trim;
end;

procedure TDLTDlbatteryMachineDataTest.TrackedFilesHoldNothingOfThisComputer;
begin
  var Dir: string := TDLTemp.NewTestDir('DlbMachine', 'planted');
  TDirectory.CreateDirectory(Dir);
  var Planted: string := '';
  for var V: TMachineValue in MachineValues do
  begin
    TFile.WriteAllText(TPath.Combine(Dir, 'planted.txt'), 'x "' + V.Text + '" y'#13#10);
    Assert.AreEqual('planted.txt', FilesWith(Dir, V.Text, ['--no-index']), 'control: the search does not see a planted ' + V.Kind);
    var Files: string := FilesWith(TDLPaths.RepoRoot, V.Text, []);
    if Files <> '' then
      Planted := Planted + V.Kind + ' of this computer in: ' + Files.Replace(#13, '').Replace(#10, ', ') + #13#10;
  end;
  TFile.Delete(TPath.Combine(Dir, 'planted.txt'));
  Assert.AreEqual('', Planted, 'take it out: %USERPROFILE% in a text, C:\Users\someone in a fixture');
end;

procedure TDLTDlbatteryMachineDataTest.OrdinaryNamesAreNotLookedFor;
begin
  for var Name: string in ['admin', 'test', 'Administrator', 'PC'] do
    Assert.IsFalse(IsTelling(Name), Name);
  Assert.IsTrue(IsTelling('jane.doe'), 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryMachineDataTest);

end.