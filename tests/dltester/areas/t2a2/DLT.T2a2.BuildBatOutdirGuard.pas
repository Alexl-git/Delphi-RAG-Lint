unit DLT.T2a2.BuildBatOutdirGuard;

/// <summary>No build\*.bat may assign OUT (or stage) into third_party\dll without the -win32 / -win64 suffix (an x86
/// DLL beside a Win64 exe = 0xC000007B); an x86-only bat (/MACHINE:X86) is exempt. Three positive controls prove the
/// matchers can fire / stay silent, then the real scan runs over the repo's build folder.</summary>
/// <remarks>Twin of tests\autotest\run_build_bat_outdir_guard.ps1 (3 control exits + 1 scan verdict -> 4 tests; the
/// old runner counts one failure per offending bat, the twin lists every offender in one assertion message).
/// Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_build_bat_outdir_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2BuildBatOutdirGuardTest = class
  public
    /// <summary>Positive control: the matcher fires on a synthetic bad line.</summary>
    [Test] procedure ControlFiresOnBadLine;
    /// <summary>Negative control: the matcher stays silent on the -win64 line.</summary>
    [Test] procedure ControlSilentOnGoodLine;
    /// <summary>Control: a bat without /MACHINE:X86 would not be exempt.</summary>
    [Test] procedure ControlNoX86ExemptionWithoutMarker;
    /// <summary>No build\*.bat stages into third_party\dll (x86 directory) unless it is x86-only.</summary>
    [Test] procedure NoBatStagesIntoX86Dir;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  BAD_RX = '(?im)^\s*(set\s+\w+=|copy\b|xcopy\b).*third_party\\dll(?![-\w])';
  X86_RX = '(?im)/MACHINE:X86\b';

procedure TT2a2BuildBatOutdirGuardTest.ControlFiresOnBadLine;
begin
  Assert.IsTrue(TRegEx.IsMatch('set OUT=%ROOT%\third_party\dll', BAD_RX), 'control did not fire');
end;

procedure TT2a2BuildBatOutdirGuardTest.ControlSilentOnGoodLine;
begin
  Assert.IsFalse(TRegEx.IsMatch('set OUT=%ROOT%\third_party\dll-win64', BAD_RX), 'control fired on good line');
end;

procedure TT2a2BuildBatOutdirGuardTest.ControlNoX86ExemptionWithoutMarker;
begin
  Assert.IsFalse(TRegEx.IsMatch('copy a.dll %ROOT%\third_party\dll\a.dll', X86_RX), 'a bat without /MACHINE:X86 would be exempt');
end;

procedure TT2a2BuildBatOutdirGuardTest.NoBatStagesIntoX86Dir;
begin
  var Offenders: string:= '';
  var Seen: Integer:= 0;
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('build'), '*.bat') do
  begin
    Inc(Seen);
    var Text: string:= TFile.ReadAllText(F);
    if TRegEx.IsMatch(Text, BAD_RX) and not TRegEx.IsMatch(Text, X86_RX) then
      Offenders:= Offenders + ' ' + TPath.GetFileName(F);
  end;
  Assert.IsTrue(Seen > 0, 'no build\*.bat found: the scan would be vacuous');
  Assert.AreEqual('', Offenders, 'bats staging into third_party\dll:');
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BuildBatOutdirGuardTest);

end.
