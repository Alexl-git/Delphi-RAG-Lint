unit DLT.FixAcc170.DprSiblingBuild;

/// <summary>1.70 lane FIXACC job 2: `index --project X.dpr` must stamp the build of the X.dproj
/// beside it, exactly as `index --project X.dproj` does, so the two entry points never flip one
/// project database between two fingerprints.</summary>
/// <remarks>New test (no PowerShell runner). Category fixacc170. ACCEPT-170 found the Loader pair
/// "not comparable": the 1.69 copy said cfg=&lt;json&gt;;defs=9262dac3, the 1.70 re-parse
/// cfg=debug;defs=76bbdd65. Measured 2026-12-18 with --dry-run on a copy of the real database:
/// `index --project Loader2025.dproj` resolves `cfg=Debug source=dproj defs=76bbdd65`,
/// `index --project Loader2025.dpr` resolves `cfg=&lt;json&gt; source=delphilsp defs=9262dac3` -- a
/// .dpr carries no Config marker, so ResolveActiveBuild fell to the Loader2025.delphilsp.json
/// beside it and ignored the Loader2025.dproj (whose platform it already took). Every switch
/// between the two entry points re-parsed the whole database. Control: a .dpr with NO .dproj
/// beside it still takes its delphilsp.json (owner D1 unchanged).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A .dpr with a .dproj beside it indexes with the .dproj's build.</summary>
  [TestFixture]
  [Category('fixacc170')]
  TDLFixAcc170DprSiblingBuildTest = class
  strict private
    FFpDproj: string;
    FFpDpr: string;
    FDprOut: string;
    FFpLone: string;
  public
    /// <summary>Indexes Ld.dproj, then Ld.dpr into the same database; then the lone .dpr control.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The .dproj entry point stamped the .dproj's active config (Debug).</summary>
    [Test] procedure DprojStampsItsConfig;
    /// <summary>The .dpr entry point stamped the byte-identical fingerprint.</summary>
    [Test] procedure DprStampsTheSiblingDprojBuild;
    /// <summary>The .dpr run after the .dproj run re-parsed nothing.</summary>
    [Test] procedure DprAfterDprojNoReparse;
    /// <summary>Control: a .dpr with no .dproj beside it still uses its delphilsp.json.</summary>
    [Test] procedure LoneDprStillUsesDelphiLsp;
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
  LSP_JSON = '{"settings":{"dllname":"dcc32370.dll","dccOptions":"-DFROMJSON"}}';

{ The .dproj beside Ld.dpr: Win32 active platform, Debug active config. }
function LdDproj: string;
begin
  Result:= ('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
    '    <MainSource>Ld.dpr</MainSource>'#10'    <Config Condition="~$(Config)~==~~">Debug</Config>'#10 +
    '    <Platform Condition="~$(Platform)~==~~">Win32</Platform>'#10'  </PropertyGroup>'#10'</Project>'#10).Replace('~', '''');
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

procedure TDLFixAcc170DprSiblingBuildTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('fixacc170dprsiblingbuild');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    var OutDir: string:= Fx.P('out');
    TDirectory.CreateDirectory(OutDir);
    Fx.Put('ld\Ld.dpr', ProgramText('Ld', 'ULd'));
    Fx.Put('ld\ULd.pas', UnitText('ULd'));
    Fx.Put('ld\Ld.dproj', LdDproj);
    Fx.Put('ld\Ld.delphilsp.json', LSP_JSON);
    Fx.Put('lone\Lone.dpr', ProgramText('Lone', 'ULone'));
    Fx.Put('lone\ULone.pas', UnitText('ULone'));
    Fx.Put('lone\Lone.delphilsp.json', LSP_JSON);
    var LdDb: string:= TPath.Combine(OutDir, 'ld.sqlite');
    var LoneDb: string:= TPath.Combine(OutDir, 'lone.sqlite');
    Fx.Put('eng\drag-lint.json', '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1, "ignoreLocalConfig": true }, ' +
      '"indexes": { "outDir": "' + OutDir.Replace('\', '/') + '", "sections": [ ' +
      '{ "name": "Ld", "db": "ld.sqlite", "include": ["' + Fx.P('ld\Ld.dproj').Replace('\', '/') + '"] } ] } }');

    TT4.OutOf(Eng, Fx.Work, ['index', '--project', Fx.P('ld\Ld.dproj'), '--db', LdDb]);
    FFpDproj:= Fingerprint(Eng, Fx.Work, LdDb);
    FDprOut:= TT4.OutOf(Eng, Fx.Work, ['index', '--project', Fx.P('ld\Ld.dpr'), '--db', LdDb]);
    FFpDpr:= Fingerprint(Eng, Fx.Work, LdDb);

    TT4.OutOf(Eng, Fx.Work, ['index', '--project', Fx.P('lone\Lone.dpr'), '--db', LoneDb]);
    FFpLone:= Fingerprint(Eng, Fx.Work, LoneDb);
  finally
    Fx.Free;
  end;
end;

procedure TDLFixAcc170DprSiblingBuildTest.DprojStampsItsConfig;
begin
  Assert.IsTrue(FFpDproj.Contains(';cfg=debug;'), '.dproj fingerprint: ' + FFpDproj);
end;

procedure TDLFixAcc170DprSiblingBuildTest.DprStampsTheSiblingDprojBuild;
begin
  Assert.AreEqual(FFpDproj, FFpDpr, '.dproj vs .dpr entry point fingerprint');
end;

procedure TDLFixAcc170DprSiblingBuildTest.DprAfterDprojNoReparse;
begin
  Assert.IsFalse(FDprOut.Contains(CHANGED), 'index --project X.dpr re-parsed: ' + FDprOut);
end;

procedure TDLFixAcc170DprSiblingBuildTest.LoneDprStillUsesDelphiLsp;
begin
  Assert.IsTrue(FFpLone.Contains(';cfg=<json>;'), 'lone .dpr fingerprint: ' + FFpLone);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixAcc170DprSiblingBuildTest);

end.
