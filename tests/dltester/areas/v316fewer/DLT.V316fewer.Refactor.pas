unit DLT.V316fewer.Refactor;

/// <summary>2.16 FP316: lazy-init --defer, narrow-param and the redundant-cast fix refuse when a name also stands in text the index did not
/// read: an include file or a branch of a conditional that this build leaves out. Project tests\lint-project\unreadtext.</summary>
/// <remarks>Plans only, nothing is written. Category v316fewer.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plans of the three refactorings.</summary>
  [TestFixture]
  [Category('v316fewer')]
  TDLTV316FewerRefactorTest = class
  strict private
    FWork: string;
    function Plan(const pCommand: TArray<string>): string;
  public
    /// <summary>Copies and indexes the project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lazy-init --defer: an unread use of the global refuses; without one the section is deferred as before.</summary>
    /// <param name="pUnit">The unit.</param>
    /// <param name="pExpected">A part of the answer.</param>
    [Test]
    [TestCase('include', 'uLazyInc,uLazyInc refused: unread-code -- Words at second.inc:1')]
    [TestCase('branch', 'uLazyOff,uLazyOff refused: unread-code -- Names at uLazyOff.pas:24')]
    [TestCase('control', 'uLazyGood,entry point First line 16')]
    procedure LazyInit(const pUnit, pExpected: string);
    /// <summary>narrow-param: a method pointer in unread text and a member that an include file declares again refuse; two routines beside them are
    /// still narrowed.</summary>
    [Test] procedure NarrowParam;
    /// <summary>redundant-cast: a local, a member and a type that only unread text declares refuse; three casts beside them are still removed.</summary>
    [Test] procedure RedundantCast;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions,
  DLT.Engine, DLT.Paths, DLT.WorkDir;

const
  AREA = 'v316fewer';
  FIXTURE = 'tests\lint-project\unreadtext';

function TDLTV316FewerRefactorTest.Plan(const pCommand: TArray<string>): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(pCommand + ['--db', TPath.Combine(FWork, 'm.sqlite'), '--library-db', 'none'], FWork);
  Result:= R.StdOut + R.StdErr;
end;

procedure TDLTV316FewerRefactorTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'src\Blind.dpr'), '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
end;

procedure TDLTV316FewerRefactorTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The places of the lines that begin with pWord, as `file:line`, in the order of the answer. }
function PlacesOf(const pAnswer, pWord: string): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pAnswer, '^' + pWord + '\s+\S*\\(\w+)\.pas:(\d+)', [roMultiLine]) do
    Result:= Result + M.Groups[1].Value + ':' + M.Groups[2].Value + ' ';
end;

// positive-control: uLazyGood
procedure TDLTV316FewerRefactorTest.LazyInit(const pUnit, pExpected: string);
begin
  Assert.Contains(Plan(['lazy-init', '--unit', pUnit, '--plan', '--defer']), pExpected);
end;

// positive-control: ShowCalled and ShowGood are narrowed
procedure TDLTV316FewerRefactorTest.NarrowParam;
begin
  var Answer: string:= Plan(['narrow-param', '--all', '--plan']);
  Assert.AreEqual('uNarrow:29 uNarrow:31 ', PlacesOf(Answer, 'narrow'));
  Assert.AreEqual('uNarrow:27 uNarrow:28 uNarrow:30 ', PlacesOf(Answer, 'refused'));
  Assert.Contains(Answer, 'Count at widemembers.inc:1');
end;

// positive-control: the casts of lines 36, 37 and 59 are removed
procedure TDLTV316FewerRefactorTest.RedundantCast;
begin
  var Answer: string:= Plan(['lint', '--fix', '--fix-rule', 'redundant-cast']);
  Assert.AreEqual('uCast:36 uCast:37 uCast:59 ', PlacesOf(Answer, 'fix'));
  Assert.AreEqual('uCast:45 uCast:54 uCast:60 uPick:20 ', PlacesOf(Answer, 'refused'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316FewerRefactorTest);

end.
