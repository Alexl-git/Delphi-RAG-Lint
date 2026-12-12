unit DLT.Idx169.DprAllProjectAgree;

/// <summary>1.69 lane EXT169-CFG: `index --all` and `index --project X.dpr` must stamp the SAME
/// indexer fingerprint on a project database whose manifest section lists only a .dpr root (the
/// shape of DragLint-Tests, DragLint-CorpusScan, DragLintGraph-Tests, OCRPDF-App,
/// DragLint-ConvRulesEditor and DragLint-ConvRulesTests), so switching between the two entry
/// points re-parses nothing.</summary>
/// <remarks>New test (no PowerShell runner). Category idx169. Two sections in a private engine
/// manifest (defaultPlatform Win32, outDir scratch, scratch paths only): "Plain" = Tool.dpr with
/// no .dproj beside it; "Sib" = Sib.dpr with a Win64 Sib.dproj beside it (the CorpusScan shape).
/// Before the fix (measured 2026-12-11 with --dry-run on the deployed 1.68.2 engine, all six
/// manifest sections): `index --project X.dpr` resolved the .dpr's own build (cfg=release, the
/// sibling .dproj's platform) while `index --all` used the built-ins build (no cfg limb,
/// defaultPlatform), so every switch printed "Indexer changed" and re-parsed the whole DB.
/// 1.68.2 lane IDX (242efdd1d, area idx1682) fixed only the multi-root .dproj section.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>index --all vs index --project fingerprint agreement on .dpr-root sections.</summary>
  [TestFixture]
  [Category('idx169')]
  TDLIdx169DprAllProjectAgreeTest = class
  strict private
    FFpProjectPlain: string;
    FFpAllPlain: string;
    FAllPlainOut: string;
    FProjectPlainAgainOut: string;
    FFpProjectSib: string;
    FFpAllSib: string;
    FAllSibOut: string;
    FControlOut: string;
  public
    /// <summary>Runs both scenarios once: --project, --all, --project again, then the control.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The project run on a bare .dpr stamped a cfg limb (the shape --all must match).</summary>
    [Test] procedure ProjectOnDprStampsCfgLimb;
    /// <summary>Plain .dpr section: both entry points stamped byte-identical fingerprints.</summary>
    [Test] procedure PlainFingerprintsAgree;
    /// <summary>Plain .dpr section: index --all did not re-parse what --project indexed.</summary>
    [Test] procedure PlainAllAfterProjectNoReparse;
    /// <summary>Plain .dpr section: index --project after --all re-parsed nothing.</summary>
    [Test] procedure PlainProjectAfterAllNoReparse;
    /// <summary>.dpr with a Win64 .dproj beside it: both entry points stamped the same fingerprint
    /// (win64 platform included).</summary>
    [Test] procedure SiblingDprojFingerprintsAgree;
    /// <summary>.dpr with a Win64 .dproj beside it: index --all did not re-parse.</summary>
    [Test] procedure SiblingDprojAllNoReparse;
    /// <summary>Positive control: a real build change (--platform Win64 on the Win32 Plain DB) IS detected.</summary>
    [Test] procedure PlatformChangeStillDetected;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  CHANGED = 'Indexer changed since this DB was built';
  CLOSURE_FILES = '2'; { Tool.dpr + UTool.pas: the project summary reads 'skipped 2 up-to-date' }

