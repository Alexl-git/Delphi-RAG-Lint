unit DLT.Dlbattery.MachineData;

/// <summary>The repository is public: no tracked file holds the name, the addresses, the user or the home folder of the computer the tests run on, nor the name
/// of a project that lies beside the repository and is not public yet.</summary>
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
    /// <summary>No tracked file names a neighbouring project, but those published long ago (published-names.txt, as hashes). Control: a planted neighbour in a planted
    /// file is found, and is not once its hash is in the list.</summary>
    [Test] procedure NoNewNameOfANeighbouringProject;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Hash,
  System.IOUtils,
  System.RegularExpressions,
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
  HASH_CHARS = 16;
  PUBLISHED = 'tests\dltester\areas\dlbattery\published-names.txt';
  { a digit, or a capital behind the first letter: a name somebody made up, no ordinary word }
  MADE_UP_NAME = '^(?=.*\d|.+[A-Z])\w[\w.-]*$';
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

{ What the list holds in place of a name. }
function HashOf(const pName: string): string;
begin
  Result := THashSHA2.GetHashString(pName.ToLower).Substring(0, HASH_CHARS).ToUpper;
end;

{ The names of the folders in pRoot and of the projects directly in them, without the folder pOwn. }
function NeighbourNames(const pRoot, pOwn: string): TArray<string>;
begin
  Result := [];
  var MadeUp: TRegEx := TRegEx.Create(MADE_UP_NAME);
  for var Folder: string in TDirectory.GetDirectories(pRoot) do
  begin
    if SameText(TPath.GetFileName(Folder), pOwn) then
      Continue;
    var Names: TArray<string> := [TPath.GetFileName(Folder)];
    try
      for var Proj: string in TDirectory.GetFiles(Folder, '*.dproj') do
        Names := Names + [TPath.GetFileNameWithoutExtension(Proj)];
    except // dl:ok try-except-swallowed@c287 -- REVIEWED 2026-12-28 TESTS311: only the two named classes, both say that this folder has no project to read
      on EDirectoryNotFoundException do; // dl:ok empty-on-handler@eda5 -- REVIEWED 2026-12-28 TESTS311: a link to nowhere has no projects
      on EInOutError do;                 // dl:ok empty-on-handler@59cd -- REVIEWED 2026-12-28 TESTS311: a folder this user may not read
    end;
    for var Name: string in Names do
      if (Length(Name) >= MIN_NAME_CHARS) and MadeUp.IsMatch(Name) and not MatchText(Name, Result) then
        Result := Result + [Name];
  end;
end;

{ One line for each of pNames that a text file below pFolder holds and pAccepted does not: its hash and the files. pMore as for FilesWith. }
function NewNames(const pFolder: string; const pNames: TArray<string>; const pAccepted: string; const pMore: TArray<string>): string;
begin
  Result := '';
  if Length(pNames) = 0 then
    Exit;
  var List: string := TPath.Combine(TDLTemp.NewTestDir('DlbMachine', 'names'), 'names.txt');
  TFile.WriteAllText(List, string.Join(#10, pNames) + #10, TUTF8Encoding.Create(False));
  var Args: TArray<string> := ['-C', pFolder, 'grep'];
  Args := Args + pMore + ['-I', '-i', '-w', '-o', '-h', '-F', '-f', List];
  var Run: TDLProcResult := TDLProcess.Run('git.exe', Args, pFolder, GIT_LIMIT_MS);
  Assert.IsTrue(Run.ExitCode in [GIT_FOUND, GIT_NOTHING], 'git grep did not work: ' + Run.StdErr);
  var Seen: TStringList := TStringList.Create(TDuplicates.dupIgnore, True, False);
  try
    Seen.Text := Run.StdOut;
    for var Name: string in Seen do
      if (Name <> '') and not pAccepted.Contains(HashOf(Name)) then
        Result := Result + HashOf(Name) + ' in ' + FilesWith(pFolder, Name, pMore).Replace(#13, '').Replace(#10, ', ') + #13#10;
  finally
    Seen.Free;
  end;
end;

procedure TDLTDlbatteryMachineDataTest.NoNewNameOfANeighbouringProject;
const
  { put together here, so that this file does not hold it }
  PLANTED = 'Planted' + 'Neighbour7';
begin
  var Root: string := TDLTemp.NewTestDir('DlbMachine', 'neighbours');
  TDirectory.CreateDirectory(TPath.Combine(Root, 'own'));
  TDirectory.CreateDirectory(TPath.Combine(Root, 'Common'));
  TDirectory.CreateDirectory(TPath.Combine(Root, 'SomeFolder'));
  TFile.WriteAllText(TPath.Combine(Root, 'SomeFolder\' + PLANTED + '.dproj'), '');
  TFile.WriteAllText(TPath.Combine(Root, 'own\note.txt'), 'Common: seen on a copy of ' + PLANTED.ToUpper + '.'#13#10);
  var Names: TArray<string> := NeighbourNames(Root, 'own');
  Assert.AreEqual('SomeFolder ' + PLANTED, string.Join(' ', Names), 'control: the names beside a planted repository, without the ordinary word');
  Assert.AreEqual(HashOf(PLANTED) + ' in note.txt', NewNames(TPath.Combine(Root, 'own'), Names, '', ['--no-index']).Trim, 'control: a planted name is found');
  Assert.AreEqual('', NewNames(TPath.Combine(Root, 'own'), Names, HashOf(PLANTED), ['--no-index']), 'control: a published name stays');

  var Git: TDLProcResult := TDLProcess.Run('git.exe', ['-C', TDLPaths.RepoRoot, 'rev-parse', '--path-format=absolute', '--git-common-dir'], TDLPaths.RepoRoot, GIT_LIMIT_MS);
  Assert.AreEqual(GIT_FOUND, Integer(Git.ExitCode), 'no git repository: ' + Git.StdErr);
  var Own: string := TPath.GetDirectoryName(Git.StdOut.Trim.Replace('/', '\')); { of the main work tree: another one can lie anywhere }
  var Found: string := NewNames(TDLPaths.RepoRoot, NeighbourNames(TPath.GetDirectoryName(Own), TPath.GetFileName(Own)), TFile.ReadAllText(TDLPaths.Repo(PUBLISHED)), []);
  Assert.AreEqual('', Found, 'the name of a neighbouring project: write a neutral word; only for a public project put the hash into ' + PUBLISHED);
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
