unit DLT.V311tails.SmallFaults;

/// <summary>Small faults of 2.10 other lanes found: the row limit of the command sql, a component property without a library index, and hubs
/// the recipe hub-surface cannot help.</summary>
/// <remarks>Fixtures are written by the test, or copied from tests\fixtures\cyclefix\hubsurface. Nothing is compiled. Category v311tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test for each fault.</summary>
  [TestFixture]
  [Category('v311tails')]
  TDLTV311tailsSmallFaultsTest = class
  strict private
    FWork: string;
    procedure Write(const pName: string; const pLines: TArray<string>);
    function Path(const pName: string): string;
    /// <summary>Runs the engine in the work folder; stdout and stderr.</summary>
    function Run(const pArgs: TArray<string>): string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`sql --max-rows 2` prints two rows, as --limit 2 does; --limit wins when both are given.</summary>
    /// <param name="pFlags">The flags.</param>
    /// <param name="pRows">How many rows of three are printed.</param>
    [Test]
    [TestCase('MaxRows', '--max-rows 2,2')]
    [TestCase('Limit', '--limit 2,2')]
    [TestCase('Both', '--max-rows 2 --limit 1,1')]
    [TestCase('None', ',3')]
    procedure Sql_MaxRows(const pFlags: string; pRows: Integer);
    /// <summary>A linked component of a class that comes with Delphi is known without a library index.</summary>
    /// <param name="pClass">The class of the property.</param>
    /// <param name="pFound">Is the missing FreeNotification reported?</param>
    [Test]
    [TestCase('Component', 'TDdeClientConv,True')]
    [TestCase('NoComponent', 'TStrings,False')]
    [TestCase('Unknown', 'TMyOwnThing,False')]
    procedure LinkedComponent_WithoutLibrary(const pClass: string; pFound: Boolean);
    /// <summary>A hub class that cannot implement an interface, or that counts its references, is refused in the plan; one of TComponent
    /// is not.</summary>
    /// <param name="pBase">The base class of the hub.</param>
    /// <param name="pRefused">Is it refused?</param>
    [Test]
    [TestCase('Object', 'TObject,True')]
    [TestCase('Interfaced', 'TInterfacedObject,True')]
    [TestCase('Component', 'TComponent,False')]
    procedure HubSurface_BaseOfTheHub(const pBase: string; pRefused: Boolean);
    /// <summary>TComponent itself is in the index of the project, so the chain has no open end: the hub is not refused.</summary>
    [Test] procedure HubSurface_ComponentInTheIndex;
    /// <summary>A hub without a uses clause in its interface section: the plan does not take the clause of the implementation for it.</summary>
    [Test] procedure HubSurface_NoInterfaceUses;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  HUB_FIXTURE = 'tests\fixtures\cyclefix\hubsurface';
  HUB_UNIT = 'hub\HubMain.pas';
  FREE_NOTIFICATION = 'component-missing-free-notification';

procedure TDLTV311tailsSmallFaultsTest.Setup;
begin
  FWork:= TDLWorkDir.New('v311tails');
end;

