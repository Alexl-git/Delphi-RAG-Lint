unit DLT.CR.CallPath;

/// <summary>`call-path --from A --to B` prints the shortest resolved path; "no path" is a valid
/// answer (exit 1).</summary>
/// <remarks>Twin of tests\callresolve\run_call_path.ps1 (13 checks -> 13 tests, same
/// expectations). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_call_path.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrCallPathTest = class
  strict private
    FWork: string;
    FTxt: string;
    FRc: Integer;
    FNoTxt: string;
    FNoRc: Integer;
    FPath: TArray<string>;
    FFound: Boolean;
    FNoFound: Boolean;
    FHasFound: Boolean;
  public
    /// <summary>Indexes the fixture and runs the four call-path commands once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>call-path A->D exit 0.</summary>
    [Test] procedure PathExitZero;
    /// <summary>text mentions TChain.StepA.</summary>
    [Test] procedure TextMentionsStepA;
    /// <summary>text mentions TChainB.StepB.</summary>
    [Test] procedure TextMentionsStepB;
    /// <summary>text mentions TChainC.StepC.</summary>
    [Test] procedure TextMentionsStepC;
    /// <summary>text mentions TChainD.StepD.</summary>
    [Test] procedure TextMentionsStepD;
    /// <summary>prints the EXACT ordered chain A -> B -> C -> D.</summary>
    [Test] procedure ExactOrderedChain;
    /// <summary>json found:true.</summary>
    [Test] procedure JsonFound;
    /// <summary>json path has 4 nodes.</summary>
    [Test] procedure JsonFourNodes;
    /// <summary>json path[0] = TChain.StepA.</summary>
    [Test] procedure JsonFirstNode;
    /// <summary>json path[3] = TChainD.StepD.</summary>
    [Test] procedure JsonLastNode;
    /// <summary>no-path exit 1.</summary>
    [Test] procedure NoPathExitOne;
    /// <summary>no-path prints "no path".</summary>
    [Test] procedure NoPathMessage;
    /// <summary>no-path json found:false (a real answer: the JSON parsed).</summary>
    [Test] procedure NoPathJsonFoundFalse;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

type
  /// <summary>Parses a call-path --json object.</summary>
  TJ = class
  public
    /// <summary>Reads found and path from the JSON text.</summary>
    /// <param name="pText">stdout.</param>
    /// <param name="pFound">Out: found flag (False when absent).</param>
    /// <param name="pHasFound">Out: whether a found member existed.</param>
    /// <returns>The path array (empty when absent).</returns>
    class function Parse(const pText: string; out pFound, pHasFound: Boolean): TArray<string>;
  end;

class function TJ.Parse(const pText: string; out pFound, pHasFound: Boolean): TArray<string>;
begin
  Result:= nil;
  pFound:= False;
  pHasFound:= False;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  try
    if Root is TJSONObject then
    begin
      var F: TJSONValue:= TJSONObject(Root).GetValue('found');
      if F <> nil then
      begin
        pHasFound:= True;
        pFound:= F is TJSONTrue;
      end;
      var P: TJSONArray:= TJSONObject(Root).GetValue('path') as TJSONArray;
      if P <> nil then
        for var N: TJSONValue in P do
          Result:= Result + [N.Value];
    end;
  finally
    Root.Free;
  end;
end;

procedure TDLCrCallPathTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('callpath', ['callchain.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'cp.sqlite');
  TCR.Index(Src, Db, FWork);
  var R: TDLRunResult:= TDLEngine.Run(['call-path', '--from', 'StepA', '--to', 'StepD', '--db', Db], FWork);
  FTxt:= R.StdOut;
  FRc:= R.ExitCode;
  FPath:= TJ.Parse(TDLEngine.Run(['call-path', '--from', 'StepA', '--to', 'StepD', '--json', '--db', Db], FWork).StdOut,
    FFound, FHasFound);
  R:= TDLEngine.Run(['call-path', '--from', 'StepA', '--to', 'Lonely', '--db', Db], FWork);
  FNoTxt:= R.StdOut;
  FNoRc:= R.ExitCode;
  var Dummy: Boolean;
  TJ.Parse(TDLEngine.Run(['call-path', '--from', 'StepA', '--to', 'Lonely', '--json', '--db', Db], FWork).StdOut,
    FNoFound, Dummy);
  FHasFound:= FHasFound and Dummy;
end;

procedure TDLCrCallPathTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrCallPathTest.PathExitZero;
begin
  Assert.AreEqual(0, FRc, 'exit code');
end;

procedure TDLCrCallPathTest.TextMentionsStepA;
begin
  Assert.IsTrue(TRegEx.IsMatch(FTxt, 'callchain\.TChain\.StepA'), FTxt);
end;

procedure TDLCrCallPathTest.TextMentionsStepB;
begin
  Assert.IsTrue(TRegEx.IsMatch(FTxt, 'callchain\.TChainB\.StepB'), FTxt);
end;

procedure TDLCrCallPathTest.TextMentionsStepC;
begin
  Assert.IsTrue(TRegEx.IsMatch(FTxt, 'callchain\.TChainC\.StepC'), FTxt);
end;

procedure TDLCrCallPathTest.TextMentionsStepD;
begin
  Assert.IsTrue(TRegEx.IsMatch(FTxt, 'callchain\.TChainD\.StepD'), FTxt);
end;

procedure TDLCrCallPathTest.ExactOrderedChain;
begin
  var Flat: string:= TRegEx.Replace(FTxt, '\s+', ' ').Trim;
  Assert.AreEqual('callchain.TChain.StepA -> callchain.TChainB.StepB -> callchain.TChainC.StepC -> callchain.TChainD.StepD',
    Flat, True, 'ordered chain');
end;

procedure TDLCrCallPathTest.JsonFound;
begin
  Assert.IsTrue(FHasFound and FFound, 'found:true');
end;

procedure TDLCrCallPathTest.JsonFourNodes;
begin
  Assert.IsTrue(Length(FPath) = 4, 'path nodes: ' + IntToStr(Length(FPath)));  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1a: expected edge count/index of the old runner check
end;

procedure TDLCrCallPathTest.JsonFirstNode;
begin
  Assert.IsTrue((Length(FPath) > 0) and (FPath[0] = 'callchain.TChain.StepA'), 'path[0]');
end;

procedure TDLCrCallPathTest.JsonLastNode;
begin
  Assert.IsTrue((Length(FPath) > 3) and (FPath[3] = 'callchain.TChainD.StepD'), 'path[3]');  // dl:ok magic-literal@981b -- REVIEWED 2026-12-03 DTEST1a: expected edge count/index of the old runner check
end;

procedure TDLCrCallPathTest.NoPathExitOne;
begin
  Assert.AreEqual(1, FNoRc, 'exit code');
end;

procedure TDLCrCallPathTest.NoPathMessage;
begin
  Assert.IsTrue(FNoTxt.Contains('no path'), FNoTxt);
end;

procedure TDLCrCallPathTest.NoPathJsonFoundFalse;
begin
  Assert.IsTrue(FHasFound, 'positive control: the JSON object carries found');
  Assert.IsFalse(FNoFound, 'found:false');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrCallPathTest);

end.
