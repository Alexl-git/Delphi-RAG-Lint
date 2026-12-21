unit DLT.T2c1.ConfigDefaultsSourceNamed;

/// <summary>A .drag-lint.json defaults file is NAMED wherever it decides a write, and a broken one stops the
/// source writers: a missing config "db" is refused naming the file and the key (A) while a command-line
/// --db keeps the explicit wording and names no file (B); `index --project` names the file that supplied
/// the db (C, control D); a broken config refuses `document --apply` (E) and `lint --fix --apply` (F) but
/// not a `document` dry run (G).</summary>
/// <remarks>Twin of tests\autotest\run_config_defaults_source_named.ps1 (15 checks -> 15 tests, same
/// expectations). The `document` runs are SPAWNED engine processes (TFX.Document: the in-process document
/// verb keeps a cache across --db). Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>run_config_defaults_source_named.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cConfigSourceNamedTest = class
  strict private
    FWork: string;
    FProj: string;
    FU1: string;
    FGoodDb: string;
    FCfgFile: string;
    FA: TDLRunResult;
    FAErr: string;
    FB: TDLRunResult;
    FBErr: string;
    FC: TDLRunResult;
    FCDbLine: string;
    FCSrcLine: string;
    FD: TDLRunResult;
    FE: Integer;
    FEText: string;
    FEUnchanged: Boolean;
    FF: Integer;
    FFText: string;
    FG: Integer;
    FGText: string;
    function FirstLineStarting(const pText, pPrefix: string): string;
  public
    /// <summary>Stages the project and the config folders and runs scenarios A..G once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A1. A config "db" naming a missing file exits 2.</summary>
    [Test] procedure A1ExitTwo;
    /// <summary>A2. The ERROR line names the config file.</summary>
    [Test] procedure A2ErrorNamesConfigFile;
    /// <summary>A3. The ERROR line names the "db" key.</summary>
    [Test] procedure A3ErrorNamesDbKey;
    /// <summary>B1. Control: a command-line --db naming a missing file exits 2.</summary>
    [Test] procedure B1ExitTwo;
    /// <summary>B2. The ERROR line is present and names no defaults file.</summary>
    [Test] procedure B2NamesNoDefaultsFile;
    /// <summary>B3. The explicit --db wording is kept.</summary>
    [Test] procedure B3KeepsExplicitWording;
    /// <summary>C1. index --project exits 0 and prints Database: A.sqlite.</summary>
    [Test] procedure C1IndexUsesConfigDb;
    /// <summary>C2. A line names the defaults file as the source of the db.</summary>
    [Test] procedure C2SourceLineNamesConfig;
    /// <summary>D1. Control: with a command-line --db no line names the defaults file as the db source.</summary>
    [Test] procedure D1ControlNoSourceLine;
    /// <summary>E1. Broken defaults + document --apply exits 2.</summary>
    [Test] procedure E1DocumentApplyExitTwo;
    /// <summary>E2. document --apply says it is refusing to write.</summary>
    [Test] procedure E2DocumentApplyRefuses;
    /// <summary>E3. The unit is unchanged.</summary>
    [Test] procedure E3UnitUnchanged;
    /// <summary>F1. Broken defaults + lint --fix --apply exits 2.</summary>
    [Test] procedure F1LintFixApplyExitTwo;
    /// <summary>F2. lint --fix --apply says it is refusing to write.</summary>
    [Test] procedure F2LintFixApplyRefuses;
    /// <summary>G1. Control: broken defaults + document dry run is not refused (exit 0).</summary>
    [Test] procedure G1DryRunNotRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

