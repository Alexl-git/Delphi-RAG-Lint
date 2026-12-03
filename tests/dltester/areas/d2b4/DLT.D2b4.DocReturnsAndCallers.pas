unit DLT.D2b4.DocReturnsAndCallers;

/// <summary>document caps the mined return cases and the Called from list per the local .drag-lint.json (run_doc_returns_and_callers.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_returns_and_callers.ps1 (13 checks -> 13 tests). The local config (max_return_cases 6, max_callers 5) is written beside the unit and the engine runs with that folder as its cwd. Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Observed-returns mining and caller capping (twin of run_doc_returns_and_callers.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocReturnsAndCallersTest = class
  strict private
    FFx: TD4Fx;
    FReturnsCount: Integer;
    FReturns: string;
    FCalledCount: Integer;
    FCalled: string;
  public
    /// <summary>Stages the fixture with its config and applies document.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>exactly one returns tag.</summary>
    [Test] procedure OneReturnsTag;
    /// <summary>returns carries Observed: with the marker.</summary>
    [Test] procedure ReturnsObserved;
    /// <summary>returns lists False.</summary>
    [Test] procedure ReturnsListsFalse;
    /// <summary>returns lists the escaped comparison.</summary>
    [Test] procedure ReturnsEscaped;
    /// <summary>returns has NO raw unescaped angle brackets.</summary>
    [Test] procedure ReturnsNoRawAngles;
    /// <summary>exactly one Called from line.</summary>
    [Test] procedure OneCalledFromLine;
    /// <summary>line ends with (+2 more).</summary>
    [Test] procedure EndsWithMore;
    /// <summary>exactly 5 named callers shown.</summary>
    [Test] procedure FiveCallersShown;
    /// <summary>Caller01 shown.</summary>
    [Test] procedure Caller01Shown;
    /// <summary>Caller05 shown.</summary>
    [Test] procedure Caller05Shown;
    /// <summary>Caller06 NOT shown.</summary>
    [Test] procedure Caller06Hidden;
    /// <summary>Caller07 NOT shown.</summary>
    [Test] procedure Caller07Hidden;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  MAX_CALLERS = 5;

procedure TDLD2b4DocReturnsAndCallersTest.SetupFixture;
begin
  FFx:= TD4.Stage('retcap', 'uRetCap', [
    'unit uRetCap;', 'interface', 'function Grab(const AWidth: Integer): Boolean;',
    'procedure Caller01;', 'procedure Caller02;', 'procedure Caller03;', 'procedure Caller04;',
    'procedure Caller05;', 'procedure Caller06;', 'procedure Caller07;', 'implementation',
    'function Grab(const AWidth: Integer): Boolean;', 'var rlines: Integer;', 'begin', '  Result := False;',
    '  rlines := AWidth;', '  Result := rlines <> 0;', 'end;',
    'procedure Caller01; begin Grab(1); end;', 'procedure Caller02; begin Grab(2); end;',
    'procedure Caller03; begin Grab(3); end;', 'procedure Caller04; begin Grab(4); end;',
    'procedure Caller05; begin Grab(5); end;', 'procedure Caller06; begin Grab(6); end;',
    'procedure Caller07; begin Grab(7); end;', 'end.'], 'fx');
  TD1.Put(FFx.Dir + '\.drag-lint.json', '{ "docs": { "max_return_cases": 6, "max_callers": 5 } }' + #10);
  TD4.Reindex(FFx);
  var Ec: Integer;
  TD4.Doc(FFx, ['--qname', 'uRetCap.Grab', '--apply', '--no-backup'], Ec);
  var Text: string:= TD1.Get(FFx.Pas).Replace('<para>', '').Replace('</para>', '');
  var Tags: TMatchCollection:= TRegEx.Matches(Text, '<returns>.*?</returns>');
  FReturnsCount:= Tags.Count;
  if Tags.Count > 0 then FReturns:= Tags[0].Value;
  for var L: string in TD1.Lines(Text) do
    if TD1.M(L, 'Called from:') then
    begin
      Inc(FCalledCount);
      if FCalledCount = 1 then FCalled:= L;
    end;
end;

procedure TDLD2b4DocReturnsAndCallersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocReturnsAndCallersTest.OneReturnsTag;
begin
  Assert.AreEqual(1, FReturnsCount, 'returns tag count');
end;

procedure TDLD2b4DocReturnsAndCallersTest.ReturnsObserved;
begin
  Assert.IsTrue(TD1.M(FReturns, '^<returns><!-- drag-lint:auto -->(?:[^<]*-- )?Observed:'), FReturns);
end;

procedure TDLD2b4DocReturnsAndCallersTest.ReturnsListsFalse;
begin
  Assert.IsTrue(TD1.M(FReturns, 'Observed: False'), FReturns);
end;

procedure TDLD2b4DocReturnsAndCallersTest.ReturnsEscaped;
begin
  Assert.IsTrue(TD1.M(FReturns, 'rlines &lt;&gt; 0'), FReturns);
end;

procedure TDLD2b4DocReturnsAndCallersTest.ReturnsNoRawAngles;
begin
  Assert.IsFalse(TD1.M(FReturns, 'rlines <> 0'), FReturns);
end;

procedure TDLD2b4DocReturnsAndCallersTest.OneCalledFromLine;
begin
  Assert.AreEqual(1, FCalledCount, 'Called from line count');
end;

procedure TDLD2b4DocReturnsAndCallersTest.EndsWithMore;
begin
  Assert.IsTrue(TD1.M(FCalled, '\(\+2 more\)\s*$'), FCalled);
end;

procedure TDLD2b4DocReturnsAndCallersTest.FiveCallersShown;
begin
  Assert.AreEqual(MAX_CALLERS, TRegEx.Matches(FCalled, 'uRetCap\.Caller\d{2}').Count, FCalled);
end;

procedure TDLD2b4DocReturnsAndCallersTest.Caller01Shown;
begin
  Assert.IsTrue(TD1.M(FCalled, 'uRetCap\.Caller01\b'), FCalled);
end;

procedure TDLD2b4DocReturnsAndCallersTest.Caller05Shown;
begin
  Assert.IsTrue(TD1.M(FCalled, 'uRetCap\.Caller05\b'), FCalled);
end;

procedure TDLD2b4DocReturnsAndCallersTest.Caller06Hidden;
begin
  Assert.IsFalse(TD1.M(FCalled, 'uRetCap\.Caller06\b'), FCalled);
end;

procedure TDLD2b4DocReturnsAndCallersTest.Caller07Hidden;
begin
  Assert.IsFalse(TD1.M(FCalled, 'uRetCap\.Caller07\b'), FCalled);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocReturnsAndCallersTest);

end.
