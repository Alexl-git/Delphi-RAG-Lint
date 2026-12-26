unit DLT.V290w36.Answers;

/// <summary>2.9 W3-6: the MCP tools find_deadcode and metrics; an MCP answer that is one object keeps its size limit;
/// uses-report --json without --output prints the rows; ask --out-root takes a relative folder.</summary>
/// <remarks>Category v290w36.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v290w36')]
  TDLV290w36AnswersTest = class
  strict private
    FW: TD4Fx;
    function Ask(const pTool, pArgs: string; out pNote: string): string;
  public
    /// <summary>A folder with one unit of many routines and one that uses it.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>find_deadcode answers the document of the verb.</summary>
    [Test]
    procedure DeadcodeTool;
    /// <summary>metrics level=unit answers whole: short, no note about left-out entries.</summary>
    [Test]
    procedure MetricsToolShort;
    /// <summary>metrics of every routine is over the limit: the text is short, still one document with every member, and the note counts.</summary>
    [Test]
    procedure MetricsToolIsCut;
    /// <summary>The rows are in the document; every row has the six members of the CSV.</summary>
    [Test]
    procedure UsesReportRows;
    /// <summary>With --output the document is as before: no rows, and the file is there.</summary>
    [Test]
    procedure UsesReportWithOutputIsAsBefore;
    /// <summary>Neither --output nor --json: exit 2, as before.</summary>
    [Test]
    procedure UsesReportNeedsOneOfTheTwo;
    /// <summary>ask writes its bundle below a relative --out-root.</summary>
    [Test]
    procedure AskIntoRelativeFolder;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.WorkDir;

const
  ROUTINES     = 500;
  ANSWER_LIMIT = 100000;
  SERVE_MS     = 240000;
  EXIT_USAGE   = 2;

procedure TDLV290w36AnswersTest.SetupFixture;
begin
  FW:= TD4.NewFx('w36ans');
  var Src: TStringList:= TStringList.Create;
  try
    Src.AddStrings(['unit uMany;', 'interface']);
    for var I: Integer:= 1 to ROUTINES do Src.Add(Format('procedure ARoutineWithALongEnoughName%d;', [I]));
    Src.Add('implementation');
    for var I: Integer:= 1 to ROUTINES do Src.AddStrings([Format('procedure ARoutineWithALongEnoughName%d;', [I]), 'begin', 'end;']);
    Src.Add('end.');
    TD4.Put(FW, 'uMany.pas', Src.ToStringArray);
  finally
    Src.Free;
  end;
  TD4.Put(FW, 'uOne.pas', ['unit uOne;', 'interface', 'uses uMany;', 'procedure Go;', 'implementation', 'procedure Go;', 'begin',
    '  ARoutineWithALongEnoughName1;', 'end;', 'end.']);
  TD4.Reindex(FW);
end;

procedure TDLV290w36AnswersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

function TDLV290w36AnswersTest.Ask(const pTool, pArgs: string; out pNote: string): string;
begin
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TS2.Exe, FW.Work, FW.Db, [
    '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    Format('{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"%s","arguments":%s}}', [pTool, pArgs])], [], SERVE_MS);
  pNote:= '';
  Result:= '';
  var Res: TJSONValue:= R.ResultOf(1);
  Assert.IsTrue(Res is TJSONObject, pTool + ' gave no result');
  var Content: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content');
  Result:= Content.Items[0].GetValue<string>('text', '');
  if Content.Count > 1 then pNote:= Content.Items[1].GetValue<string>('text', '');
end;

procedure TDLV290w36AnswersTest.DeadcodeTool;
begin
  var Note: string;
  var Text: string:= Ask('find_deadcode', '{}', Note);
  Assert.Contains(Text, 'drag-lint/find-deadcode/1');
  Assert.Contains(Text, 'ARoutineWithALongEnoughName2');
end;

procedure TDLV290w36AnswersTest.MetricsToolShort;
begin
  var Note: string;
  var Text: string:= Ask('metrics', '{"level":"unit"}', Note);
  Assert.Contains(Text, 'uMany');
  Assert.DoesNotContain(Note, 'shortened');
end;

procedure TDLV290w36AnswersTest.MetricsToolIsCut;
begin
  var Note: string;
  var Text: string:= Ask('metrics', '{"level":"all"}', Note);
  Assert.IsTrue(Text.Length <= ANSWER_LIMIT, Text.Length.ToString);
  Assert.Contains(Note, 'answer shortened');
  Assert.Contains(Note, Format(' of %d', [ROUTINES + 1]));
  var Whole: TDLRunResult:= TDLEngine.Run(['metrics', '--level', 'all', '--db', FW.Db, '--json'], FW.Dir);
  var Full: TJSONValue:= TJSONObject.ParseJSONValue(Whole.StdOut.Trim);
  var Short: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    Assert.IsTrue((Full is TJSONObject) and (Short is TJSONObject), 'not a document');
    Assert.AreEqual(TJSONObject(Full).Count, TJSONObject(Short).Count);
    Assert.IsTrue(Whole.StdOut.Length > ANSWER_LIMIT, 'the fixture is too small to test the limit');
  finally
    Full.Free;
    Short.Free;
  end;
end;

procedure TDLV290w36AnswersTest.UsesReportRows;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['uses-report', '--db', FW.Db, '--json'], FW.Dir);
  Assert.AreEqual(0, Run.ExitCode, Run.StdErr);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut.Trim);
  try
    Assert.IsTrue(Doc is TJSONObject, 'not one document: ' + Run.StdOut);
    var Rows: TJSONArray:= TJSONObject(Doc).GetValue<TJSONArray>('rows', nil);
    Assert.IsTrue((Rows <> nil) and (Rows.Count = 1), Run.StdOut);
    Assert.AreEqual('{"source_unit":"uOne","used_unit":"uMany","depth":1,"first_section":"interface","via_chain":"","external":false}', Rows.Items[0].ToJSON);
    Assert.IsNull(TJSONObject(Doc).GetValue('output'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV290w36AnswersTest.UsesReportWithOutputIsAsBefore;
begin
  var Csv: string:= TPath.Combine(FW.Work, 'u.csv');
  var Run: TDLRunResult:= TDLEngine.Run(['uses-report', '--db', FW.Db, '--json', '--output', Csv], FW.Dir);
  Assert.AreEqual(0, Run.ExitCode, Run.StdErr);
  Assert.IsTrue(TFile.Exists(Csv));
  Assert.Contains(Run.StdOut, '"rows_written"');
  Assert.DoesNotContain(Run.StdOut, '"rows"');
end;

procedure TDLV290w36AnswersTest.UsesReportNeedsOneOfTheTwo;
begin
  Assert.AreEqual(EXIT_USAGE, TDLEngine.Run(['uses-report', '--db', FW.Db], FW.Dir).ExitCode);
end;

procedure TDLV290w36AnswersTest.AskIntoRelativeFolder;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['ask', 'who-calls', '--target', 'uMany.ARoutineWithALongEnoughName1', '--db', FW.Db, '--plain', '--out-root', 'relout'], FW.Dir);
  Assert.DoesNotContain(Run.StdOut + Run.StdErr, 'EInOutError');
  Assert.AreEqual(0, Run.ExitCode, Run.StdOut + Run.StdErr);
  Assert.IsTrue(TDirectory.Exists(TPath.Combine(FW.Dir, 'relout')), 'no relout folder');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290w36AnswersTest);

end.
