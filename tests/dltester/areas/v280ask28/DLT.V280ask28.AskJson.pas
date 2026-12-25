unit DLT.V280ask28.AskJson;

/// <summary>`ask --json`: one JSON document on success and on nothing found, usage errors on stderr only.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v280ask28')]
  TDLV280ask28AskJsonTest = class
  strict private
    FW: TD4Fx;
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
    [Test]
    procedure SuccessIsOneDocument;
    [Test]
    procedure NothingFoundIsOneDocument;
    [Test]
    procedure UsageErrorKeepsStdoutEmpty;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir,
  DLT.V280ask28.Fixture;

procedure TDLV280ask28AskJsonTest.SetupFixture;
begin
  FW:= NewAskFixture('ask28j');
end;

procedure TDLV280ask28AskJsonTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV280ask28AskJsonTest.SuccessIsOneDocument;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['ask', 'who-calls', '--target', 'uA.TAlpha.Leaf', '--db', FW.Db,
    '--out-root', TPath.Combine(FW.Work, 'out'), '--json'], FW.Dir);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut.Trim, False, False);
  try
    Assert.IsTrue(Doc is TJSONObject, 'not one object: ' + Run.StdOut);
    Assert.AreEqual('drag-lint/ask/1', TJSONObject(Doc).GetValue<string>('schema', ''));
    Assert.IsTrue(TJSONObject(Doc).GetValue<Boolean>('found', False));
    Assert.IsTrue((TJSONObject(Doc).GetValue('answer') as TJSONArray).Count > 0, 'no answer lines');
  finally
    Doc.Free;
  end;
end;

procedure TDLV280ask28AskJsonTest.NothingFoundIsOneDocument;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['ask', 'who-calls', '--target', 'uA.TAlpha.Zzq', '--db', FW.Db,
    '--out-root', TPath.Combine(FW.Work, 'out'), '--json'], FW.Dir);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut.Trim, False, False);
  try
    Assert.IsTrue(Doc is TJSONObject, 'not one object: ' + Run.StdOut);
    Assert.IsFalse(TJSONObject(Doc).GetValue<Boolean>('found', True));
    Assert.Contains(TJSONObject(Doc).GetValue<string>('message', ''), 'symbol not found');
  finally
    Doc.Free;
  end;
end;

procedure TDLV280ask28AskJsonTest.UsageErrorKeepsStdoutEmpty;
begin
  var Run: TDLRunResult:= TDLEngine.Run(['ask', 'who-calls', '--db', FW.Db, '--json'], FW.Dir);
  Assert.AreEqual(2, Run.ExitCode, Run.Both);
  Assert.AreEqual('', Run.StdOut.Trim);
  Assert.Contains(Run.StdErr, '--target');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280ask28AskJsonTest);

end.
