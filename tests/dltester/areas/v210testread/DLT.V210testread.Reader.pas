unit DLT.V210testread.Reader;

/// <summary>DRagLint.Report.TestResults: three formats into one model, refusal by name, privacy.</summary>
/// <remarks>Fixtures in tests\fixtures\v210testread. Category v210testread.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Report.TestResults;

type
  /// <summary>Reader tests.</summary>
  [TestFixture]
  [Category('v210testread')]
  TDLV210TestReadTest = class
  strict private
    function Load(const pName: string; out pImport: TTestImport): Boolean;
    class function Everything(const pImport: TTestImport): string; static;
  public
    /// <summary>NUnit 2: 5 cases, one failed with message and at most 5 stack lines, one ignored with its reason.</summary>
    [Test] procedure NUnit2FailedAndIgnored;
    /// <summary>NUnit 2: Sum(1,2) and Sum(3,4) are two rows of the method Sum with their own case text.</summary>
    [Test] procedure NUnit2DataDrivenStaysSeparate;
    /// <summary>NUnit 2: namespace, fixture and method are split from the fixture suite name.</summary>
    [Test] procedure NUnit2NamesSplit;
    /// <summary>NUnit 3: passed, failed and ignored, names from classname + methodname.</summary>
    [Test] procedure NUnit3Reads;
    /// <summary>JUnit: failure, error and skipped map to failed, error and ignored; names from classname.</summary>
    [Test] procedure JUnitReads;
    /// <summary>An unknown root element is refused and named; positive control: the three known roots are accepted.</summary>
    [Test] procedure UnknownRootIsRefusedByName;
    /// <summary>Malformed XML is refused with a reason, not raised.</summary>
    [Test] procedure MalformedIsRefused;
    /// <summary>Machine name, user name, domain and working folder of all three inputs never reach the model.</summary>
    [Test] procedure PrivateFieldsNeverReachTheModel;
  end;

implementation

uses
  System.SysUtils, System.IOUtils,
  DLT.Paths;

function TDLV210TestReadTest.Load(const pName: string; out pImport: TTestImport): Boolean;
begin
  var Err: string;
  var Text:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\v210testread\' + pName));
  Result:= ParseTestResults(Text, pImport, Err);
  Assert.AreEqual('', Err, pName);
end;

class function TDLV210TestReadTest.Everything(const pImport: TTestImport): string;
begin
  Result:= '';
  for var C in pImport.Cases do
  begin
    Result:= Result + '|' + C.SuitePath + '|' + C.Namespace + '|' + C.Fixture + '|' + C.Method + '|' + C.CaseName
      + '|' + C.Message;
    for var S in C.StackLines do
      Result:= Result + '|' + S;
  end;
end;

procedure TDLV210TestReadTest.NUnit2FailedAndIgnored;
begin
  var Imp: TTestImport;
  Assert.IsTrue(Load('nunit2.xml', Imp));
  Assert.IsTrue(tfNUnit2 = Imp.Format);
  Assert.IsTrue(5 = Length(Imp.Cases));
  Assert.IsTrue(toPassed = Imp.Cases[0].Outcome);
  Assert.IsTrue(toFailed = Imp.Cases[1].Outcome);
  Assert.AreEqual('Expected 1 but was 2 & more', Imp.Cases[1].Message);
  Assert.IsTrue(MAX_STACK_LINES = Length(Imp.Cases[1].StackLines));
  Assert.AreEqual('DLT.Calc.pas:42 DLT.TCalcTests.DivideByZero', Imp.Cases[1].StackLines[0]);
  Assert.AreEqual(0.02, Imp.Cases[1].Seconds, 0.0001);
  Assert.IsTrue(toIgnored = Imp.Cases[2].Outcome);
  Assert.AreEqual('not yet written', Imp.Cases[2].Message);
end;

procedure TDLV210TestReadTest.NUnit2DataDrivenStaysSeparate;
begin
  var Imp: TTestImport;
  Assert.IsTrue(Load('nunit2.xml', Imp));
  Assert.AreEqual('Sum', Imp.Cases[3].Method);
  Assert.AreEqual('Sum', Imp.Cases[4].Method);
  Assert.AreEqual('(1,2)', Imp.Cases[3].CaseName);
  Assert.AreEqual('(3,4)', Imp.Cases[4].CaseName);
  Assert.AreEqual('', Imp.Cases[0].CaseName);
