unit DLT.Doc2.P3Store19;

/// <summary>Auto-Document phase 3 task 10: schema v19 adds four symbol_facts columns, and doc-facts-selftest round-trips them.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_store19.ps1 (15 checks -> 15 tests). Category doc2. The runner reads PRAGMA table_info; the sql verb refuses PRAGMA, so the twin reads the CREATE TABLE text from sqlite_master (same column name + TEXT type claim).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_store19.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P3Store19Test = class
  strict private
    FWork: string;
    FOut: string;
    FRc: Integer;
    FIdxRc: Integer;
    FDdl: string;
    FVer: Integer;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>mutates_params column exists.</summary>
    [Test] procedure MutatesParamsColumnExists;
    /// <summary>mutates_params is TEXT.</summary>
    [Test] procedure MutatesParamsIsText;
    /// <summary>ui_affinity column exists.</summary>
    [Test] procedure UiAffinityColumnExists;
    /// <summary>ui_affinity is TEXT.</summary>
    [Test] procedure UiAffinityIsText;
    /// <summary>touches column exists.</summary>
    [Test] procedure TouchesColumnExists;
    /// <summary>touches is TEXT.</summary>
    [Test] procedure TouchesIsText;
    /// <summary>wiring column exists.</summary>
    [Test] procedure WiringColumnExists;
    /// <summary>wiring is TEXT.</summary>
    [Test] procedure WiringIsText;
    /// <summary>schema_version is at least 19.</summary>
    [Test] procedure SchemaVersionAtLeast19;
    /// <summary>doc-facts-selftest exits 0.</summary>
    [Test] procedure SelftestExitsZero;
    /// <summary>MUT= line present (MutatesParams).</summary>
    [Test] procedure MutLinePresent;
    /// <summary>UIA= line present (UiAffinity).</summary>
    [Test] procedure UiaLinePresent;
    /// <summary>TCH= line present (Touches).</summary>
    [Test] procedure TchLinePresent;
    /// <summary>WIR= line present (Wiring).</summary>
    [Test] procedure WirLinePresent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir;

const
  SCHEMA_V19 = 19;

procedure TDLD2P3Store19Test.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2store19', ['tests\autodoc\fixtures\docp3\store19.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'docp3store19.sqlite');
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FDdl:= TFX.Sql(Db, FWork, 'SELECT sql FROM sqlite_master WHERE name = ''symbol_facts''').Cell(0, 'sql');
  FVer:= StrToIntDef(TFX.Sql(Db, FWork, 'SELECT value FROM schema_meta WHERE key = ''schema_version''').Cell(0, 'value'), 0);
  var R: TDLRunResult:= TDLEngine.Run(['doc-facts-selftest', '--db', Db], FWork);
  FOut:= R.StdOut;
  FRc:= R.ExitCode;
end;

procedure TDLD2P3Store19Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P3Store19Test.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P3Store19Test.MutatesParamsColumnExists;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDdl, '\bmutates_params\b'), FDdl);
end;

procedure TDLD2P3Store19Test.MutatesParamsIsText;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDdl, '\bmutates_params"?\s+TEXT\b'), FDdl);
end;

procedure TDLD2P3Store19Test.UiAffinityColumnExists;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDdl, '\bui_affinity\b'), FDdl);
end;

procedure TDLD2P3Store19Test.UiAffinityIsText;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDdl, '\bui_affinity"?\s+TEXT\b'), FDdl);
end;

procedure TDLD2P3Store19Test.TouchesColumnExists;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDdl, '\btouches\b'), FDdl);
end;

procedure TDLD2P3Store19Test.TouchesIsText;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDdl, '\btouches"?\s+TEXT\b'), FDdl);
end;

procedure TDLD2P3Store19Test.WiringColumnExists;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDdl, '\bwiring\b'), FDdl);
end;

procedure TDLD2P3Store19Test.WiringIsText;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDdl, '\bwiring"?\s+TEXT\b'), FDdl);
end;

procedure TDLD2P3Store19Test.SchemaVersionAtLeast19;
begin
  Assert.IsTrue(FVer >= SCHEMA_V19, 'schema_version ' + IntToStr(FVer));
end;

procedure TDLD2P3Store19Test.SelftestExitsZero;
begin
  Assert.AreEqual(0, FRc, 'exit code');
end;

procedure TDLD2P3Store19Test.MutLinePresent;
begin
  Assert.IsTrue(FOut.Contains('MUT='), FOut);
end;

procedure TDLD2P3Store19Test.UiaLinePresent;
begin
  Assert.IsTrue(FOut.Contains('UIA='), FOut);
end;

procedure TDLD2P3Store19Test.TchLinePresent;
begin
  Assert.IsTrue(FOut.Contains('TCH='), FOut);
end;

procedure TDLD2P3Store19Test.WirLinePresent;
begin
  Assert.IsTrue(FOut.Contains('WIR='), FOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P3Store19Test);

end.
