unit DLT.V169taintcs.CallSiteTaint;

/// <summary>Tests of 1.69 lane TAINT-CS (G-66 slice 1, per-call-site sensitivity): a routine that hands its parameter back through a global or field it writes and then reads itself is summarised per call site, so a clean call site of the helper is not reported because ANOTHER call site passes tainted data.</summary>
/// <remarks>Fixture tests\lint-project\taint-cs\uCallSite.pas: Stash (global GCmd) and TKeeper.Keep (field FCmd) are each called once with ParamStr(1) and once with a constant; CreateProcess takes the helper's result. Expected taint-command-injection exactly at the two tainted sites (51, 69); the clean sites (59, 79) were reported before 1.69 through the unrealizable path "RunTainted* -> helper -> RunClean*". The engine indexes a scratch copy and runs lint-all with an empty config. Category v169taintcs.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Per-call-site taint: tainted sites reported, clean sites silent, the witness path stays inside one caller.</summary>
  [TestFixture]
  [Category('v169taintcs')]
  TDLV169CallSiteTaintTest = class
  strict private
    FDir: string;
    FJson: string;
    FErr: string;
  public
    /// <summary>Copies the fixture into a scratch directory, indexes it and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>taint-command-injection is reported at exactly lines 51 and 69 (the tainted call sites); 59 and 79 stay silent.</summary>
    [Test] procedure C1_OnlyTaintedSitesReport;
    /// <summary>Positive control: each tainted finding names ParamStr and its own caller, never the clean one.</summary>
    [Test] procedure C2_WitnessStaysInTheCaller;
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
  FIXTURE = 'tests\lint-project\taint-cs\uCallSite.pas';
  TAINTED_LINES = '51 69 ';
  LINE_GLOBAL = 51;
  LINE_FIELD = 69;

procedure TDLV169CallSiteTaintTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v169taintcs');
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LSrc);
  TFile.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(LSrc, 'uCallSite.pas'));
  var LCfg: string:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(LCfg, '{}', TEncoding.ASCII);
  var LDb: string:= TPath.Combine(FDir, 'cs.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', LSrc, '--db', LDb], FDir);
  FErr:= R.StdErr;
  R:= TDLEngine.Run(['lint-all', '--db', LDb, '--json', '--quiet', '--config', LCfg], FDir);
  FJson:= R.StdOut;
  FErr:= FErr + R.StdErr;
end;

procedure TDLV169CallSiteTaintTest.TearDownFixture;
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

procedure TDLV169CallSiteTaintTest.C1_OnlyTaintedSitesReport;
begin
  var F: TDictionary<Integer, string>:= Findings(FJson);
  try
    var LLines: TArray<Integer>:= F.Keys.ToArray;
    TArray.Sort<Integer>(LLines);
    var LGot: string:= '';
    for var N: Integer in LLines do LGot:= LGot + N.ToString + ' ';
    Assert.AreEqual(TAINTED_LINES, LGot, 'taint finding lines; engine said: ' + FErr);
  finally
    F.Free;
  end;
end;

procedure TDLV169CallSiteTaintTest.C2_WitnessStaysInTheCaller;
begin
  var F: TDictionary<Integer, string>:= Findings(FJson);
  try
    var LMsg: string;
    Assert.IsTrue(F.TryGetValue(LINE_GLOBAL, LMsg), 'no finding at the Stash site');
    Assert.Contains(LMsg, 'from ParamStr');
    Assert.DoesNotContain(LMsg, 'RunClean');
    Assert.IsTrue(F.TryGetValue(LINE_FIELD, LMsg), 'no finding at the TKeeper.Keep site');
    Assert.Contains(LMsg, 'from ParamStr');
    Assert.DoesNotContain(LMsg, 'RunClean');
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169CallSiteTaintTest);

end.
