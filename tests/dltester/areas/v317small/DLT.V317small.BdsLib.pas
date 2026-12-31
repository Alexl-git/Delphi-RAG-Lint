unit DLT.V317small.BdsLib;

/// <summary>A library path entry written with $(BDSLIB) is walked: it is RootDir\lib of the Studio.</summary>
/// <remarks>Category v317small. The registry is a fixture file (DRAGLINT_TEST_BDS_REGISTRY) with its RootDir inside
/// the work folder.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Macros of the library path.</summary>
  [TestFixture]
  [Category('v317small')]
  TDLTV317BdsLibTest = class
  public
    /// <summary>A unit under $(BDSLIB)\$(Platform)\release is in the library index, as is one under $(BDS).</summary>
    [Test] procedure BdsLib_Entry_IsWalked;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.WorkDir;

const
  FIXTURE_VAR = 'DRAGLINT_TEST_BDS_REGISTRY';
  UNIT_TEXT = 'unit %s;' + sLineBreak + 'interface' + sLineBreak + 'procedure %sProc;' + sLineBreak +
    'implementation' + sLineBreak + 'procedure %sProc; begin end;' + sLineBreak + 'end.' + sLineBreak;

procedure TDLTV317BdsLibTest.BdsLib_Entry_IsWalked;

  function Json(const pPath: string): string;
  begin
    Result:= pPath.Replace('\', '\\');
  end;

  procedure WriteUnit(const pFolder, pName: string);
  begin
    TDirectory.CreateDirectory(pFolder);
    TFile.WriteAllText(TPath.Combine(pFolder, pName + '.pas'), Format(UNIT_TEXT, [pName, pName, pName]), TEncoding.ASCII);
  end;

begin
  var Work: string:= TDLWorkDir.New('v317bdslib');
  var Old: string:= GetEnvironmentVariable(FIXTURE_VAR);
  try
    var Studio: string:= TPath.Combine(Work, 'studio');
    WriteUnit(TPath.Combine(Studio, 'lib\Win32\release'), 'UnderBdsLib');
    WriteUnit(TPath.Combine(Studio, 'extra'), 'UnderBds');
    var Fixture: string:= TPath.Combine(Work, 'registry.json');
    TFile.WriteAllText(Fixture, '{"37.0":{"RootDir":"' + Json(Studio) + '","Library":{"Win32":{"Search Path":"' +
      Json('$(BDSLIB)\$(Platform)\release;$(BDS)\extra') + '"}}}}', TEncoding.ASCII);
    var Config: string:= TPath.Combine(Work, 'manifest.json');
    TFile.WriteAllText(Config, '{"isolated":true,"settings":{"studio":"37.0","defaultPlatform":"Win32"},"indexes":{"outDir":"' +
      Json(Work) + '","sections":[{"name":"Library","db":"' + Json(TPath.Combine(Work, 'library-{platform}.sqlite')) +
      '","source":"registry-libraries","platforms":["Win32"]}]}}', TEncoding.ASCII);
    SetEnvironmentVariable(FIXTURE_VAR, PChar(Fixture));
    var Run:= TDLEngine.Run(['index', '--all', '--config', Config, '--only', 'Library', '--platform', 'win32',
      '--rule-cache-warm', 'off'], Work);
    Assert.AreEqual(0, Run.ExitCode, Run.Both);
    var Db: string:= TPath.Combine(Work, 'library-Win32.sqlite');
    var Control:= TDLEngine.Run(['query', '--name', 'UnderBdsProc', '--db', Db], Work);
    Assert.Contains(Control.Both, 'UnderBds.pas', 'control: ' + Run.Both);
    var Found:= TDLEngine.Run(['query', '--name', 'UnderBdsLibProc', '--db', Db], Work);
    Assert.Contains(Found.Both, 'UnderBdsLib.pas', Run.Both);
  finally
    if Old = '' then SetEnvironmentVariable(FIXTURE_VAR, nil)
    else SetEnvironmentVariable(FIXTURE_VAR, PChar(Old));
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV317BdsLibTest);

end.
