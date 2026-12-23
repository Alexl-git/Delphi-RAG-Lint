unit DLT.Doc2.MissingDoc;

/// <summary>The missing-doc rule flags exactly the undocumented public declaration when enabled by config, and nothing when it is off (its runtime default).</summary>
/// <remarks>Twin of tests\autodoc\run_missing_doc.ps1 (11 checks -> 11 tests). Category doc2.</remarks>

interface

uses
  DLT.Json,
  DUnitX.TestFramework;

type
  /// <summary>run_missing_doc.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2MissingDocTest = class
  strict private
    FWork: string;
    FEnabled: TDLFindings;
    FBare: TDLFindings;
    FLines: TArray<Integer>;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all emitted a JSON array.</summary>
    [Test] procedure EnabledEmitsJsonArray;
    /// <summary>Exactly one missing-doc finding.</summary>
    [Test] procedure ExactlyOneFinding;
    /// <summary>The finding is on miss.pas.</summary>
    [Test] procedure FindingOnMissPas;
    /// <summary>The flagged line is the Undocumented declaration line (14).</summary>
    [Test] procedure FlaggedUndocumentedLine;
    /// <summary>No missing-doc finding on the Documented line (12).</summary>
    [Test] procedure NoFindingOnDocumented;
    /// <summary>No missing-doc finding on the Stubbed declaration line (22).</summary>
    [Test] procedure NoFindingOnStubbed;
    /// <summary>No missing-doc finding on the TThing declaration line (26).</summary>
    [Test] procedure NoFindingOnClass;
    /// <summary>No missing-doc finding on the Helper declaration line (28).</summary>
    [Test] procedure NoFindingOnHelper;
    /// <summary>The exactly-one finding equals the Undocumented line.</summary>
    [Test] procedure OneFindingIsUndocumentedLine;
    /// <summary>BARE lint-all (no config) yields ZERO missing-doc findings (off by default at runtime).</summary>
    [Test] procedure BareLintAllZeroMissingDoc;
    /// <summary>BARE lint-all emitted a JSON array (did not error).</summary>
    [Test] procedure BareLintAllEmitsJsonArray;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir;

const
  LINE_UNDOCUMENTED = 14;
  LINE_DOCUMENTED = 12;
  LINE_STUBBED = 22;
  LINE_CLASS = 26;
  LINE_HELPER = 28;

function OfRule(const pF: TDLFindings; const pRule: string): TArray<TDLFinding>;
begin
  Result:= nil;
  for var F: TDLFinding in pF.Items do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

function HasLine(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

procedure TDLD2MissingDocTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2missingdoc', ['tests\autodoc\fixtures\docmiss\miss.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'docmiss.sqlite');
  var Cfg: string:= TPath.Combine(FWork, 'docmiss.config.json');
  TFile.WriteAllText(Cfg, '{ "enabled": ["missing-doc"] }', TEncoding.ASCII);
  TFX.Index(Src, Db, FWork);
  FEnabled:= TD2.FindingsOf(TDLEngine.Run(['lint-all', '--db', Db, '--config', Cfg, '--json'], FWork).StdOut);
  FBare:= TD2.FindingsOf(TDLEngine.Run(['lint-all', '--db', Db, '--json'], FWork).StdOut);
  FLines:= nil;
  for var F: TDLFinding in OfRule(FEnabled, 'missing-doc') do
    FLines:= FLines + [F.StartLine];
end;

procedure TDLD2MissingDocTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2MissingDocTest.EnabledEmitsJsonArray;
begin
  Assert.IsTrue(FEnabled.Parsed, 'no JSON array');
end;

procedure TDLD2MissingDocTest.ExactlyOneFinding;
begin
  Assert.IsTrue(Length(OfRule(FEnabled, 'missing-doc')) = 1, FEnabled.Summary);
end;

procedure TDLD2MissingDocTest.FindingOnMissPas;
begin
  Assert.IsTrue((Length(OfRule(FEnabled, 'missing-doc')) = 1) and OfRule(FEnabled, 'missing-doc')[0].FilePath.EndsWith('miss.pas'), FEnabled.Summary);
end;

procedure TDLD2MissingDocTest.FlaggedUndocumentedLine;
begin
  Assert.IsTrue(HasLine(FLines, LINE_UNDOCUMENTED), FEnabled.Summary);
end;

procedure TDLD2MissingDocTest.NoFindingOnDocumented;
begin
  Assert.IsTrue(HasLine(FLines, LINE_UNDOCUMENTED), 'control: the rule fires on the undocumented line, so the absence below is not a disabled rule');
  Assert.IsFalse(HasLine(FLines, LINE_DOCUMENTED), FEnabled.Summary);
end;

procedure TDLD2MissingDocTest.NoFindingOnStubbed;
begin
  Assert.IsTrue(HasLine(FLines, LINE_UNDOCUMENTED), 'control: the rule fires on the undocumented line, so the absence below is not a disabled rule');
  Assert.IsFalse(HasLine(FLines, LINE_STUBBED), FEnabled.Summary);
end;

procedure TDLD2MissingDocTest.NoFindingOnClass;
begin
  Assert.IsTrue(HasLine(FLines, LINE_UNDOCUMENTED), 'control: the rule fires on the undocumented line, so the absence below is not a disabled rule');
  Assert.IsFalse(HasLine(FLines, LINE_CLASS), FEnabled.Summary);
end;

procedure TDLD2MissingDocTest.NoFindingOnHelper;
begin
  Assert.IsTrue(HasLine(FLines, LINE_UNDOCUMENTED), 'control: the rule fires on the undocumented line, so the absence below is not a disabled rule');
  Assert.IsFalse(HasLine(FLines, LINE_HELPER), FEnabled.Summary);
end;

procedure TDLD2MissingDocTest.OneFindingIsUndocumentedLine;
begin
  Assert.IsTrue((Length(FLines) = 1) and (FLines[0] = LINE_UNDOCUMENTED), FEnabled.Summary);
end;

procedure TDLD2MissingDocTest.BareLintAllZeroMissingDoc;
begin
  Assert.IsTrue(Length(OfRule(FBare, 'missing-doc')) = 0, FBare.Summary);
end;

procedure TDLD2MissingDocTest.BareLintAllEmitsJsonArray;
begin
  Assert.IsTrue(FBare.Parsed, 'no JSON array');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2MissingDocTest);

end.
