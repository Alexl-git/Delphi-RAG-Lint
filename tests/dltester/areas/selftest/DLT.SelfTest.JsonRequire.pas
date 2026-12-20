unit DLT.SelfTest.JsonRequire;

/// <summary>Pins DLT.Json's fail-clean contract: engine output that is not the JSON a test expects (empty,
/// a FATAL line, the wrong shape) fails the running test with a check message, never an access violation
/// on a nil or wrongly-typed node.</summary>
/// <remarks>New contract, no PowerShell twin (lane STUBAV, 1.71: twins access-violated against a stub engine
/// that prints FATAL and exits 3). Category selftest. Pure: nothing is spawned.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDLJson.RequireArray / RequireObject and TDLSqlResult.Cell on output that did not parse.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLJsonRequireCases = class
  public
    /// <summary>Empty text, a FATAL line and an object all fail RequireArray as a test failure; an array is returned.</summary>
    [Test] procedure RequireArrayFailsClean;
    /// <summary>Empty text and an array fail RequireObject as a test failure; an object is returned.</summary>
    [Test] procedure RequireObjectFailsClean;
    /// <summary>Cell on sql output that was not JSON fails as a test failure, not an EArgumentOutOfRangeException.</summary>
    [Test] procedure SqlCellOnUnparsedFailsClean;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DUnitX.Exceptions,
  DLT.Json;

const
  FATAL_LINE = 'FATAL: EEncodingError: invalid UTF-8 byte';

procedure TDLJsonRequireCases.RequireArrayFailsClean;
begin
  Assert.WillRaise(procedure begin TDLJson.RequireArray('', 'empty').Free; end, ETestFailure, 'empty text');
  Assert.WillRaise(procedure begin TDLJson.RequireArray(FATAL_LINE, 'fatal').Free; end, ETestFailure, 'FATAL line');
  Assert.WillRaise(procedure begin TDLJson.RequireArray('{"a":1}', 'object').Free; end, ETestFailure, 'an object is not an array');
  var Arr: TJSONArray:= TDLJson.RequireArray('[1,2]', 'positive control');
  try
    Assert.AreEqual(2, Arr.Count, 'positive control: the array is returned');
  finally
    Arr.Free;
  end;
end;

procedure TDLJsonRequireCases.RequireObjectFailsClean;
begin
  Assert.WillRaise(procedure begin TDLJson.RequireObject('', 'empty').Free; end, ETestFailure, 'empty text');
  Assert.WillRaise(procedure begin TDLJson.RequireObject('[1]', 'array').Free; end, ETestFailure, 'an array is not an object');
  var Obj: TJSONObject:= TDLJson.RequireObject('{"a":1}', 'positive control');
  try
    Assert.AreEqual(1, Obj.GetValue<Integer>('a'), 'positive control: the object is returned');
  finally
    Obj.Free;
  end;
end;

procedure TDLJsonRequireCases.SqlCellOnUnparsedFailsClean;
begin
  var R: TDLSqlResult:= TDLJson.Sql(FATAL_LINE);
  Assert.IsFalse(R.Parsed, 'premise: a FATAL line is not sql JSON');
  Assert.WillRaise(procedure begin R.Cell(0, 'n'); end, ETestFailure, 'Cell on unparsed output');
  var Ok: TDLSqlResult:= TDLJson.Sql('{"columns":["n"],"rows":[[7]]}');
  Assert.AreEqual('7', Ok.Cell(0, 'n'), 'positive control: a parsed cell is read');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLJsonRequireCases);

end.
