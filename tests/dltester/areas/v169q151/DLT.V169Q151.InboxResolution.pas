unit DLT.V169Q151.InboxResolution;

/// <summary>1.69 Q151-REST: the INBOX-151 owner rows whose default "measurement decides" (owner 2026-12-04) and
/// that MEASURE-ON (1.67) measured -- hardcoded-string and todo-comment (row 19), unchecked-conversion (row 16) --
/// carry that measured reason on the product surface: `rules --json` default_reason names the release (measured in 1.67), states the
/// default the rule ships with (OFF) and quotes a count.</summary>
/// <remarks>Runs `rules --json` in-process once; no index, no scratch folder. Category v169q151.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>Default-reason rows for the measured INBOX-151 rules.</summary>
  [TestFixture]
  [Category('v169q151')]
  TDLV169Q151InboxResolutionTest = class
  strict private
    FRules: TJSONArray;
    FRoot: TJSONValue;
    function RuleRow(const pId: string): TJSONObject;
  public
    /// <summary>Captures and parses `rules --json`.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Positive control: an existing row of 1.68 (sql-select-star) is read back.</summary>
    [Test] procedure ParserReadsKnownReason;
    /// <summary>Each measured INBOX-151 rule ships OFF and its default_reason names the release (measured in 1.67), OFF and a count.</summary>
    [Test] procedure MeasuredRulesCarryInbox151Reason;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine;

const
  REASON_TAG = 'measured in 1.67';
  MEASURED_OFF: array[0..2] of string = ('hardcoded-string', 'todo-comment', 'unchecked-conversion');

procedure TDLV169Q151InboxResolutionTest.SetupFixture;
begin
  var R: TDLRunResult:= TDLEngine.Run(['rules', '--json']);
  Assert.AreEqual(0, R.ExitCode, 'rules --json exit: ' + R.StdErr);
  FRoot:= TJSONObject.ParseJSONValue(R.StdOut);
  Assert.IsTrue(FRoot is TJSONObject, 'rules --json is an object');
  FRules:= TJSONObject(FRoot).GetValue('rules') as TJSONArray;
  Assert.IsNotNull(FRules, 'rules --json has a rules array');
end;

procedure TDLV169Q151InboxResolutionTest.TearDownFixture;
begin
  FreeAndNil(FRoot);
end;

function TDLV169Q151InboxResolutionTest.RuleRow(const pId: string): TJSONObject;
begin
  Result:= nil;
  for var V: TJSONValue in FRules do
    if (V as TJSONObject).GetValue<string>('id') = pId then Exit(V as TJSONObject);
end;

procedure TDLV169Q151InboxResolutionTest.ParserReadsKnownReason;
begin
  var Row: TJSONObject:= RuleRow('sql-select-star');
  Assert.IsNotNull(Row, 'sql-select-star is in rules --json');
  var Why: string:= '';
  Assert.IsTrue(Row.TryGetValue<string>('default_reason', Why), 'sql-select-star has a default_reason');
  Assert.Contains(Why, 'OFF since 2.9: 34 read');
end;

procedure TDLV169Q151InboxResolutionTest.MeasuredRulesCarryInbox151Reason;
begin
  for var Id: string in MEASURED_OFF do
  begin
    var Row: TJSONObject:= RuleRow(Id);
    Assert.IsNotNull(Row, Id + ' is in rules --json');
    Assert.IsFalse(Row.GetValue<Boolean>('default_enabled'), Id + ' ships OFF');
    var Why: string:= '';
    Assert.IsTrue(Row.TryGetValue<string>('default_reason', Why), Id + ': rules --json has no default_reason');
    Assert.IsTrue(Why.Contains(REASON_TAG), Id + ': default_reason does not name ' + REASON_TAG + ': "' + Why + '"');
    Assert.IsTrue(Why.StartsWith('OFF'), Id + ': default_reason does not state OFF first: "' + Why + '"');
    Assert.IsTrue(Why.IndexOfAny(['0', '1', '2', '3', '4', '5', '6', '7', '8', '9']) >= 0,
      Id + ': default_reason quotes no count: "' + Why + '"');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169Q151InboxResolutionTest);

end.
