unit DLT.T4e4.ReleaseShipsSwitchGuard;

/// <summary>Twin of run_release_ships_switch_guard.ps1: drag-lint-switch.exe must be built, staged, shipped and verified by build\build_draglint_win64.bat and build\pack-lint-release.ps1 (a STATIC read of the two scripts' text; nothing is built, staged or packed).</summary>
/// <remarks>12 runner checks -> 12 tests, 1:1: six line checks plus their six positive controls ("control: NAME fails when the line is removed"), ids = the runner's PASS lines. The twin only READS the two scripts; it never runs build_draglint_win64.bat, pack-lint-release.ps1 or stage-engine.ps1. The runner's control copies the script into a scratch folder with the matching lines removed and re-matches; the twin does the same on the line list in memory. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_release_ships_switch_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4ReleaseShipsSwitchGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReleaseShipsSwitchGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4e4.Common;


type
  /// <summary>One line check: name, repo-relative script, regex a line must match.</summary>
  TLineCheck = record
    Name: string;
    Script: string;
    Rx: string;
  end;

const
  BAT = 'build\build_draglint_win64.bat';
  PACK = 'build\pack-lint-release.ps1';
  CHECKS: array[0..5] of TLineCheck = (
    (Name: 'bat builds the switch dproj'; Script: BAT; Rx: 'msbuild.*drag-lint-switch\.dproj'),
    (Name: 'bat stages it via stage-engine'; Script: BAT; Rx: 'stage-engine\.ps1.*drag-lint-switch\.exe'),
    (Name: 'pack builds the switch dproj'; Script: PACK; Rx: 'msbuild.*\$swProj|drag-lint-switch\.dproj'),
    (Name: 'pack stages it via stage-engine'; Script: PACK; Rx: 'stage-engine\.ps1.*drag-lint-switch\.exe'),
    (Name: 'pack copies it into the zip'; Script: PACK; Rx: 'Copy-Item.*drag-lint-switch\.exe.*\$stg'),
    (Name: 'pack verifies it in the win64 zip'; Script: PACK; Rx: 'foreach \(\$need in .*''drag-lint-switch\.exe'''));

function ControlId(const pName: string): string;
begin
  Result:= 'control: ' + pName + ' fails when the line is removed';
end;

procedure TDLT4e4ReleaseShipsSwitchGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4releaseshipsswitchguard');
  try
    for var C: TLineCheck in CHECKS do
    begin
      var Lines: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(C.Script));
      var Hits: Integer:= 0;
      var Kept: TArray<string>:= nil;
      for var Ln: string in Lines do
        if TRegEx.IsMatch(Ln, C.Rx, [roIgnoreCase]) then
          Inc(Hits)
        else
          Kept:= Kept + [Ln];
      FRec.Add(C.Name, Hits >= 1, 'no line of ' + C.Script + ' matches ' + C.Rx);
      var Left: Integer:= 0;
      for var Ln: string in Kept do
        if TRegEx.IsMatch(Ln, C.Rx, [roIgnoreCase]) then
          Inc(Left);
      FRec.Add(ControlId(C.Name), Left = 0, 'a matching line is still there with the line removed');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4ReleaseShipsSwitchGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4ReleaseShipsSwitchGuardTest.T1ReleaseShipsSwitchGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: TLineCheck in CHECKS do
    Result:= Result + [C.Name, ControlId(C.Name)];
end;

initialization
  TC4Registry.Add('T1ReleaseShipsSwitchGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4ReleaseShipsSwitchGuardTest);

end.