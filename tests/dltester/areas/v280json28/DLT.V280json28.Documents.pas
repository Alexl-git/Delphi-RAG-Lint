unit DLT.V280json28.Documents;

/// <summary>2.8 JSONFIX28: three answers the one-document rule got wrong. doc-drift lists its findings as objects in
/// one document; an answer that went to --output leaves stdout empty; repo field-usage without its index is a setup
/// error (exit 2, empty stdout) as docs\wiki\exit-codes.md says.</summary>
/// <remarks>Category v280json28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v280json28')]
  TDLV280json28DocumentsTest = class
  strict private
    FW: TD4Fx;
  public
    /// <summary>One method whose comment names two parameters it does not have, indexed.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Two findings: one drag-lint/doc-drift/1 document, each finding an object.</summary>
    [Test]
    procedure DocDriftFindingsAreObjects;
    /// <summary>No finding: the same document with an empty list.</summary>
    [Test]
    procedure DocDriftCleanIsAnEmptyList;
    /// <summary>lint-all with --output: the file holds the document, stdout holds nothing.</summary>
    [Test]
    procedure OutputFileLeavesStdoutEmpty;
    /// <summary>repo field-usage without an index: exit 2, stdout empty, the reason on stderr.</summary>
    [Test]
    procedure FieldUsageWithoutIndexIsASetupError;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir;

const
  EXIT_SETUP     = 2;
  WRONG_COUNT    = 2;
  SCHEMA_DRIFT   = 'drag-lint/doc-drift/1';

procedure TDLV280json28DocumentsTest.SetupFixture;
begin
  FW:= TD4.NewFx('js28doc');
  TD4.Put(FW, 'P.dpr', ['program P;', 'uses', '  uD in ''uD.pas'';', 'begin', 'end.']);
  TD4.Put(FW, 'uD.pas', [
    'unit uD;',
    'interface',
    'type',
    '  TThing = class',
    '  public',
    '    /// <summary>Does it.</summary>',
    '    /// <param name="pOne">Gone.</param>',
    '    /// <param name="pTwo">Gone too.</param>',
    '    procedure Run;',
    '    /// <summary>Does nothing.</summary>',
    '    procedure Clean;',
    '  end;',
    'implementation',
    'procedure TThing.Run;',
    'begin',
    'end;',
    'procedure TThing.Clean;',
    'begin',
    'end;',
    'end.']);
  TDLEngine.Run(['index', FW.Dir, '--db', FW.Db], FW.Dir);
end;

procedure TDLV280json28DocumentsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV280json28DocumentsTest.DocDriftFindingsAreObjects;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['doc-drift', '--qname', 'uD.TThing.Run', '--db', FW.Db, '--json'], FW.Dir);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut.Trim, False, False);
  try
    Assert.IsTrue(Doc is TJSONObject, 'not a document: ' + Run.StdOut);
    Assert.AreEqual(SCHEMA_DRIFT, TJSONObject(Doc).GetValue<string>('schema', ''), Run.StdOut);
    var Findings: TJSONArray:= TJSONObject(Doc).GetValue('findings') as TJSONArray;
    Assert.IsTrue((Findings <> nil) and (Findings.Count >= WRONG_COUNT), Run.StdOut);
    for var Item: TJSONValue in Findings do
    begin
      Assert.IsTrue(Item is TJSONObject, 'a finding is not an object: ' + Run.StdOut);
      Assert.IsTrue(TJSONObject(Item).GetValue<string>('kind', '') <> '', Run.StdOut);
    end;
  finally
    Doc.Free;
  end;
end;

procedure TDLV280json28DocumentsTest.DocDriftCleanIsAnEmptyList;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['doc-drift', '--qname', 'uD.TThing.Clean', '--db', FW.Db, '--json'], FW.Dir);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut.Trim, False, False);
  try
    Assert.IsTrue(Doc is TJSONObject, 'not a document: ' + Run.StdOut);
    Assert.AreEqual(SCHEMA_DRIFT, TJSONObject(Doc).GetValue<string>('schema', ''), Run.StdOut);
    Assert.AreEqual(0, (TJSONObject(Doc).GetValue('findings') as TJSONArray).Count, Run.StdOut);
  finally
    Doc.Free;
  end;
end;

procedure TDLV280json28DocumentsTest.OutputFileLeavesStdoutEmpty;
begin
  for var Format: string in ['--json', '--format json'] do
  begin
    var Target: string:= TPath.Combine(FW.Work, 'out' + Format.Length.ToString + '.json');
    var Args: TArray<string>:= ['lint-all', '--db', FW.Db, '--output', Target];
    Args:= Args + Format.Split([' ']);
    var Run: TDLRunResult:= TDLEngine.Run(Args, FW.Dir);
    Assert.IsTrue(TFile.Exists(Target), Format + ': no file: ' + Run.StdOut + Run.StdErr);
    Assert.AreEqual('', Run.StdOut.Trim, Format);
  end;
end;

procedure TDLV280json28DocumentsTest.FieldUsageWithoutIndexIsASetupError;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['repo', 'field-usage', '--fields', 'ID', '--db',
    TPath.Combine(FW.Work, 'missing.sqlite'), '--json'], FW.Dir);
  Assert.AreEqual(EXIT_SETUP, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.AreEqual('', Run.StdOut.Trim);
  Assert.IsTrue(Run.StdErr.Contains('no project index'), Run.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280json28DocumentsTest);

end.