end;

procedure TDLV210TestReadTest.NUnit2NamesSplit;
begin
  var Imp: TTestImport;
  Assert.IsTrue(Load('nunit2.xml', Imp));
  Assert.AreEqual('DLT', Imp.Cases[0].Namespace);
  Assert.AreEqual('TCalcTests', Imp.Cases[0].Fixture);
  Assert.AreEqual('AddWorks', Imp.Cases[0].Method);
  Assert.AreEqual('DLTester1.exe/DLT', Imp.Cases[0].SuitePath);
end;

procedure TDLV210TestReadTest.NUnit3Reads;
begin
  var Imp: TTestImport;
  Assert.IsTrue(Load('nunit3.xml', Imp));
  Assert.IsTrue(tfNUnit3 = Imp.Format);
  Assert.IsTrue(3 = Length(Imp.Cases));
  Assert.AreEqual('Calc.Tests', Imp.Cases[0].Namespace);
  Assert.AreEqual('TCalcTests', Imp.Cases[0].Fixture);
  Assert.AreEqual('AddWorks', Imp.Cases[0].Method);
  Assert.IsTrue(toPassed = Imp.Cases[0].Outcome);
  Assert.IsTrue(toFailed = Imp.Cases[1].Outcome);
  Assert.AreEqual('boom', Imp.Cases[1].Message);
  Assert.IsTrue(toIgnored = Imp.Cases[2].Outcome);
  Assert.AreEqual('todo', Imp.Cases[2].Message);
end;

procedure TDLV210TestReadTest.JUnitReads;
begin
  var Imp: TTestImport;
  Assert.IsTrue(Load('junit.xml', Imp));
  Assert.IsTrue(tfJUnit = Imp.Format);
  Assert.IsTrue(4 = Length(Imp.Cases));
  Assert.AreEqual('Calc.Tests', Imp.Cases[0].Namespace);
  Assert.IsTrue(toFailed = Imp.Cases[1].Outcome);
  Assert.AreEqual('boom', Imp.Cases[1].Message);
  Assert.AreEqual('Calc.pas:9 Fails', Imp.Cases[1].StackLines[0]);
  Assert.IsTrue(toError = Imp.Cases[2].Outcome);
  Assert.IsTrue(toIgnored = Imp.Cases[3].Outcome);
end;

procedure TDLV210TestReadTest.UnknownRootIsRefusedByName;
begin
  var Imp: TTestImport;
  var Err: string;
  Assert.IsFalse(ParseTestResults(TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\v210testread\unknown-root.xml')), Imp, Err));
  Assert.Contains(Err, '<report>');
  Assert.IsTrue(0 = Length(Imp.Cases));
  { positive control: the refusal is about the root, not about every input }
  Assert.IsTrue(Load('nunit2.xml', Imp));
  Assert.IsTrue(Load('nunit3.xml', Imp));
  Assert.IsTrue(Load('junit.xml', Imp));
end;

procedure TDLV210TestReadTest.MalformedIsRefused;
begin
  var Imp: TTestImport;
  var Err: string;
  Assert.IsFalse(ParseTestResults('<test-results><test-suite></test-results>', Imp, Err));
  Assert.Contains(Err, 'not readable XML');
  Assert.IsFalse(ParseTestResults('', Imp, Err));
end;

procedure TDLV210TestReadTest.PrivateFieldsNeverReachTheModel;
begin
  for var Name in ['nunit2.xml', 'nunit3.xml', 'junit.xml'] do
  begin
    var Imp: TTestImport;
    Assert.IsTrue(Load(Name, Imp));
    var All:= Everything(Imp);
    { positive control: the model is not empty, so a missing string means something }
    Assert.IsTrue(Length(Imp.Cases) > 0, Name);
    Assert.IsFalse(All.Contains('SECRETHOST'), Name);
    Assert.IsFalse(All.Contains('SECRETDOM'), Name);
    Assert.IsFalse(All.Contains('SECRETUSER'), Name);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210TestReadTest);

end.
