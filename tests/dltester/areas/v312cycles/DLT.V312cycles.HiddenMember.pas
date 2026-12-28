unit DLT.V312cycles.HiddenMember;

/// <summary>`cycles --fix` moves a class into a leaf unit only when no code that stays behind needs its private members: a private member is
/// open to its whole unit, and a descendant left there does not compile any more (E2003). Found on a real code base.</summary>
/// <remarks>Two units use each other in their implementation; the only edge that can be cut needs TThing to move. The shape is built by hand
/// first. The tests hold a TT4eDcc slot and pass with a SKIP text without rsvars.bat. Category v312cycles.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A class with a descendant in the same unit that reads its field.</summary>
  [TestFixture]
  [Category('v312cycles')]
  TDLTV312cyclesHiddenMemberTest = class
  strict private
    FTemp, FSaid: string;
    function Path(const pName: string): string;
    procedure WriteLines(const pName: string; const pLines: TArray<string>);
    procedure WriteProject(const pVisibility: string);
    function Builds: Boolean;
    function Fix(const pVisibility: string): Boolean;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The descendant reads a private field: refused in the plan, with the member and the line; nothing is written.</summary>
    [Test] procedure Private_IsRefused;
    /// <summary>Control: a protected field is open to a descendant in any unit, so the class moves and the project builds.</summary>
    [Test] procedure Protected_IsApplied;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.Temp;

const
  PROJECT_FIXTURE = 'tests\fixtures\cyclefix\hubsurface\HubSurface.dproj';
  PROJECT_FILE = 'HmApp.dproj';
  LEAF_UNIT = 'HmB.Untangle.pas';

function TDLTV312cyclesHiddenMemberTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FTemp, pName);
end;

procedure TDLTV312cyclesHiddenMemberTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v312cycles', 'HiddenMember');
end;

procedure TDLTV312cyclesHiddenMemberTest.TearDown;
begin
  TDLTemp.DeleteTree(FTemp);
end;

procedure TDLTV312cyclesHiddenMemberTest.WriteLines(const pName: string; const pLines: TArray<string>);
begin
  TFile.WriteAllText(Path(pName), string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

procedure TDLTV312cyclesHiddenMemberTest.WriteProject(const pVisibility: string);
begin
  WriteLines('HmA.pas', ['unit HmA;', '', 'interface', '', 'type', '  TRunner = class', '  public', '    function Depth: Integer;', '  end;', '',
    'implementation', '', 'uses', '  HmB;', '', 'function TRunner.Depth: Integer;', 'begin', '  var Thing:= TThing.Create;', '  try', '    Thing.Step;',
    '    Result:= 2;', '  finally', '    Thing.Free;', '  end;', 'end;', '', 'end.']);
  WriteLines('HmB.pas', ['unit HmB;', '', 'interface', '', 'type', '  TThing = class', '  ' + pVisibility, '    FNode: Integer;', '  public',
    '    procedure Step;', '  end;', '', '  TChild = class(TThing)', '  public', '    procedure Twice;', '  end;', '', 'implementation', '', 'uses',
    '  HmA;', '', 'procedure TThing.Step;', 'begin', '  Inc(FNode);', 'end;', '', 'procedure TChild.Twice;', 'begin',
    '  var Runner:= TRunner.Create;', '  try', '    FNode:= FNode * Runner.Depth;', '  finally', '    Runner.Free;', '  end;', 'end;', '', 'end.']);
  WriteLines('HmApp.dpr', ['program HmApp;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  HmA in ''HmA.pas'',', '  HmB in ''HmB.pas'';', '', 'begin',
    '  var Child:= TChild.Create;', '  Child.Twice;', '  Child.Free;', 'end.']);
  var Text:= TFile.ReadAllText(TDLPaths.Repo(PROJECT_FIXTURE)).Replace('HubSurface', 'HmApp').Replace('HubMain.pas', 'HmA.pas').Replace('HubSpokeA.pas', 'HmB.pas');
  for var Name in ['HubSpokeB', 'HubSpokeC'] do
    Text:= Text.Replace('        <DCCReference Include="' + Name + '.pas"/>'#13#10, '');
  Assert.DoesNotContain(Text, 'HubSpoke', 'control: the project names the two units only');
  TFile.WriteAllText(Path(PROJECT_FILE), Text);
end;

function TDLTV312cyclesHiddenMemberTest.Builds: Boolean;
begin
  Result:= TT4eDcc.MsBuild(Path(PROJECT_FILE), 'Debug', 'Win64').StdOut.Contains('BUILD_EXITCODE=0');
end;

function TDLTV312cyclesHiddenMemberTest.Fix(const pVisibility: string): Boolean;
begin
  Result:= TT4eDcc.Available;
  if not Result then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  WriteProject(pVisibility);
  Assert.IsTrue(Builds, 'control: the shape builds before');
  TDLEngine.Run(['index', '--project', Path(PROJECT_FILE), '--db', Path('h.sqlite'), '--library-db', 'none'], FTemp);
  FSaid:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--no-hub-surface', '--cycle', '1', '--apply', '--project', Path(PROJECT_FILE), '--db',
    Path('h.sqlite'), '--library-db', 'none', '--platform', 'win64', '--rsvars', T4E_RSVARS], FTemp).Both;
end;

procedure TDLTV312cyclesHiddenMemberTest.Private_IsRefused;
begin
  if not Fix('private') then
    Exit;
  Assert.Contains(FSaid, 'private member `FNode` is used at line 32');
  Assert.DoesNotContain(FSaid, 'compile-error');
  Assert.IsFalse(TFile.Exists(Path(LEAF_UNIT)), FSaid);
end;

procedure TDLTV312cyclesHiddenMemberTest.Protected_IsApplied;
begin
  if not Fix('protected') then
    Exit;
  Assert.Contains(FSaid, 'compile ok');
  Assert.IsTrue(TFile.Exists(Path(LEAF_UNIT)), FSaid);
  Assert.IsTrue(Builds, 'the result builds');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312cyclesHiddenMemberTest);

end.
