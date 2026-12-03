unit DLT.CR.FindCallees;

/// <summary>`find-callees --qname` lists the resolved callees of a routine (JSON and text) and
/// answers "0 callee(s)" for a routine that calls nothing.</summary>
/// <remarks>Twin of tests\callresolve\run_find_callees.ps1 (8 checks -> 8 tests, same
/// expectations). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_find_callees.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrFindCalleesTest = class
  strict private
    FWork: string;
    FJsonOk: Boolean;
    FTargets: TArray<string>;
    FCertainAlpha: Integer;
    FTxt: string;
    FEmptyCount: Integer;
    FEmptyTxt: string;
  public
    /// <summary>Indexes the fixture and runs the four find-callees commands once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--json parses as a JSON array.</summary>
    [Test] procedure JsonIsArray;
    /// <summary>CallsAlpha has exactly 1 resolved callee.</summary>
    [Test] procedure ExactlyOneCallee;
    /// <summary>INCLUDES calledfrom.TAlpha.Run.</summary>
    [Test] procedure IncludesAlphaRun;
    /// <summary>EXCLUDES calledfrom.TBeta.Run.</summary>
    [Test] procedure ExcludesBetaRun;
    /// <summary>callee tagged certain.</summary>
    [Test] procedure CalleeCertain;
    /// <summary>text mode: mentions the resolved callee.</summary>
    [Test] procedure TextMentionsCallee;
    /// <summary>no-callees --json: empty array.</summary>
    [Test] procedure NoCalleesJsonEmpty;
    /// <summary>no-callees text: "0 callee(s)".</summary>
    [Test] procedure NoCalleesText;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrFindCalleesTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('findcallees', ['calledfrom.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'cf.sqlite');
  TCR.Index(Src, Db, FWork);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(
    TDLEngine.Run(['find-callees', '--qname', 'calledfrom.TDispatcher.CallsAlpha', '--json', '--db', Db], FWork).StdOut.Trim);
  try
    FJsonOk:= Root is TJSONArray;
    if FJsonOk then
      for var Row: TJSONValue in TJSONArray(Root) do
      begin
        var T: string:= Row.GetValue<string>('target_qname', '');
        FTargets:= FTargets + [T];
        if (T = 'calledfrom.TAlpha.Run') and (Row.GetValue<string>('confidence', '') = 'certain') then
          Inc(FCertainAlpha);
      end;
  finally
    Root.Free;
  end;
  FTxt:= TDLEngine.Run(['find-callees', '--qname', 'calledfrom.TDispatcher.CallsAlpha', '--db', Db], FWork).StdOut;
  FEmptyCount:= -1;
  var ER: TJSONValue:= TJSONObject.ParseJSONValue(
    TDLEngine.Run(['find-callees', '--qname', 'calledfrom.TAlpha.Run', '--json', '--db', Db], FWork).StdOut.Trim);
  try
    if ER is TJSONArray then
      FEmptyCount:= TJSONArray(ER).Count;
  finally
    ER.Free;
  end;
  FEmptyTxt:= TDLEngine.Run(['find-callees', '--qname', 'calledfrom.TAlpha.Run', '--db', Db], FWork).StdOut;
end;

procedure TDLCrFindCalleesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrFindCalleesTest.JsonIsArray;
begin
  Assert.IsTrue(FJsonOk, '--json is not a JSON array');
end;

procedure TDLCrFindCalleesTest.ExactlyOneCallee;
begin
  Assert.IsTrue(Length(FTargets) = 1, 'callees: ' + String.Join(',', FTargets));
end;

procedure TDLCrFindCalleesTest.IncludesAlphaRun;
begin
  Assert.IsTrue(MatchStr('calledfrom.TAlpha.Run', FTargets), 'callees: ' + String.Join(',', FTargets));
end;

procedure TDLCrFindCalleesTest.ExcludesBetaRun;
begin
  Assert.IsTrue(Length(FTargets) > 0, 'positive control: callees exist');
  Assert.IsFalse(MatchStr('calledfrom.TBeta.Run', FTargets), 'callees: ' + String.Join(',', FTargets));
end;

procedure TDLCrFindCalleesTest.CalleeCertain;
begin
  Assert.AreEqual(1, FCertainAlpha, 'certain TAlpha.Run rows');
end;

procedure TDLCrFindCalleesTest.TextMentionsCallee;
begin
  Assert.IsTrue(FTxt.Contains('calledfrom.TAlpha.Run'), FTxt);
end;

procedure TDLCrFindCalleesTest.NoCalleesJsonEmpty;
begin
  Assert.AreEqual(0, FEmptyCount, 'rows (-1 = not a JSON array)');
end;

procedure TDLCrFindCalleesTest.NoCalleesText;
begin
  Assert.IsTrue(FEmptyTxt.Contains('0 callee(s)'), FEmptyTxt);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrFindCalleesTest);

end.