procedure TDLTV311tailsSmallFaultsTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV311tailsSmallFaultsTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLTV311tailsSmallFaultsTest.Write(const pName: string; const pLines: TArray<string>);
begin
  TFile.WriteAllText(Path(pName), string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

function TDLTV311tailsSmallFaultsTest.Run(const pArgs: TArray<string>): string;
begin
  Result:= TDLEngine.Run(pArgs, FWork).Both;
end;

procedure TDLTV311tailsSmallFaultsTest.Sql_MaxRows(const pFlags: string; pRows: Integer);
begin
  Write('uThree.pas', ['unit uThree;', 'interface', 'const', '  RowOne = 1;', '  RowTwo = 2;', '  RowThree = 3;', 'implementation', 'end.']);
  Run(['index', FWork, '--db', Path('a.sqlite'), '--library-db', 'none']);
  var Args: TArray<string>:= ['sql', '--query', 'SELECT name FROM symbols WHERE name LIKE ''Row%''', '--db', Path('a.sqlite')];
  var Said:= Run(Args + pFlags.Split([' '], TStringSplitOptions.ExcludeEmpty));
  var Rows:= 0;
  for var Name in ['RowOne', 'RowTwo', 'RowThree'] do
    if Said.Contains(Name) then
      Inc(Rows);
  Assert.AreEqual(pRows, Rows, Said);
end;

procedure TDLTV311tailsSmallFaultsTest.LinkedComponent_WithoutLibrary(const pClass: string; pFound: Boolean);
begin
  Write('uLink.pas', ['unit uLink;', 'interface', 'uses Classes, DdeMan;', 'type', '  TUser = class(TComponent)', '  private',
    '    FLink: ' + pClass + ';', '  published', '    property Link: ' + pClass + ' read FLink write FLink;', '  end;', 'implementation', 'end.']);
  var Said:= Run(['lint', Path('uLink.pas'), '--rule', FREE_NOTIFICATION, '--library-db', 'none']);
  Assert.AreEqual(pFound, Said.Contains('uLink.pas:9:'), Said);
end;

procedure TDLTV311tailsSmallFaultsTest.HubSurface_BaseOfTheHub(const pBase: string; pRefused: Boolean);
begin
  TDirectory.Copy(TDLPaths.Repo(HUB_FIXTURE), Path('hub'));
  var Text:= TFile.ReadAllText(Path(HUB_UNIT)).Replace('class(TComponent)', 'class(' + pBase + ')');
  if pBase <> 'TComponent' then
    Text:= Text.Replace('(AOwner: TComponent); override', '').Replace('(AOwner: TComponent)', '').Replace('Create(AOwner)', 'Create').Replace('Create(nil)', 'Create');
  TFile.WriteAllText(Path(HUB_UNIT), Text, TEncoding.ASCII);
  Run(['index', '--project', Path('hub\HubSurface.dproj'), '--db', Path('h.sqlite'), '--library-db', 'none']);
  var Said:= Run(['cycles', '--fix', '--hub-surface', '--project', Path('hub\HubSurface.dproj'), '--db', Path('h.sqlite'), '--library-db', 'none', '--cycle', '1',
    '--no-compile']);
  Assert.AreEqual(pRefused, Said.Contains('hub-class-base'), Said);
  Assert.AreEqual(not pRefused, Said.Contains('Verdict: mechanical'), Said);
end;

procedure TDLTV311tailsSmallFaultsTest.HubSurface_ComponentInTheIndex;
begin
  TDirectory.Copy(TDLPaths.Repo(HUB_FIXTURE), Path('hub'));
  Write('hub\System.Classes.pas', ['unit System.Classes;', 'interface', 'type', '  TPersistent = class(TObject)', '  end;', '  TComponent = class(TPersistent)',
    '  end;', '  TStringList = class(TPersistent)', '  end;', 'implementation', 'end.']);
  Run(['index', '--project', Path('hub\HubSurface.dproj'), '--db', Path('h.sqlite'), '--library-db', 'none']);
  var Said:= Run(['cycles', '--fix', '--hub-surface', '--project', Path('hub\HubSurface.dproj'), '--db', Path('h.sqlite'), '--library-db', 'none', '--cycle', '1',
    '--no-compile']);
  Assert.DoesNotContain(Said, 'hub-class-base');
  Assert.Contains(Said, 'Verdict: mechanical');
end;

procedure TDLTV311tailsSmallFaultsTest.HubSurface_NoInterfaceUses;
begin
  TDirectory.Copy(TDLPaths.Repo(HUB_FIXTURE), Path('hub'));
  var Text:= TFile.ReadAllText(Path(HUB_UNIT));
  TFile.WriteAllText(Path(HUB_UNIT), Text.Replace('uses'#13#10'  System.Classes, System.SysUtils;'#13#10, ''), TEncoding.ASCII);
  Run(['index', '--project', Path('hub\HubSurface.dproj'), '--db', Path('h.sqlite'), '--library-db', 'none']);
  var Said:= Run(['cycles', '--fix', '--hub-surface', '--project', Path('hub\HubSurface.dproj'), '--db', Path('h.sqlite'), '--library-db', 'none', '--cycle', '1',
    '--no-compile']);
  Assert.Contains(Said, 'Verdict: mechanical');  { 2.12: the plan adds the clause; DLT.V312cycles.HubSurface compiles it }
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311tailsSmallFaultsTest);

end.