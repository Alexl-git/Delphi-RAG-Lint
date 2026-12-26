unit DLT.V270instdoc27.SetupStop;

/// <summary>Static guard of installer\drag-lint.iss: the setup ends its own engine hold, the uninstaller stops
/// the engines of its own bin folder before anything is removed, and retired rule files are deleted.</summary>
/// <remarks>Reads the script only; setup is never run. Category v270instdoc27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Setup and uninstall engine handling.</summary>
  [TestFixture]
  [Category('v270instdoc27')]
  TDLV270SetupStopTest = class
  public
    /// <summary>The hold is owned by the setup and DeinitializeSetup ends it (also after cancel or failure).</summary>
    [Test] procedure SetupEndsItsHold;
    /// <summary>InitializeUninstall stops the engines of {app}\bin, refuses when a program still runs from there,
    /// and tells the user so; DeinitializeUninstall ends the hold.</summary>
    [Test] procedure UninstallStopsOwnEnginesFirst;
    /// <summary>No stop request anywhere in the script is without --exe-dir.</summary>
    [Test] procedure NoUnscopedStop;
    /// <summary>The rule files that released setups shipped and this one does not are in [InstallDelete].</summary>
    [Test] procedure RetiredRuleFilesAreDeleted;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

/// <summary>The script without its brace and semicolon-line comments.</summary>
function Script: string;
begin
  Result := TRegEx.Replace(TFile.ReadAllText(TDLPaths.Repo('installer\drag-lint.iss')), '(?m)^\s*;.*$', '');
  Result := TRegEx.Replace(Result, '\{ [^}]*\}', '');
end;

/// <summary>Text of one [Code] routine, from its header to the first end; in column one.</summary>
function Routine(const pName: string): string;
begin
  Result := TRegEx.Match(Script, '(?ms)^(?:procedure|function) ' + pName + '\b.*?^end;').Value;
  Assert.AreNotEqual('', Result, 'routine not found: ' + pName);
end;

procedure TDLV270SetupStopTest.SetupEndsItsHold;
begin
  Assert.Contains(Routine('StopRunningEngines'), '''ide-release --seconds 900 --owner {#HoldOwner}''');
  Assert.Contains(Routine('ReleaseHold'), '''ide-release --resume --owner {#HoldOwner}''');
  Assert.Contains(Routine('DeinitializeSetup'), 'ReleaseHold');
end;

procedure TDLV270SetupStopTest.UninstallStopsOwnEnginesFirst;
var
  Init: string;
begin
  Init := Routine('InitializeUninstall');
  Assert.Contains(Init, 'StopInstalledEngines');
  Assert.Contains(Init, 'ProcessesFrom(ExpandConstant(''{app}\bin''))');
  Assert.Contains(Init, 'SuppressibleMsgBox');
  Assert.Contains(Init, 'Result:= False');
  Assert.Contains(Routine('StopInstalledEngines'), 'stop-now --exe-dir "'' + ExpandConstant(''{app}\bin'')');
  Assert.Contains(Routine('StopInstalledEngines'), '--owner {#HoldOwner}');
  Assert.Contains(Routine('ProcessesFrom'), 'ExecutablePath LIKE');
  Assert.Contains(Routine('DeinitializeUninstall'), 'ReleaseHold');
end;

procedure TDLV270SetupStopTest.NoUnscopedStop;
var
  Stop: TMatch;
  Seen: Integer;
begin
  Seen := 0;
  for Stop in TRegEx.Matches(Script, '''(?:stop-now|shutdown)(?: --[^'']*)?''') do
  begin
    Inc(Seen);
    Assert.Contains(Stop.Value, '--exe-dir');
  end;
  Assert.IsTrue(Seen > 0, 'no stop request found: the pattern is broken');
end;

procedure TDLV270SetupStopTest.RetiredRuleFilesAreDeleted;
var
  Name: string;
begin
  for Name in TArray<string>.Create('type-alias-not-distinct.json', 'type-alias-not-distinct.scm',
    'fresh-instance-as-argument.json', 'fresh-instance-as-argument.scm', 'gettickcount-wraparound.json', 'gettickcount-wraparound.scm') do
    Assert.Contains(Script, 'Type: files; Name: "{app}\bin\rules\' + Name + '"');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270SetupStopTest);

end.
