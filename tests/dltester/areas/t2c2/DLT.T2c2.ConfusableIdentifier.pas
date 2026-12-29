unit DLT.T2c2.ConfusableIdentifier;

/// <summary>`confusable-identifier`: two unit/class-level declarations whose names differ only by
/// underscores are warned (the later one, naming the first); locals of ONE routine are compared with
/// each other but not with the unit level or another routine; the rule is a naming warning, off by default since 2.12.</summary>
/// <remarks>Twin of tests\autotest\run_confusable_identifier.ps1 (8 checks -> 8 tests, same expectations
/// and fixture lines). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_confusable_identifier.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ConfusableIdentifierTest = class
  strict private
    FHits: TJSONArray;
    FRules: TJSONObject;
    function CountAt(pLine: Integer; const pMsgPattern: string): Integer;
    function HasLine(pLine: Integer): Boolean;
    function Count: Integer;
  public
    /// <summary>Writes the fixture, lints it with the one rule, reads the rules catalog.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>R1 the later of two consts differing only by an underscore is warned (line 7), naming the first.</summary>
    [Test] procedure LaterConstWarnedNamingFirst;
    /// <summary>R2 the same for two unit-level vars (line 12).</summary>
    [Test] procedure UnitVarsWarned;
    /// <summary>R3 every finding is a warning.</summary>
    [Test] procedure AllWarnings;
    /// <summary>C1 CONTROL one warning per pair, nothing on the first or the lone const.</summary>
    [Test] procedure OneWarningPerPair;
    /// <summary>R4 (T-06) two locals of ONE routine are warned (line 18).</summary>
    [Test] procedure LocalsOfOneRoutineWarned;
    /// <summary>C2 CONTROL locals of different routines are not compared.</summary>
    [Test] procedure DifferentRoutinesNotCompared;
    /// <summary>C3 CONTROL a local is not compared with a unit-level var.</summary>
    [Test] procedure LocalNotComparedWithUnitLevel;
    /// <summary>K1 the rule is in the catalog: naming, warning, off by default since 2.12.</summary>
    [Test] procedure CatalogEntry;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.T2c2.Common;

const
  SRC_TEXT = '''
    unit uConfus;

    interface

    const
      StationType_Operator = 1;
      StationTypeOperator = 2;
      Lonely = 3;

    var
      Max_Val: Integer;
      MaxVal: Integer;

    implementation

    procedure P;
    var
      a_b, ab: Integer;
    begin
    end;

    procedure Q;
    var
      q_r: Integer;
      MaxVal: Integer;
    begin
    end;

    procedure R;
    var
      qr: Integer;
    begin
    end;

    end.
    ''';
  RULE_ID = 'confusable-identifier';
  LINE_CONST_LATER = 7;
  LINE_VAR_LATER = 12;
  LINE_LOCAL_LATER = 18;
  LINE_FIRST_CONST = 6;
  LINE_LONE_CONST = 8;
  LINE_FIRST_VAR = 11;
  LINE_Q_LOCAL = 24;
  LINE_Q_MAXVAL = 25;
  LINE_R_LOCAL = 31;
  EXPECTED_HITS: Integer = 3;

procedure TDLT2c2ConfusableIdentifierTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ConfusableIdentifier', Src);
  TC2.Put(Dir, 'uConfus.pas', SRC_TEXT);
  var R: TDLRunResult:= TDLEngine.Run(['lint', TPath.Combine(Dir, 'uConfus.pas'), '--rule', RULE_ID, '--json'], Dir);
  FHits:= TC2.JsonArr(R.StdOut);   // an engine without the rule prints an error, not JSON
  FRules:= TC2.Json(TDLEngine.Run(['rules', '--json'], Dir).StdOut);
end;

procedure TDLT2c2ConfusableIdentifierTest.TearDownFixture;
begin
  FHits.Free;
  FRules.Free;
end;

function TDLT2c2ConfusableIdentifierTest.Count: Integer;
begin
  Result:= (if FHits = nil then -1 else FHits.Count);
