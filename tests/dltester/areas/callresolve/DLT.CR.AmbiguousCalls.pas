unit DLT.CR.AmbiguousCalls;

/// <summary>`ambiguous-calls --file F` lists call sites the resolver could not pin to one certain
/// target and omits certain ones; a fully resolved --qname scope is an empty, exit-0 answer.</summary>
/// <remarks>Twin of tests\callresolve\run_ambiguous_calls.ps1 (11 checks -> 11 tests, same
/// expectations). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_ambiguous_calls.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrAmbiguousCallsTest = class
  strict private
    FWork: string;
    FJsonOk: Boolean;
    FRowCount: Integer;
    FEncl: TArray<string>;
    FUnknownConf: string;
    FUnknownFile: string;
    FTxt: string;
    FEmptyCount: Integer;
    FEmptyExit: Integer;
  public
    /// <summary>Indexes the fixture and runs the three ambiguous-calls commands once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--file --json parses as a JSON array.</summary>
    [Test] procedure JsonIsArray;
    /// <summary>--file: at least 1 ambiguous/unverified site.</summary>
    [Test] procedure AtLeastOneSite;
    /// <summary>INCLUDES CallsUnknown.</summary>
    [Test] procedure IncludesCallsUnknown;
    /// <summary>EXCLUDES CallsAlpha.</summary>
    [Test] procedure ExcludesCallsAlpha;
    /// <summary>EXCLUDES CallsBeta.</summary>
    [Test] procedure ExcludesCallsBeta;
    /// <summary>CallsUnknown tagged confidence=unverified.</summary>
    [Test] procedure CallsUnknownUnverified;
    /// <summary>CallsUnknown row carries file.</summary>
    [Test] procedure CallsUnknownCarriesFile;
    /// <summary>text mode: mentions CallsUnknown.</summary>
    [Test] procedure TextMentionsCallsUnknown;
    /// <summary>text mode: does not mention CallsAlpha.</summary>
    [Test] procedure TextOmitsCallsAlpha;
    /// <summary>fully-resolved scope --json: empty array.</summary>
    [Test] procedure ResolvedScopeEmpty;
    /// <summary>fully-resolved scope: exit code 0.</summary>
    [Test] procedure ResolvedScopeExitZero;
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

procedure TDLCrAmbiguousCallsTest.SetupFixture;
const
  UNKNOWN = 'calledfrom.TDispatcher.CallsUnknown';
begin
  var Src: string;
  FWork:= TCR.Stage('ambcalls', ['calledfrom.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'calledfrom.pas');
  var Db: string:= TPath.Combine(FWork, 'cf.sqlite');
  TCR.Index(Src, Db, FWork);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(
    TDLEngine.Run(['ambiguous-calls', '--file', Target, '--json', '--db', Db], FWork).StdOut.Trim);
  try
    FJsonOk:= Root is TJSONArray;
    if FJsonOk then
    begin
      FRowCount:= TJSONArray(Root).Count;
      for var Row: TJSONValue in TJSONArray(Root) do
      begin
        var Q: string:= Row.GetValue<string>('enclosing_qname', '');
        FEncl:= FEncl + [Q];
        if (Q = UNKNOWN) and (FUnknownConf = '') then
        begin
          FUnknownConf:= Row.GetValue<string>('confidence', '');
          FUnknownFile:= Row.GetValue<string>('file', '');
        end;
      end;
    end;
  finally
    Root.Free;
  end;
  FTxt:= TDLEngine.Run(['ambiguous-calls', '--file', Target, '--db', Db], FWork).StdOut;
  var Empty: TDLRunResult:= TDLEngine.Run(
    ['ambiguous-calls', '--qname', 'calledfrom.TDispatcher.CallsAlpha', '--json', '--db', Db], FWork);
  FEmptyExit:= Empty.ExitCode;
  FEmptyCount:= -1;
  var ER: TJSONValue:= TJSONObject.ParseJSONValue(Empty.StdOut.Trim);
  try
    if ER is TJSONArray then
      FEmptyCount:= TJSONArray(ER).Count;
  finally
    ER.Free;
  end;
end;

procedure TDLCrAmbiguousCallsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrAmbiguousCallsTest.JsonIsArray;
begin
  Assert.IsTrue(FJsonOk, '--file --json is not a JSON array');
end;

procedure TDLCrAmbiguousCallsTest.AtLeastOneSite;
begin
  Assert.IsTrue(FRowCount >= 1, 'rows: ' + IntToStr(FRowCount));
end;

procedure TDLCrAmbiguousCallsTest.IncludesCallsUnknown;
begin
  Assert.IsTrue(MatchStr('calledfrom.TDispatcher.CallsUnknown', FEncl), 'enclosing: ' + String.Join(',', FEncl));
end;

procedure TDLCrAmbiguousCallsTest.ExcludesCallsAlpha;
begin
  Assert.IsTrue(Length(FEncl) > 0, 'positive control: rows exist');
  Assert.IsTrue(not MatchStr('calledfrom.TDispatcher.CallsAlpha', FEncl), 'enclosing: ' + String.Join(',', FEncl));
end;

procedure TDLCrAmbiguousCallsTest.ExcludesCallsBeta;
begin
  Assert.IsTrue(Length(FEncl) > 0, 'positive control: rows exist');
  Assert.IsTrue(not MatchStr('calledfrom.TDispatcher.CallsBeta', FEncl), 'enclosing: ' + String.Join(',', FEncl));
end;

procedure TDLCrAmbiguousCallsTest.CallsUnknownUnverified;
begin
  Assert.AreEqual('unverified', FUnknownConf, False, 'confidence');
end;

procedure TDLCrAmbiguousCallsTest.CallsUnknownCarriesFile;
begin
  Assert.IsTrue(FUnknownFile <> '', 'file empty');
end;

procedure TDLCrAmbiguousCallsTest.TextMentionsCallsUnknown;
begin
  Assert.IsTrue(FTxt.Contains('CallsUnknown'), FTxt);
end;

procedure TDLCrAmbiguousCallsTest.TextOmitsCallsAlpha;
begin
  Assert.IsTrue(FTxt.Contains('CallsUnknown'), 'positive control: text lists sites');
  Assert.IsFalse(FTxt.Contains('CallsAlpha'), FTxt);
end;

procedure TDLCrAmbiguousCallsTest.ResolvedScopeEmpty;
begin
  Assert.AreEqual(0, FEmptyCount, 'rows (-1 = not a JSON array)');
end;

procedure TDLCrAmbiguousCallsTest.ResolvedScopeExitZero;
begin
  Assert.AreEqual(0, FEmptyExit, 'exit code');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrAmbiguousCallsTest);

end.
