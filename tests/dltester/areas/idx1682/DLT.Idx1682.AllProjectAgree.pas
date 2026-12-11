unit DLT.Idx1682.AllProjectAgree;

/// <summary>1.68.2 lane IDX: `index --all` and `index --project` must stamp the SAME indexer
/// fingerprint on a project database whose manifest section lists more than one root (the
/// shape of DragLint-Cli: drag-lint.dproj + ChartsTests.dpr), so switching between the two
/// entry points re-parses nothing.</summary>
/// <remarks>New test (no PowerShell runner). Category idx1682. The scratch tree holds a Win64
/// App.dproj (+ App.dpr, UMain.pas) and a second root Tool.dpr; a private engine copy with its
/// own drag-lint.json (defaultPlatform Win32, outDir scratch, ONE section naming only scratch
/// paths) runs every step, so no real manifest or real DB is touched. Before the fix the
/// section build ignored the .dproj of a multi-root section, preprocessed as the manifest's
/// Win32 and stamped plat=win32 with no cfg limb, while `index --project App.dproj` stamped
/// plat=win64;cfg=debug;defs=..; every switch then printed "Indexer changed" and re-parsed
/// the whole DB (14 min on the real Cli DB).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>index --all vs index --project fingerprint agreement on a multi-root section.</summary>
  [TestFixture]
  [Category('idx1682')]
  TDLIdx1682AllProjectAgreeTest = class
  strict private
    FFpProject: string;
    FFpAll: string;
    FAllOut: string;
    FProjectAgainOut: string;
    FControlOut: string;
  public
    /// <summary>Runs the scenario once: --project, --all, --project, then the control.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The project run stamped the .dproj's own platform (win64) and a cfg limb.</summary>
    [Test] procedure ProjectStampsDprojBuild;
    /// <summary>index --all over the section did not re-parse what --project indexed.</summary>
    [Test] procedure AllAfterProjectNoReparse;
    /// <summary>Both entry points stamped byte-identical fingerprints.</summary>
    [Test] procedure FingerprintsAgree;
    /// <summary>index --project after --all re-parsed nothing (every closure file up to date).</summary>
    [Test] procedure ProjectAfterAllNoReparse;
    /// <summary>Positive control: a real build change (--platform Win32) IS detected.</summary>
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
  CLOSURE_FILES = '2'; { App.dpr + UMain.pas: the project summary reads 'skipped 2 up-to-date' }

{ The .dproj of the multi-root section: Win64 active platform, Debug active config. }
function AppDproj: string;
begin
  Result:= ('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
    '    <MainSource>App.dpr</MainSource>'#10'    <Config Condition="~$(Config)~==~~">Debug</Config>'#10 +
    '    <Platform Condition="~$(Platform)~==~~">Win64</Platform>'#10'  </PropertyGroup>'#10'</Project>'#10).Replace('~', '''');
end;

function Fingerprint(const pExe, pCwd, pDb: string): string;
begin
  var Row: string:= TT4.OutOf(pExe, pCwd, ['sql', '--query', 'select value from schema_meta where key=''indexer_fingerprint''', '--db', pDb]);
  var M: TMatch:= TRegEx.Match(Row, 'v=[^\s|]+');
  Result:= (if M.Success then M.Value else '');
end;

procedure TDLIdx1682AllProjectAgreeTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('idx1682allprojectagree');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    var OutDir: string:= Fx.P('out');
    TDirectory.CreateDirectory(OutDir);
    Fx.Put('app\App.dproj', AppDproj);
    Fx.Put('app\App.dpr', TT4.L(['program App;', '', 'uses', '  UMain in ''UMain.pas'';', '', 'begin', 'end.']));
    Fx.Put('app\UMain.pas', TT4.L(['unit UMain;', '', 'interface', '', 'procedure Hello;', '', 'implementation', '',
      'procedure Hello;', 'begin', 'end;', '', 'end.']));
    Fx.Put('tool\Tool.dpr', TT4.L(['program Tool;', '', 'begin', 'end.']));
    var Proj: string:= Fx.P('app\App.dproj');
    var Db: string:= TPath.Combine(OutDir, 'cli.sqlite');
    Fx.Put('eng\drag-lint.json', '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1 }, "indexes": { "outDir": "' +
      OutDir.Replace('\', '/') + '", "sections": [ { "name": "Cli", "db": "cli.sqlite", "include": ["' +
      Proj.Replace('\', '/') + '", "' + Fx.P('tool\Tool.dpr').Replace('\', '/') + '"] } ] } }');
    TT4.OutOf(Eng, Fx.Work, ['index', '--project', Proj, '--db', Db]);
    FFpProject:= Fingerprint(Eng, Fx.Work, Db);
    FAllOut:= TT4.OutOf(Eng, Fx.Work, ['index', '--all', '--only', 'Cli', '--jobs', '1']);
    FFpAll:= Fingerprint(Eng, Fx.Work, Db);
    FProjectAgainOut:= TT4.OutOf(Eng, Fx.Work, ['index', '--project', Proj, '--db', Db]);
    FControlOut:= TT4.OutOf(Eng, Fx.Work, ['index', '--project', Proj, '--db', Db, '--platform', 'Win32']);
  finally
    Fx.Free;
  end;
end;

procedure TDLIdx1682AllProjectAgreeTest.ProjectStampsDprojBuild;
begin
  Assert.IsTrue(FFpProject.Contains(';plat=win64;cfg=debug;'), 'project fingerprint: ' + FFpProject);
end;

procedure TDLIdx1682AllProjectAgreeTest.AllAfterProjectNoReparse;
begin
  Assert.IsFalse(FAllOut.Contains(CHANGED), 'index --all re-parsed: ' + FAllOut);
end;

procedure TDLIdx1682AllProjectAgreeTest.FingerprintsAgree;
begin
  Assert.AreEqual(FFpProject, FFpAll, 'project vs --all fingerprint');
end;

procedure TDLIdx1682AllProjectAgreeTest.ProjectAfterAllNoReparse;
begin
  Assert.IsFalse(FProjectAgainOut.Contains(CHANGED), 'index --project re-parsed: ' + FProjectAgainOut);
  Assert.IsTrue(TRegEx.IsMatch(FProjectAgainOut, '\bskipped ' + CLOSURE_FILES + ' up-to-date\b'),
    'not every closure file was up to date: ' + FProjectAgainOut);
end;

procedure TDLIdx1682AllProjectAgreeTest.PlatformChangeStillDetected;
begin
  Assert.IsTrue(FControlOut.Contains(CHANGED), 'a Win32 run over a Win64 DB went unnoticed: ' + FControlOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLIdx1682AllProjectAgreeTest);

end.
