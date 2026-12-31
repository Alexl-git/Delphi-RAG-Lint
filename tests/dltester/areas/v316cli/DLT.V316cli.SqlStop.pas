unit DLT.V316cli.SqlStop;

/// <summary>`drag-lint sql` stopped by its time cap says so where a script reads: exit code, stderr, and with --json also stdout.</summary>
/// <remarks>Category v316cli. Until 2.16 stdout stayed empty with --json, which reads as "no rows".</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A statement that is stopped, and one whose answer has no rows.</summary>
  [TestFixture]
  [Category('v316cli')]
  TDLTV316SqlStopTest = class
  strict private
    FWork: string;
    procedure CheckStopped(const pSql, pText: string);
  public
    /// <summary>Writes and indexes a program of one unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Stopped by the time cap: exit 2, "stopped after 1 s, no complete answer" and the flag that helps; --json: an object with error.</summary>
    /// <param name="pSql">A statement without end; ';' stands for ','.</param>
    [Test]
    [TestCase('between two steps', 'WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM c) SELECT count(*) FROM c')]
    [TestCase('inside one call', 'SELECT printf(''%.*c'';4000000;''a'') LIKE ''%''||printf(''%.*c'';20000;''a'')||''b''')]
    procedure Stopped_SaysNoCompleteAnswer(const pSql: string);
    /// <summary>Control: an answer without rows has rows and no error, exit 0.</summary>
    [Test] procedure NoRows_IsAnAnswer;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.V316cli.Sample,
  DLT.WorkDir;

const
  CAP = '1000';
  EXIT_STOPPED = 2;

procedure TDLTV316SqlStopTest.SetupFixture;
begin
  FWork:= TSmallProgram.Make('v316clisql');
end;

procedure TDLTV316SqlStopTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV316SqlStopTest.CheckStopped(const pSql, pText: string);
begin
  var Args: TArray<string>:= ['sql', '--db', TSmallProgram.INDEX, '--timeout-ms', CAP, '--query', pSql];
  var Run:= TDLProcess.Run(TDLPaths.EngineExe, Args, FWork);
  Assert.AreEqual(EXIT_STOPPED, Run.ExitCode, Run.Both);
  Assert.AreEqual('', Run.StdOut.Trim, 'text: the reason goes to stderr');
  Assert.Contains(Run.StdErr, pText);
  Run:= TDLProcess.Run(TDLPaths.EngineExe, Args + ['--json'], FWork);
  Assert.AreEqual(EXIT_STOPPED, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, pText);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, 'stdout is one JSON object: "' + Run.StdOut + '"');
    Assert.AreEqual('time-cap', Doc.GetValue<string>('error', ''), Run.StdOut);
    Assert.Contains(Doc.GetValue<string>('message', ''), pText);
    Assert.IsNull(Doc.FindValue('rows'), 'no rows: an empty list would read as an answer');
  finally
    Doc.Free;
  end;
end;

procedure TDLTV316SqlStopTest.Stopped_SaysNoCompleteAnswer(const pSql: string);
begin
  CheckStopped(pSql.Replace(';', ','), 'stopped after 1 s, no complete answer');
  CheckStopped(pSql.Replace(';', ','), '--timeout-ms');
end;

procedure TDLTV316SqlStopTest.NoRows_IsAnAnswer;
begin
  var Run:= TDLProcess.Run(TDLPaths.EngineExe, ['sql', '--db', TSmallProgram.INDEX, '--query', 'SELECT path FROM files WHERE 0', '--json'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, Run.StdOut);
    Assert.IsNotNull(Doc.FindValue('rows'), Run.StdOut);
    Assert.IsNull(Doc.FindValue('error'), Run.StdOut);
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316SqlStopTest);

end.