{ The .dproj beside Sib.dpr: Win64 active platform, Debug active config. }
function SibDproj: string;
begin
  Result:= ('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
    '    <MainSource>Sib.dpr</MainSource>'#10'    <Config Condition="~$(Config)~==~~">Debug</Config>'#10 +
    '    <Platform Condition="~$(Platform)~==~~">Win64</Platform>'#10'  </PropertyGroup>'#10'</Project>'#10).Replace('~', '''');
end;

function Fingerprint(const pExe, pCwd, pDb: string): string;
begin
  var Row: string:= TT4.OutOf(pExe, pCwd, ['sql', '--query', 'select value from schema_meta where key=''indexer_fingerprint''', '--db', pDb]);
  var M: TMatch:= TRegEx.Match(Row, 'v=[^\s|]+');
  Result:= (if M.Success then M.Value else '');
end;

{ One unit file: `unit <pName>; interface implementation end.` }
function UnitText(const pName: string): string;
begin
  Result:= TT4.L(['unit ' + pName + ';', '', 'interface', '', 'implementation', '', 'end.']);
end;

{ A program that uses one unit beside it. }
function ProgramText(const pName, pUnit: string): string;
begin
  Result:= TT4.L(['program ' + pName + ';', '', 'uses', '  ' + pUnit + ' in ''' + pUnit + '.pas'';', '', 'begin', 'end.']);
end;

procedure TDLIdx169DprAllProjectAgreeTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('idx169dprallprojectagree');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    var OutDir: string:= Fx.P('out');
    TDirectory.CreateDirectory(OutDir);
    Fx.Put('plain\Tool.dpr', ProgramText('Tool', 'UTool'));
    Fx.Put('plain\UTool.pas', UnitText('UTool'));
    Fx.Put('sib\Sib.dpr', ProgramText('Sib', 'USib'));
    Fx.Put('sib\USib.pas', UnitText('USib'));
    Fx.Put('sib\Sib.dproj', SibDproj);
    var PlainDpr: string:= Fx.P('plain\Tool.dpr');
    var SibDpr: string:= Fx.P('sib\Sib.dpr');
    var PlainDb: string:= TPath.Combine(OutDir, 'plain.sqlite');
    var SibDb: string:= TPath.Combine(OutDir, 'sib.sqlite');
    Fx.Put('eng\drag-lint.json', '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1, "ignoreLocalConfig": true }, ' +
      '"indexes": { "outDir": "' + OutDir.Replace('\', '/') + '", "sections": [ ' +
      '{ "name": "Plain", "db": "plain.sqlite", "include": ["' + PlainDpr.Replace('\', '/') + '"] }, ' +
      '{ "name": "Sib", "db": "sib.sqlite", "include": ["' + SibDpr.Replace('\', '/') + '"] } ] } }');

    TT4.OutOf(Eng, Fx.Work, ['index', '--project', PlainDpr, '--db', PlainDb]);
    FFpProjectPlain:= Fingerprint(Eng, Fx.Work, PlainDb);
    FAllPlainOut:= TT4.OutOf(Eng, Fx.Work, ['index', '--all', '--only', 'Plain', '--jobs', '1']);
    FFpAllPlain:= Fingerprint(Eng, Fx.Work, PlainDb);
    FProjectPlainAgainOut:= TT4.OutOf(Eng, Fx.Work, ['index', '--project', PlainDpr, '--db', PlainDb]);

    TT4.OutOf(Eng, Fx.Work, ['index', '--project', SibDpr, '--db', SibDb]);
    FFpProjectSib:= Fingerprint(Eng, Fx.Work, SibDb);
    FAllSibOut:= TT4.OutOf(Eng, Fx.Work, ['index', '--all', '--only', 'Sib', '--jobs', '1']);
    FFpAllSib:= Fingerprint(Eng, Fx.Work, SibDb);

    FControlOut:= TT4.OutOf(Eng, Fx.Work, ['index', '--project', PlainDpr, '--db', PlainDb, '--platform', 'Win64']);
  finally
    Fx.Free;
  end;
end;

procedure TDLIdx169DprAllProjectAgreeTest.ProjectOnDprStampsCfgLimb;
begin
  Assert.IsTrue(FFpProjectPlain.Contains(';cfg='), 'project fingerprint on a bare .dpr: ' + FFpProjectPlain);
end;

procedure TDLIdx169DprAllProjectAgreeTest.PlainFingerprintsAgree;
begin
  Assert.AreEqual(FFpProjectPlain, FFpAllPlain, 'project vs --all fingerprint (bare .dpr)');
end;

procedure TDLIdx169DprAllProjectAgreeTest.PlainAllAfterProjectNoReparse;
begin
  Assert.IsFalse(FAllPlainOut.Contains(CHANGED), 'index --all re-parsed: ' + FAllPlainOut);
end;

procedure TDLIdx169DprAllProjectAgreeTest.PlainProjectAfterAllNoReparse;
begin
  Assert.IsFalse(FProjectPlainAgainOut.Contains(CHANGED), 'index --project re-parsed: ' + FProjectPlainAgainOut);
  Assert.IsTrue(TRegEx.IsMatch(FProjectPlainAgainOut, '\bskipped ' + CLOSURE_FILES + ' up-to-date\b'),
    'not every closure file was up to date: ' + FProjectPlainAgainOut);
end;

procedure TDLIdx169DprAllProjectAgreeTest.SiblingDprojFingerprintsAgree;
begin
  Assert.IsTrue(FFpProjectSib.Contains(';plat=win64;'), 'project fingerprint (Win64 .dproj beside the .dpr): ' + FFpProjectSib);
  Assert.AreEqual(FFpProjectSib, FFpAllSib, 'project vs --all fingerprint (.dpr + sibling .dproj)');
end;

procedure TDLIdx169DprAllProjectAgreeTest.SiblingDprojAllNoReparse;
begin
  Assert.IsFalse(FAllSibOut.Contains(CHANGED), 'index --all re-parsed: ' + FAllSibOut);
end;

procedure TDLIdx169DprAllProjectAgreeTest.PlatformChangeStillDetected;
begin
  Assert.IsTrue(FControlOut.Contains(CHANGED), 'a Win64 run over a Win32 DB went unnoticed: ' + FControlOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLIdx169DprAllProjectAgreeTest);

end.
