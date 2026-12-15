unit DLT.V169rulestail.BuildBats;

/// <summary>E-LANE-BUILD-STAGE: no build\*.bat may name the main checkout in a command, so a bat run from a lane
/// worktree writes into that worktree and never into the main tree.</summary>
/// <remarks>A REM line may name it (history). Two controls prove the matcher fires on a command and stays silent on
/// a REM line. Category v169rulestail.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The build bats take their output folder from their own location.</summary>
  [TestFixture]
  [Category('v169rulestail')]
  TDLTV169RulestailBuildBatsTest = class
  public
    /// <summary>Positive control: a command line naming the main checkout is an offender.</summary>
    [Test] procedure ControlFiresOnACommand;
    /// <summary>Negative control: a REM line naming it is not.</summary>
    [Test] procedure ControlSilentOnARemark;
    /// <summary>No build\*.bat names the main checkout outside a REM line.</summary>
    [Test] procedure NoBatNamesTheMainCheckout;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  MAIN_RX = '(?im)^(?!\s*@?rem\b).*C:\\Projects\\Delphi-RAG-lint';

procedure TDLTV169RulestailBuildBatsTest.ControlFiresOnACommand;
begin
  Assert.IsTrue(TRegEx.IsMatch('cd /D "C:\Projects\Delphi-RAG-lint\build"', MAIN_RX), 'the matcher did not fire');
end;

procedure TDLTV169RulestailBuildBatsTest.ControlSilentOnARemark;
begin
  Assert.IsFalse(TRegEx.IsMatch('REM C:\Projects\Delphi-RAG-lint was hard-coded here', MAIN_RX), 'the matcher fired on a REM line');
end;

procedure TDLTV169RulestailBuildBatsTest.NoBatNamesTheMainCheckout;
begin
  var Offenders: string:= '';
  var Seen: Integer:= 0;
  for var BatFile: string in TDirectory.GetFiles(TDLPaths.Repo('build'), '*.bat') do
  begin
    Inc(Seen);
    if TRegEx.IsMatch(TFile.ReadAllText(BatFile), MAIN_RX) then
      Offenders:= Offenders + ' ' + TPath.GetFileName(BatFile);
  end;
  Assert.IsTrue(Seen > 0, 'no build\*.bat found: the scan would be vacuous');
  Assert.AreEqual('', Offenders, 'bats that name the main checkout in a command:');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169RulestailBuildBatsTest);

end.