function TDLT2cConfigSourceNamedTest.FirstLineStarting(const pText, pPrefix: string): string;
begin
  Result:= '';
  for var L: string in pText.Replace(#13, '').Split([#10]) do
    if L.StartsWith(pPrefix) then
      Exit(L);
end;

procedure TDLT2cConfigSourceNamedTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('cfgsrcnamed');
  FProj:= TPath.Combine(FWork, 'p');
  TDirectory.CreateDirectory(TPath.Combine(FProj, 'sub'));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FProj, 'P.dpr'), 'program P;'#10'uses U1 in ''sub\U1.pas'';'#10'begin'#10'end.'#10);
  FU1:= TPath.Combine(FProj, 'sub\U1.pas');
  TDLWorkDir.WriteAsciiCrlf(FU1, 'unit U1;'#10'interface'#10'procedure Foo;'#10'implementation'#10'procedure Foo; begin end;'#10'end.'#10);
  var Neutral: string:= TPath.Combine(FWork, 'neutral');
  TDirectory.CreateDirectory(Neutral);
  FGoodDb:= TPath.Combine(FWork, 'good.sqlite');
  var R0: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(FProj, 'P.dpr'), '--db', FGoodDb], Neutral);
  Assert.AreEqual(0, R0.ExitCode, 'fixture index: ' + R0.Both);

  // A: config db names a missing file
  var CfgDir: string:= TPath.Combine(FWork, 'cfgmissing');
  TDirectory.CreateDirectory(CfgDir);
  FCfgFile:= TPath.Combine(CfgDir, '.drag-lint.json');
  var Nope: string:= TPath.Combine(FWork, 'nope\x.sqlite');
  TDLWorkDir.WriteAsciiCrlf(FCfgFile, '{"db": "' + Nope.Replace('\', '\\') + '"}');
  FA:= TDLEngine.Run(['query', '--name', 'Foo'], CfgDir);
  FAErr:= FirstLineStarting(FA.Both, 'ERROR: query: --db');

  // B: control, command-line --db
  FB:= TDLEngine.Run(['query', '--name', 'Foo', '--db', Nope], Neutral);
  FBErr:= FirstLineStarting(FB.Both, 'ERROR: query: --db');

  // C: index --project from a folder whose defaults name the db
  var Cfg2: string:= TPath.Combine(FWork, 'cfgA');
  var ProjA: string:= TPath.Combine(Cfg2, 'p');
  TDirectory.CreateDirectory(TPath.Combine(ProjA, 'sub'));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Cfg2, '.drag-lint.json'), '{"db": "A.sqlite"}');
  TFile.Copy(TPath.Combine(FProj, 'P.dpr'), TPath.Combine(ProjA, 'P.dpr'));
  TFile.Copy(FU1, TPath.Combine(ProjA, 'sub\U1.pas'));
  { 2.2 ISOGUARD: a db a defaults file chose is written only by a DEPLOYED (or isolated) engine; the in-process engine is
    the tester exe, so this run is a spawned copy laid out like third_party\dll-win64. }
  var DepFx: TC4Fx:= TC4Fx.Create('t2c1deployed');
  try
    var RC: TDLProcResult:= TDLProcess.Run(TT4.PrivateEngine(DepFx, 'repo\third_party\dll-win64'), ['index', '--project', TPath.Combine(ProjA, 'P.dpr')], Cfg2);
    FC.ExitCode:= RC.ExitCode;
    FC.StdOut:= RC.StdOut;
    FC.StdErr:= RC.StdErr;
  finally
    DepFx.Free;
  end;
  FCDbLine:= FirstLineStarting(FC.Both, 'Database:');
  FCSrcLine:= '';
  for var L: string in FC.Both.Replace(#13, '').Split([#10]) do
    if L.Contains('"db" key of') and L.Contains(TPath.Combine(Cfg2, '.drag-lint.json')) then
    begin
      FCSrcLine:= L;
      Break;
    end;

  // D: control, same index with a command-line --db
  FD:= TDLEngine.Run(['index', '--project', TPath.Combine(FProj, 'P.dpr'), '--db', TPath.Combine(FWork, 'd.sqlite')], Cfg2);

  // E, F, G: broken defaults
  var Bad: string:= TPath.Combine(FWork, 'cfgbad');
  TDirectory.CreateDirectory(Bad);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Bad, '.drag-lint.json'), '{"docs": {"captureLooseComments": "yes"}}');
  var Before: TBytes:= TFile.ReadAllBytes(FU1);
  var RE: TDLProcResult:= TFX.Document(['document', '--unit', FU1, '--db', FGoodDb, '--apply'], Bad);
  FE:= RE.ExitCode;
  FEText:= RE.Both;
  var After: TBytes:= TFile.ReadAllBytes(FU1);
  FEUnchanged:= (Length(After) = Length(Before)) and CompareMem(@After[0], @Before[0], Length(Before));
  var RF: TDLRunResult:= TDLEngine.Run(['lint', FU1, '--db', FGoodDb, '--fix', '--apply'], Bad);
  FF:= RF.ExitCode;
  FFText:= RF.Both;
  var RG: TDLProcResult:= TFX.Document(['document', '--unit', FU1, '--db', FGoodDb], Bad);
  FG:= RG.ExitCode;
  FGText:= RG.Both;
