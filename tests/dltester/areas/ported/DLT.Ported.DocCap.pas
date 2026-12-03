unit DLT.Ported.DocCap;

/// <summary>`document` Called-from DISPLAY CAP + distinct-caller dedupe: a target with 16
/// distinct callers shows 5 (docs.max_callers default) and "(+11 more)".</summary>
/// <remarks>Twin of tests\autodoc\run_doc_cap.ps1 (7 checks -> 7 tests, same expectations).
/// Route W: index, document and document --json run in-process on a scratch copy of
/// tests\autodoc\fixtures\cap. Category ported.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_cap.ps1 twin.</summary>
  [TestFixture]
  [Category('ported')]
  TDLDocCapTest = class
  strict private
    FWork: string;
    FLine: string;
    FJson: string;
  public
    /// <summary>Copies the fixture, indexes it and runs the two document previews once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>preview: a "Called from:" line is present.</summary>
    [Test] procedure CalledFromLinePresent;
    /// <summary>cap: line ends with "(+11 more)".</summary>
    [Test] procedure EndsWithPlus11More;
    /// <summary>cap: exactly 5 named callers shown.</summary>
    [Test] procedure ExactlyFiveCallersShown;
    /// <summary>cap: Caller01 shown (first).</summary>
    [Test] procedure Caller01Shown;
    /// <summary>cap: Caller05 shown (last kept).</summary>
    [Test] procedure Caller05Shown;
    /// <summary>cap: Caller06 NOT shown (past cap).</summary>
    [Test] procedure Caller06NotShown;
    /// <summary>json: action = created.</summary>
    [Test] procedure JsonActionCreated;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  SHOWN_CALLERS = 5;

procedure TDLDocCapTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('doccap');
  var Fix: string:= TDLPaths.Repo('tests\autodoc\fixtures\cap');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.CopyInto(TPath.Combine(Fix, 'cap_target.pas'), Src);
  TDLWorkDir.CopyInto(TPath.Combine(Fix, 'cap_callers.pas'), Src);
  var Db: string:= TPath.Combine(FWork, 'cap.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db], FWork);
  var Preview: TDLRunResult:= TDLEngine.Run(['document', '--qname', 'cap_target.Target', '--db', Db], FWork);
  FLine:= '';
  for var L: string in TRegEx.Replace(Preview.StdOut, '</?para>', '').Replace(#13#10, #10).Split([#10]) do
    if L.Contains('Called from:') then
    begin
      FLine:= L;
      Break;
    end;
  FJson:= TDLEngine.Run(['document', '--qname', 'cap_target.Target', '--db', Db, '--json'], FWork).StdOut;
end;

procedure TDLDocCapTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDocCapTest.CalledFromLinePresent;
begin
  Assert.IsTrue(FLine <> '', 'no "Called from:" line in the preview');
end;

procedure TDLDocCapTest.EndsWithPlus11More;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, '\(\+11 more\)\s*$'), 'line: ' + FLine);
end;

procedure TDLDocCapTest.ExactlyFiveCallersShown;
begin
  Assert.AreEqual(SHOWN_CALLERS, TRegEx.Matches(FLine, 'cap_callers\.Caller\d{2}').Count, 'line: ' + FLine);
end;

procedure TDLDocCapTest.Caller01Shown;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, 'cap_callers\.Caller01\b'), 'line: ' + FLine);
end;

procedure TDLDocCapTest.Caller05Shown;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLine, 'cap_callers\.Caller05\b'), 'line: ' + FLine);
end;

procedure TDLDocCapTest.Caller06NotShown;
begin
  Assert.IsTrue(FLine <> '', 'positive control: the line exists');
  Assert.IsFalse(TRegEx.IsMatch(FLine, 'cap_callers\.Caller06\b'), 'line: ' + FLine);
end;

procedure TDLDocCapTest.JsonActionCreated;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(FJson.Trim);
  try
    Assert.IsTrue(Root is TJSONObject, 'document --json is an object: ' + FJson);
    Assert.AreEqual('created', TJSONObject(Root).GetValue<string>('action', ''), 'action');
  finally
    Root.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDocCapTest);

end.
