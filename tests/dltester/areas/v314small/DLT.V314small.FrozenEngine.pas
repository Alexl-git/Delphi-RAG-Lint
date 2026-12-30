unit DLT.V314small.FrozenEngine;

/// <summary>2.14 SMALL314. The engine 1.62.0 that tests compare with stands outside C:\TEMP, where a clean-up took it on
/// 29 December 2026, and its absence is said in words that name the path and the way to get it back.</summary>
/// <remarks>RED on the base: TDLPaths had no such place, the battery looked in C:\TEMP and said nothing. Category v314small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The place of the frozen engine.</summary>
  [TestFixture]
  [Category('v314small')]
  TDLTV314smallFrozenEngineTest = class
  strict private
    FWork: string;
    FBefore: string;
    FOldExe: string;
  public
    /// <summary>Points the place to an empty folder of this test.</summary>
    [Setup] procedure Setup;
    /// <summary>Puts the environment back and removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without DL_FROZEN_RELEASES the place is no temp folder.</summary>
    [Test] procedure PlaceIsNoTempFolder;
    /// <summary>A missing engine is reported with its path, what is not tested then, and the release to take.</summary>
    [Test] procedure MissingIsSaid;
    /// <summary>Nothing is said when it is there.</summary>
    [Test] procedure KeepQuietWhenThere;
    /// <summary>The battery takes the frozen engine when no other release is named or found.</summary>
    [Test] procedure BatterySearchesThere;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.SysUtils,
  DLB.Tree,
  DLT.Paths;

const
  ENV_PLACE = 'DL_FROZEN_RELEASES';
  ENV_OLD = 'DRAGLINT_OLD_EXE';

{ '' removes the variable. }
procedure SetVariable(const pName, pValue: string);
begin
  Win32Check(SetEnvironmentVariable(PChar(pName), if pValue = '' then nil else PChar(pValue)) or (GetLastError = ERROR_ENVVAR_NOT_FOUND));
end;

procedure TDLTV314smallFrozenEngineTest.Setup;
begin
  FBefore:= GetEnvironmentVariable(ENV_PLACE);
  FOldExe:= GetEnvironmentVariable(ENV_OLD);
  FWork:= TPath.Combine(TPath.GetTempPath, 'v314frozen-' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(FWork);
  SetVariable(ENV_PLACE, FWork);
  SetVariable(ENV_OLD, '');
end;

procedure TDLTV314smallFrozenEngineTest.TearDown;
begin
  SetVariable(ENV_PLACE, FBefore);
  SetVariable(ENV_OLD, FOldExe);
  TDirectory.Delete(FWork, True);
end;

procedure TDLTV314smallFrozenEngineTest.PlaceIsNoTempFolder;
begin
  SetVariable(ENV_PLACE, '');
  Assert.IsTrue(TPath.IsPathRooted(TDLPaths.FrozenReleases), TDLPaths.FrozenReleases);
  Assert.IsFalse(TDLPaths.FrozenReleases.ToUpper.Contains('\TEMP'), TDLPaths.FrozenReleases);
end;

procedure TDLTV314smallFrozenEngineTest.MissingIsSaid;
begin
  var Text: string:= TDLPaths.FrozenEngineMissing;
  Assert.Contains(Text, TPath.Combine(FWork, 'rel-1.62.0-alpha\drag-lint-v1.62.0-alpha-win64\drag-lint.exe'));
  Assert.Contains(Text, 'SKIPPED');
  Assert.Contains(Text, 'GitHub release v1.62.0-alpha');
end;

procedure TDLTV314smallFrozenEngineTest.KeepQuietWhenThere;
begin
  TDirectory.CreateDirectory(ExtractFileDir(TDLPaths.FrozenEngine));
  TFile.WriteAllText(TDLPaths.FrozenEngine, 'x');
  Assert.AreEqual('', TDLPaths.FrozenEngineMissing);
end;

{ A release of version 1.99.0 in the frozen place is newer than every other one below the tree's own. The tree is one of this test, of version 2.0.0. }
procedure TDLTV314smallFrozenEngineTest.BatterySearchesThere;
begin
  var Tree: string:= TPath.Combine(FWork, 'tree');
  TDirectory.CreateDirectory(TPath.Combine(Tree, 'src\core'));
  TFile.WriteAllText(TPath.Combine(Tree, 'src\core\DRagLint.Core.Model.pas'), 'const DRAGLINT_VERSION = ''2.0.0'';');
  var Exe: string:= TPath.Combine(FWork, 'rel-1.99.99\drag-lint-v1.99.99-win64\drag-lint.exe');
  TDirectory.CreateDirectory(ExtractFileDir(Exe));
  TFile.WriteAllText(Exe, 'x');
  Assert.AreEqual(Exe, TDLBTree.OldEngine(Tree, '').Path);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314smallFrozenEngineTest);

end.