end;

procedure TDLT2cConfigSourceNamedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cConfigSourceNamedTest.A1ExitTwo;
begin
  Assert.AreEqual(2, FA.ExitCode, 'A1 exit code');
end;

procedure TDLT2cConfigSourceNamedTest.A2ErrorNamesConfigFile;
begin
  Assert.IsTrue((FAErr <> '') and FAErr.Contains(FCfgFile), 'A2 the ERROR line names the config file: [' + FAErr + ']');
end;

procedure TDLT2cConfigSourceNamedTest.A3ErrorNamesDbKey;
begin
  Assert.IsTrue((FAErr <> '') and FAErr.Contains('"db" key'), 'A3 the ERROR line names the "db" key: [' + FAErr + ']');
end;

procedure TDLT2cConfigSourceNamedTest.B1ExitTwo;
begin
  Assert.AreEqual(2, FB.ExitCode, 'B1 exit code');
end;

procedure TDLT2cConfigSourceNamedTest.B2NamesNoDefaultsFile;
begin
  Assert.IsTrue((FBErr <> '') and not FBErr.Contains('.drag-lint.json'), 'B2 ERROR line present, names no defaults file: [' + FBErr + ']');
end;

procedure TDLT2cConfigSourceNamedTest.B3KeepsExplicitWording;
begin
  Assert.IsTrue(FB.Both.Contains('An explicit --db must be an existing index'), 'B3 keeps the explicit --db wording');
end;

procedure TDLT2cConfigSourceNamedTest.C1IndexUsesConfigDb;
begin
  Assert.AreEqual(0, FC.ExitCode, 'C1 exit code');
  Assert.IsTrue(TRegEx.IsMatch(FCDbLine, '^Database:\s+A\.sqlite\s*$'), 'C1 Database: line is A.sqlite: [' + FCDbLine + ']');
end;

procedure TDLT2cConfigSourceNamedTest.C2SourceLineNamesConfig;
begin
  Assert.AreNotEqual('', FCSrcLine, 'C2 a line names the defaults file as the source of the db');
end;

procedure TDLT2cConfigSourceNamedTest.D1ControlNoSourceLine;
begin
  Assert.AreEqual(0, FD.ExitCode, 'D1 exit code');
  Assert.IsFalse(FD.Both.Contains('"db" key of'), 'D1 no line names the defaults file as the db source');
end;

procedure TDLT2cConfigSourceNamedTest.E1DocumentApplyExitTwo;
begin
  Assert.AreEqual(2, FE, 'E1 exit code. Output: ' + FEText);
end;

procedure TDLT2cConfigSourceNamedTest.E2DocumentApplyRefuses;
begin
  Assert.IsTrue(FEText.Contains('document: refusing to write'), 'E2 refusing to write. Output: ' + FEText);
end;

procedure TDLT2cConfigSourceNamedTest.E3UnitUnchanged;
begin
  Assert.IsTrue(FEUnchanged, 'E3 unit unchanged');
end;

procedure TDLT2cConfigSourceNamedTest.F1LintFixApplyExitTwo;
begin
  Assert.AreEqual(2, FF, 'F1 exit code. Output: ' + FFText);
end;

procedure TDLT2cConfigSourceNamedTest.F2LintFixApplyRefuses;
begin
  Assert.IsTrue(FFText.Contains('lint: refusing to write'), 'F2 refusing to write. Output: ' + FFText);
end;

procedure TDLT2cConfigSourceNamedTest.G1DryRunNotRefused;
begin
  Assert.AreEqual(0, FG, 'G1 exit code. Output: ' + FGText);
  Assert.IsFalse(FGText.Contains('refusing to write'), 'G1 not refused');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cConfigSourceNamedTest);

end.
