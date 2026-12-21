unit DLT.V230g1unitsrc.SectionUnitSource;

/// <summary>2.3 lane G1UNITSRC (finding G1 of COPYSEL2): the used-unit source that answers
/// {$IF Declared(X)} and {$IF X = n} in a used unit is process-wide state. A project (closure) section
/// of `index --all` installs the library DB as that source and never removed it, so a folder or library
/// section that ran AFTER it in the same run parsed with the project's lookups: its symbols (and its
/// fingerprints) depended on section order. Each section now runs with no unit source unless it installs
/// its own, and the previous one is restored when the section ends.</summary>
/// <remarks>Fixture: a private library (G1Lib.pas declares DL_G1_LEVEL = 3, indexed as the Win32
/// registry library through DRAGLINT_TEST_BDS_REGISTRY), folder fold\ (G1Use.pas, uses G1Lib; ProbeDecl
/// under IF Declared(DL_G1_LEVEL), ProbeConst under IF DL_G1_LEVEL = 3) and project App.dproj (PUse.pas,
/// the same two IFs). The private engine's manifest orders the sections Library, FoldA, Proj, FoldB;
/// FoldA and FoldB index the same folder into different DBs. One `index --all --jobs 1` run.
/// LOCALAPPDATA and the Studio registry are private for the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A folder section indexes the same symbols whether it runs before or after a project section.</summary>
  [TestFixture]
  [Category('v230g1unitsrc')]
  TDLV230G1UnitSrcSectionTest = class
  strict private
    FFoldA   : string;
    FFoldB   : string;
    FProj    : string;
    FLog     : string;
    FOldLocal: string;
    FOldReg  : string;
  public
    /// <summary>Builds the fixture and runs the library, then the whole manifest, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>FoldB (after Proj) holds exactly the probes FoldA (before Proj) holds.</summary>
    [Test] procedure U1_FolderAfterProjectMatchesBefore;
    /// <summary>A folder section has no used-unit source: the constant test of a used unit is not answered.</summary>
    [Test] procedure U2_FolderSectionReadsNoUnitSource;
    /// <summary>Positive control: the project section still answers both IFs from the library DB.</summary>
    [Test] procedure U3_ProjectSectionStillReadsLibrary;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  LocalEnv  = 'LOCALAPPDATA';
  RegEnv    = 'DRAGLINT_TEST_BDS_REGISTRY';
  ProbesSql = 'select name from symbols where name like ''Probe%'' order by 1';
  ProbeConstName = 'ProbeConst';

{ The probe symbols of one DB, one per line, in name order. }
function Probes(const pExe, pCwd, pDb: string): string;
begin
  var Names: TArray<string>:= nil;
  for var Line: string in TT4.OutOf(pExe, pCwd, ['sql', '--query', ProbesSql, '--db', pDb]).Split([#13, #10]) do
    if Line.Trim.StartsWith('Probe') then Names:= Names + [Line.Trim + ';'];
  Result:= string.Join('', Names);
end;

function UsesUnit(const pName: string): string;
begin
  Result:= TT4.L(['unit ' + pName + ';', 'interface', 'uses G1Lib;', '{$IF Declared(DL_G1_LEVEL)}', 'procedure ProbeDecl;',
    '{$IFEND}', '{$IF DL_G1_LEVEL = 3}', 'procedure ProbeConst;', '{$IFEND}', 'implementation', 'end.']);
end;

procedure TDLV230G1UnitSrcSectionTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v230-g1unitsrc');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    var Root: string:= Fx.Work;
    var J: string:= Root.Replace('\', '/');
    Fx.Put('lib\G1Lib.pas', TT4.L(['unit G1Lib;', 'interface', 'const', '  DL_G1_LEVEL = 3;', 'implementation', 'end.']));
    Fx.Put('fold\G1Use.pas', UsesUnit('G1Use'));
    Fx.Put('app\PUse.pas', UsesUnit('PUse'));
    Fx.Put('app\App.dpr', TT4.L(['program App;', 'uses', '  PUse in ''PUse.pas'';', 'begin', 'end.']));
    Fx.Put('app\App.dproj', ('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
      '    <MainSource>App.dpr</MainSource>'#10'    <Config Condition="~$(Config)~==~~">Debug</Config>'#10 +
      '    <Platform Condition="~$(Platform)~==~~">Win32</Platform>'#10'  </PropertyGroup>'#10'</Project>'#10).Replace('~', ''''));
    TDirectory.CreateDirectory(Fx.P('out'));
    TDirectory.CreateDirectory(Fx.P('local'));
    var LibPath: string:= '{"Search Path":"' + Fx.P('lib').Replace('\', '\\') + '","Browsing Path":""}';
    Fx.Put('bds-registry.json', '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + LibPath + ',"Win64":' + LibPath +
      '},"Environment Variables":{}}}');
    Fx.Put('eng\drag-lint.json', '{ "isolated": true, "settings": { "studio": "37.0", "defaultPlatform": "Win32", "maxJobs": 1 },' +
      ' "indexes": { "outDir": "' + J + '/out", "sections": [' +
      ' { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win32"] },' +
      ' { "name": "FoldA", "db": "folda.sqlite", "include": ["' + J + '/fold"] },' +
      ' { "name": "Proj", "db": "proj.sqlite", "include": ["' + J + '/app/App.dproj"] },' +
      ' { "name": "FoldB", "db": "foldb.sqlite", "include": ["' + J + '/fold"] } ] } }');
    FOldLocal:= GetEnvironmentVariable(LocalEnv);
    FOldReg:= GetEnvironmentVariable(RegEnv);
    SetEnvironmentVariable(LocalEnv, PChar(Fx.P('local')));
    SetEnvironmentVariable(RegEnv, PChar(Fx.P('bds-registry.json')));
    { the library first, so the project section finds a library DB to install as its source }
    FLog:= TT4.OutOf(Eng, Root, ['index', '--all', '--only', 'Library', '--jobs', '1']);
    FLog:= FLog + TT4.OutOf(Eng, Root, ['index', '--all', '--jobs', '1']);
    FFoldA:= Probes(Eng, Root, Fx.P('out\folda.sqlite'));
    FFoldB:= Probes(Eng, Root, Fx.P('out\foldb.sqlite'));
    FProj := Probes(Eng, Root, Fx.P('out\proj.sqlite'));
  finally
    Fx.Free;
  end;
end;

procedure TDLV230G1UnitSrcSectionTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
end;

procedure TDLV230G1UnitSrcSectionTest.U1_FolderAfterProjectMatchesBefore;
begin
  Assert.AreNotEqual('', FFoldA, 'FoldA indexed no probe at all: ' + FLog);
  Assert.AreEqual(FFoldA, FFoldB, 'the folder section after the project section parsed differently: ' + FLog);
end;

procedure TDLV230G1UnitSrcSectionTest.U2_FolderSectionReadsNoUnitSource;
begin
  Assert.DoesNotContain(FFoldA, ProbeConstName, 'FoldA (before Proj) answered a used-unit constant');
  Assert.DoesNotContain(FFoldB, ProbeConstName, 'FoldB (after Proj) answered a used-unit constant: it inherited Proj''s unit source');
end;

procedure TDLV230G1UnitSrcSectionTest.U3_ProjectSectionStillReadsLibrary;
begin
  Assert.AreEqual('ProbeConst;ProbeDecl;', FProj, 'the project section must answer both IFs from the library DB: ' + FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230G1UnitSrcSectionTest);

end.