end;

function TDLT2c2ConfusableIdentifierTest.CountAt(pLine: Integer; const pMsgPattern: string): Integer;
begin
  Result:= 0;
  if FHits = nil then
    Exit;
  for var V: TJSONValue in FHits do
    if (V.GetValue<Integer>('start_line') = pLine) and ((pMsgPattern = '') or TC2.Has(V.GetValue<string>('message'), pMsgPattern)) then
      Inc(Result);
end;

function TDLT2c2ConfusableIdentifierTest.HasLine(pLine: Integer): Boolean;
begin
  Result:= CountAt(pLine, '') > 0;
end;

procedure TDLT2c2ConfusableIdentifierTest.LaterConstWarnedNamingFirst;
begin
  Assert.AreEqual(1, CountAt(LINE_CONST_LATER, 'StationType_Operator" \(line 6\)'), 'hits on line 7 naming the first const');
end;

procedure TDLT2c2ConfusableIdentifierTest.UnitVarsWarned;
begin
  Assert.IsTrue(HasLine(LINE_VAR_LATER), 'a finding on line 12');
end;

procedure TDLT2c2ConfusableIdentifierTest.AllWarnings;
begin
  Assert.IsNotNull(FHits, 'lint returned a JSON array');
  Assert.IsTrue(Count > 0, 'control: the rule reported something, so "no non-warning severity" is not an empty list');
  var N: Integer:= 0;
  for var V: TJSONValue in FHits do
    if V.GetValue<string>('severity') <> 'warning' then
      Inc(N);
  Assert.AreEqual(0, N, 'findings whose severity is not warning');
end;

procedure TDLT2c2ConfusableIdentifierTest.OneWarningPerPair;
begin
  Assert.IsFalse(HasLine(LINE_FIRST_CONST) or HasLine(LINE_LONE_CONST) or HasLine(LINE_FIRST_VAR), 'a finding on the first of a pair or the lone const');
  Assert.AreEqual(EXPECTED_HITS, Count, 'total findings');
end;

procedure TDLT2c2ConfusableIdentifierTest.LocalsOfOneRoutineWarned;
begin
  Assert.AreEqual(1, CountAt(LINE_LOCAL_LATER, '"ab" differs from "a_b"'), 'hits on line 18 naming a_b');
end;

procedure TDLT2c2ConfusableIdentifierTest.DifferentRoutinesNotCompared;
begin
  Assert.IsTrue(HasLine(LINE_LOCAL_LATER), 'control: the rule fires on the same-routine pair (18), so the silence below is real');
  Assert.IsFalse(HasLine(LINE_Q_LOCAL) or HasLine(LINE_R_LOCAL), 'a finding on q_r (24) or qr (31)');
end;

procedure TDLT2c2ConfusableIdentifierTest.LocalNotComparedWithUnitLevel;
begin
  Assert.IsTrue(HasLine(LINE_VAR_LATER), 'control: the rule fires on the unit-level pair (12), so the silence below is real');
  Assert.IsFalse(HasLine(LINE_Q_MAXVAL), 'a finding on the local MaxVal (25)');
end;

procedure TDLT2c2ConfusableIdentifierTest.CatalogEntry;
begin
  Assert.IsNotNull(FRules, 'rules --json returned an object');
  var Entry: TJSONValue:= nil;
  for var V: TJSONValue in FRules.GetValue<TJSONArray>('rules') do
    if V.GetValue<string>('id') = RULE_ID then
      Entry:= V;
  Assert.IsNotNull(Entry, 'the rule is in the catalog');
  Assert.AreEqual('naming', Entry.GetValue<string>('category'), 'category');
  Assert.AreEqual('warning', Entry.GetValue<string>('default_severity'), 'default_severity');
  Assert.IsFalse(Entry.GetValue<Boolean>('default_enabled'), 'default_enabled: off since 2.12');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ConfusableIdentifierTest);

end.
