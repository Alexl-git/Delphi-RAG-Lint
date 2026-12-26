unit DLT.V290Tails29.Layers;

/// <summary>2.9: layering-violation says when it cannot run. A layers file that is missing or not usable is a failed rule (stderr,
/// JSON row, exit code 2 without findings); so is a rule asked for by name without a file. A project without layers hears nothing.</summary>
/// <remarks>Category v290tails29. Every check runs for lint-all and lint-project.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>A project whose data unit uses its form unit, with and without a layers file.</summary>
  [TestFixture]
  [Category('v290tails29')]
  TDLV290TailsLayersTest = class
  private
    FFx: TC4Fx;
    FDb: string;
    function Run(const pVerb: string; const pMore: array of string): TDLProcResult;
    procedure IsFailedRule(const pVerb, pReason: string; const pMore: TArray<string>);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A usable file: the use is reported and nothing is skipped.</summary>
    /// <param name="pVerb">The verb.</param>
    [Test]
    [TestCase('lint-all', 'lint-all')]
    [TestCase('lint-project', 'lint-project')]
    procedure GoodFile_Reports(const pVerb: string);
    /// <summary>A named file that cannot be used is a failed rule.</summary>
    /// <param name="pVerb">The verb.</param>
    /// <param name="pFile">The file given with --layers.</param>
    /// <param name="pReason">A part of the sentence.</param>
    [Test]
    [TestCase('lint-all, missing', 'lint-all,nothing.json,does not exist')]
    [TestCase('lint-all, no JSON', 'lint-all,broken.json,is no JSON object')]
    [TestCase('lint-all, no layer', 'lint-all,empty.json,describes no layer')]
    [TestCase('lint-project, missing', 'lint-project,nothing.json,does not exist')]
    [TestCase('lint-project, no JSON', 'lint-project,broken.json,is no JSON object')]
    [TestCase('lint-project, no layer', 'lint-project,empty.json,describes no layer')]
    procedure BadFile_IsAFailedRule(const pVerb, pFile, pReason: string);
    /// <summary>Asked for by name and no file at all: also a failed rule.</summary>
    /// <param name="pVerb">The verb.</param>
    [Test]
    [TestCase('lint-all', 'lint-all')]
    [TestCase('lint-project', 'lint-project')]
    procedure NamedWithoutFile_IsAFailedRule(const pVerb: string);
    /// <summary>No layers in this project and nobody asked: not a word, in text and JSON.</summary>
    /// <param name="pVerb">The verb.</param>
    [Test]
    [TestCase('lint-all', 'lint-all')]
    [TestCase('lint-project', 'lint-project')]
    procedure NotConfigured_IsSilent(const pVerb: string);
    /// <summary>--enable asks by name too.</summary>
    /// <param name="pVerb">The verb.</param>
    [Test]
    [TestCase('lint-all', 'lint-all')]
    [TestCase('lint-project', 'lint-project')]
    procedure EnabledWithoutFile_IsNamed(const pVerb: string);
    /// <summary>Switched off, the rule says nothing, whatever the file is.</summary>
    /// <param name="pVerb">The verb.</param>
    [Test]
    [TestCase('lint-all', 'lint-all')]
    [TestCase('lint-project', 'lint-project')]
    procedure SwitchedOff_IsSilent(const pVerb: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T3s1.Common;

const
  RUN_MS = 180000;
  RULE   = 'layering-violation';
  SKIPPED = 'rule layering-violation: skipped for the project (ELayersFile: ';
  EXIT_FINDINGS   = 1;
  EXIT_INCOMPLETE = 2;

{ How often pPart stands in pText; C4Cnt takes a pattern. }
function Times(const pText, pPart: string): Integer;
begin
  Result:= C4Cnt(pText, TRegEx.Escape(pPart));
end;

procedure TDLV290TailsLayersTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290layers');
  FFx.Put('proj\OrderForm.pas', 'unit OrderForm;'#10#10'interface'#10#10'procedure ShowOrder;'#10#10'implementation'#10#10'procedure ShowOrder;'#10'begin'#10'  Beep;'#10'end;'#10#10'end.'#10);
  FFx.Put('proj\OrderStore.pas', 'unit OrderStore;'#10#10'interface'#10#10'procedure Save;'#10#10'implementation'#10#10'uses'#10'  OrderForm;'#10#10'procedure Save;'#10'begin'#10'  ShowOrder;'#10'end;'#10#10'end.'#10);
  FFx.Put('proj\App.dpr', 'program App;'#10#10'uses'#10'  OrderForm in ''OrderForm.pas'','#10'  OrderStore in ''OrderStore.pas'';'#10#10'begin'#10'  Save;'#10'end.'#10);
  FFx.Put('good.json', '{"layers":[{"name":"UI","match":["*Form"]},{"name":"Data","match":["*Store"]}],"allow":[{"from":"UI","to":["Data"]}]}');
  FFx.Put('broken.json', '{"layers":[');
  FFx.Put('empty.json', '{"layers":[{"name":"UI"}]}');
  FDb:= FFx.P('app.sqlite');
  Assert.AreEqual(0, FFx.IndexProject(FFx.P('proj\App.dpr'), FDb).Code, 'the project is indexed');
end;

procedure TDLV290TailsLayersTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV290TailsLayersTest.Run(const pVerb: string; const pMore: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= [pVerb, '--db', FDb, '--library-db', 'none'];
  for var More: string in pMore do Args:= Args + [More];
  Result:= TDLProcess.Run(TT3.Exe, Args, FFx.Work, RUN_MS);
end;

procedure TDLV290TailsLayersTest.GoodFile_Reports(const pVerb: string);
begin
  var Ran: TDLProcResult:= Run(pVerb, ['--layers', FFx.P('good.json'), '--rule', RULE, '--json']);
  Assert.AreEqual(1, Times(Ran.StdOut, 'OrderStore (layer Data) must not use OrderForm (layer UI)'), Ran.StdOut + Ran.StdErr);
  Assert.AreEqual(EXIT_FINDINGS, Ran.ExitCode);
  Assert.DoesNotContain(Ran.StdOut + Ran.StdErr, 'skipped');
end;

{ Text: one line on stderr. JSON: one row that names the rule. Alone: exit code 2. Beside other rules: they still report. }
procedure TDLV290TailsLayersTest.IsFailedRule(const pVerb, pReason: string; const pMore: TArray<string>);
begin
  var Ran: TDLProcResult:= Run(pVerb, pMore + ['--rule', RULE]);
  Assert.AreEqual(1, Times(Ran.StdOut + Ran.StdErr, SKIPPED), Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, pReason);
  Assert.AreEqual(EXIT_INCOMPLETE, Ran.ExitCode, 'no answer is no clean answer');
  Ran:= Run(pVerb, pMore + ['--rule', RULE, '--json']);
  Assert.AreEqual(1, Times(Ran.StdOut, '"rule-skipped-error"'), Ran.StdOut);
  Assert.Contains(Ran.StdOut, SKIPPED);
  Assert.AreEqual(EXIT_INCOMPLETE, Ran.ExitCode, 'the same with --json');
end;

procedure TDLV290TailsLayersTest.BadFile_IsAFailedRule(const pVerb, pFile, pReason: string);
begin
  IsFailedRule(pVerb, pReason, ['--layers', FFx.P(pFile)]);
  var Whole: TDLProcResult:= Run(pVerb, ['--layers', FFx.P(pFile)]);
  Assert.AreEqual(1, Times(Whole.StdOut + Whole.StdErr, SKIPPED), 'a run of every rule says it once: ' + Whole.StdErr);
end;

procedure TDLV290TailsLayersTest.NamedWithoutFile_IsAFailedRule(const pVerb: string);
begin
  IsFailedRule(pVerb, 'there is no layers file', []);
end;

procedure TDLV290TailsLayersTest.NotConfigured_IsSilent(const pVerb: string);
begin
  var Ran: TDLProcResult:= Run(pVerb, []);
  Assert.DoesNotContain(Ran.StdOut + Ran.StdErr, RULE);
  Ran:= Run(pVerb, ['--json']);
  Assert.DoesNotContain(Ran.StdOut + Ran.StdErr, RULE);
end;

procedure TDLV290TailsLayersTest.EnabledWithoutFile_IsNamed(const pVerb: string);
begin
  var Ran: TDLProcResult:= Run(pVerb, ['--enable', RULE]);
  Assert.AreEqual(1, Times(Ran.StdOut + Ran.StdErr, SKIPPED), Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdErr, 'there is no layers file');
end;

procedure TDLV290TailsLayersTest.SwitchedOff_IsSilent(const pVerb: string);
begin
  for var FileName: string in TArray<string>.Create('good.json', 'nothing.json') do
  begin
    var Ran: TDLProcResult:= Run(pVerb, ['--disable', RULE, '--layers', FFx.P(FileName)]);
    Assert.DoesNotContain(Ran.StdOut + Ran.StdErr, RULE, FileName);
  end;
  Assert.DoesNotContain(Run(pVerb, ['--disable', RULE]).StdOut, RULE, 'no file');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290TailsLayersTest);

end.