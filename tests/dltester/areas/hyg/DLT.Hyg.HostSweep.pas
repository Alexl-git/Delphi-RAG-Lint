unit DLT.Hyg.HostSweep;

/// <summary>Safety guard (HOSTSWEEP 1.71): no test, tool or build script may use a Windows
/// system tool as a stub or fake engine. hostname.exe treats its first argument as a NEW
/// computer name, so a run that hands it engine arguments tries to rename the machine.</summary>
/// <remarks>The dedicated stub is tests\tools\stub-engine (stub-engine.exe beside the tester).
/// The scan reads source text only (.pas .dpr .ps1 .bat .cmd) under tests, tools and build,
/// skips build output folders and this unit itself. Category hyg.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>System-tool-as-engine scan.</summary>
  [TestFixture]
  [Category('hyg')]
  THygHostSweepTests = class
  public
    /// <summary>No scanned file names hostname.exe or copies where.exe from System32 (a system tool as engine).</summary>
    [Test] procedure NoFileNamesSystemToolAsEngine;
    /// <summary>Positive control: the scan flags a planted line that copies hostname.exe, so a clean result is not vacuous.</summary>
    [Test] procedure ScanFlagsPlantedHostname;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Temp;

const
  // built from parts so this unit's own text never matches itself
  BAD_PATTERN = '(?i)\bhost' + 'name\.exe|System32\\where\.' + 'exe';
  SCAN_EXTS: array[0..4] of string = ('.pas', '.dpr', '.ps1', '.bat', '.cmd');

function IsOutputPath(const pPath: string): Boolean;
begin
  Result:= pPath.Contains('\Win64\') or pPath.Contains('\Win32\') or pPath.Contains('\_dcu\') or pPath.Contains('\dcu-');
end;

function ScanText(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, BAD_PATTERN);
end;

procedure THygHostSweepTests.NoFileNamesSystemToolAsEngine;
begin
  var Bad: string:= '';
  for var Root: string in ['tests', 'tools', 'build'] do
  begin
    var Dir: string:= TDLPaths.Repo(Root);
    if not TDirectory.Exists(Dir) then Continue;
    for var F: string in TDirectory.GetFiles(Dir, '*.*', TSearchOption.soAllDirectories) do
    begin
      if not MatchStr(LowerCase(ExtractFileExt(F)), SCAN_EXTS) then Continue;
      if IsOutputPath(F) or SameText(ExtractFileName(F), 'DLT.Hyg.HostSweep.pas') then Continue;
      if ScanText(TFile.ReadAllText(F, TEncoding.ASCII)) then Bad:= Bad + ' ' + F;
    end;
  end;
  Assert.AreEqual('', Bad, 'files naming a system tool as an engine (use tests\tools\stub-engine)');
end;

procedure THygHostSweepTests.ScanFlagsPlantedHostname;
begin
  Assert.IsTrue(ScanText('copy /Y "%SystemRoot%\System32\host' + 'name.exe" x.exe'), 'planted hostname copy flagged');
  Assert.IsFalse(ScanText('copy stub-engine.exe x.exe'), 'the dedicated stub is not flagged');
end;

initialization
  TDUnitX.RegisterTestFixture(THygHostSweepTests);

end.
