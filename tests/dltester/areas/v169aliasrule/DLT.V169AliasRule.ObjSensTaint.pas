unit DLT.V169AliasRule.ObjSensTaint;

/// <summary>Tests of 1.69 lane READ169-ALIAS, G-66 slice 2 (taint object sensitivity): a value a routine reads back
/// through a getter of a FRESH, non-escaping instance (alias facts: only local + alloc slots, no escaping event, no
/// Self escape in its constructor or in the methods called on it) can only come from calls on THAT instance in the same
/// routine -- a tainted write through another instance no longer reaches it.</summary>
/// <remarks>Fixture tests\lint-project\taint-os\uObjSens.pas: TKeeper.SetCmd stores into FCmd, GetCmd() returns it.
/// Expected taint-command-injection exactly at 57 (one instance), 82 (K2 := K1) and 105 (K2 := Pick(K1): a call result
/// is not fresh); 70 (two TKeeper.Create) and 94 (a fresh K2 against a parameter K1) are silent. Before slice 2 all five
/// were reported, each with the ParamStr of every routine. The engine indexes a scratch copy and runs lint-all with an
/// empty config. Category v169aliasrule.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Object-sensitive field hop: proven-different instances do not share a field value.</summary>
  [TestFixture]
  [Category('v169aliasrule')]
  TDLV169ObjSensTaintTest = class
  strict private
    FDir: string;
    FJson: string;
    FErr: string;
  public
    /// <summary>Copies the fixture into a scratch directory, indexes it and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>taint-command-injection is reported at exactly 57, 82 and 105; 70 and 94 stay silent.</summary>
    [Test] procedure O1_OnlySameInstanceSitesReport;
    /// <summary>Positive control: the one-instance site keeps its own source and no longer lists another
    /// routine's.</summary>
    [Test] procedure O2_FreshSiteKeepsOnlyItsOwnSource;
  end;

implementation

uses
  DLT.WorkDir,
  DLT.Paths,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine;

const
  RULE = 'taint-command-injection';
  FIXTURE = 'tests\lint-project\taint-os\uObjSens.pas';
  EXPECTED_LINES = '57 82 105 ';
  LINE_SAME = 57;

procedure TDLV169ObjSensTaintTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v169objsens');
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LSrc);
  TFile.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(LSrc, 'uObjSens.pas'));
  var LCfg: string:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(LCfg, '{}', TEncoding.ASCII);
  var LDb: string:= TPath.Combine(FDir, 'os.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', LSrc, '--db', LDb], FDir);
  FErr:= R.StdErr;
  R:= TDLEngine.Run(['lint-all', '--db', LDb, '--json', '--quiet', '--config', LCfg], FDir);
  FJson:= R.StdOut;
  FErr:= FErr + R.StdErr;
end;

procedure TDLV169ObjSensTaintTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The RULE findings of a lint-all --json answer (a bare array), as line -> message. }
function Findings(const pJson: string): TDictionary<Integer, string>;
begin
  Result:= TDictionary<Integer, string>.Create;
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if LRoot is TJSONArray then
      for var LItem: TJSONValue in TJSONArray(LRoot) do
        if (LItem is TJSONObject) and (TJSONObject(LItem).GetValue<string>('rule', '') = RULE) then
          Result.AddOrSetValue(TJSONObject(LItem).GetValue<Integer>('start_line', 0),
            TJSONObject(LItem).GetValue<string>('message', ''));
  finally
    LRoot.Free;
  end;
end;

procedure TDLV169ObjSensTaintTest.O1_OnlySameInstanceSitesReport;
begin
  var F: TDictionary<Integer, string>:= Findings(FJson);
  try
    var LLines: TArray<Integer>:= F.Keys.ToArray;
    TArray.Sort<Integer>(LLines);
    var LGot: string:= '';
    for var N: Integer in LLines do LGot:= LGot + N.ToString + ' ';
    Assert.AreEqual(EXPECTED_LINES, LGot, 'taint finding lines; engine said: ' + FErr);
  finally
    F.Free;
  end;
end;

procedure TDLV169ObjSensTaintTest.O2_FreshSiteKeepsOnlyItsOwnSource;
begin
  var F: TDictionary<Integer, string>:= Findings(FJson);
  try
    var LMsg: string;
    Assert.IsTrue(F.TryGetValue(LINE_SAME, LMsg), 'no finding at the one-instance site');
    Assert.Contains(LMsg, 'from ParamStr');
    Assert.Contains(LMsg, 'SameInstance');
    Assert.DoesNotContain(LMsg, 'ThroughCall', 'a source of another routine reached a fresh instance');
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ObjSensTaintTest);

end.
