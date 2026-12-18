unit DLT.V171small.DocParamLine;

/// <summary>doc-param-not-in-signature anchors on the stale `<param>` tag's own line, not on the `<summary>` line
/// that opens the doc block (ORM3 BASICSF.pas ~1386 vs ~1392).</summary>
/// <remarks>Fixture tests\lint\docparamline\uDocParamLine.pas: TWorker.Run documents AGone, which the signature does
/// not have, three lines below its summary; TWorker.Stop documents a real parameter (negative control). Category
/// v171small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The line of a doc-param-not-in-signature finding.</summary>
  [TestFixture]
  [Category('v171small')]
  TDLV171DocParamLineTest = class
  strict private
    FDir: string;
    FJson: string;
    FErr: string;
    FLines: TArray<string>;
    function FindingLines: TArray<Integer>;
  public
    /// <summary>Indexes and lints a scratch copy of the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The finding sits on the `<param name="AGone">` line.</summary>
    [Test] procedure AnchorsOnTheStaleParamLine;
    /// <summary>Exactly one finding: the real parameter of Stop is not reported (negative control).</summary>
    [Test] procedure OnlyTheStaleTagIsReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  RULE = 'doc-param-not-in-signature';
  FIXTURE = 'tests\lint\docparamline\uDocParamLine.pas';

procedure TDLV171DocParamLineTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v171docparam');
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LSrc);
  var LFile: string:= TPath.Combine(LSrc, 'uDocParamLine.pas');
  TFile.Copy(TDLPaths.Repo(FIXTURE), LFile);
  FLines:= TFile.ReadAllLines(LFile);
  var LCfg: string:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(LCfg, '{}', TEncoding.ASCII);
  var LDb: string:= TPath.Combine(FDir, 'dp.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', LSrc, '--db', LDb], FDir);
  FErr:= R.StdErr;
  R:= TDLEngine.Run(['lint-all', '--db', LDb, '--library-db', 'none', '--rule', RULE, '--json', '--quiet', '--config', LCfg], FDir);
  FErr:= FErr + R.StdErr;
  FJson:= R.StdOut;
end;

procedure TDLV171DocParamLineTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV171DocParamLineTest.FindingLines: TArray<Integer>;
begin
  Result:= nil;
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint-all gave no JSON array; stderr: ' + FErr);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if LItem.GetValue<string>('rule', '') = RULE then Result:= Result + [LItem.GetValue<Integer>('start_line', 0)];
  finally
    LRoot.Free;
  end;
end;

procedure TDLV171DocParamLineTest.AnchorsOnTheStaleParamLine;
begin
  var LWant: Integer:= 0;
  for var I: Integer:= 0 to High(FLines) do
    if FLines[I].Contains('<param name="AGone">') then LWant:= I + 1;
  Assert.IsTrue(LWant > 0, 'fixture has no AGone tag');
  var LGot: TArray<Integer>:= FindingLines;
  Assert.AreEqual(1, Integer(Length(LGot)), 'one finding expected; answer: ' + FJson);
  Assert.AreEqual(LWant, LGot[0], 'the finding must sit on the stale <param> line; answer: ' + FJson);
end;

procedure TDLV171DocParamLineTest.OnlyTheStaleTagIsReported;
begin
  var LGot: TArray<Integer>:= FindingLines;
  Assert.AreEqual(1, Integer(Length(LGot)), 'only AGone is stale; answer: ' + FJson);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171DocParamLineTest);

end.