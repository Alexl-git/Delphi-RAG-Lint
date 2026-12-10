unit DLT.SelfTest.RegistryDuplicate;

/// <summary>Pins TC4Registry's duplicate-method handling (TAILS168C item 1): two areas that register the
/// same test-method name used to die at startup with a bare "Runtime error 217"; the registry now refuses
/// the second registration with a message that names the method and every unit declaring it.</summary>
/// <remarks>New contract, no PowerShell twin. Category selftest. The startup path (TC4Registry.Add) prints
/// that same message to stderr and halts; the tests drive the non-halting TryAdd.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Carries a uniquely named method so the RTTI unit lookup has one known declaring unit.</summary>
  TDLRegistryDupProbe = class
  public
    /// <summary>Probe method; never called.</summary>
    procedure SelfTestDupProbeMethod;
  end;

  /// <summary>Duplicate test-method registration.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLRegistryDuplicateTest = class
  public
    /// <summary>The second TryAdd of one method name is refused and the first ids survive.</summary>
    [Test] procedure SecondRegistrationIsRefused;
    /// <summary>The refusal text names the method and both units.</summary>
    [Test] procedure MessageNamesMethodAndBothUnits;
    /// <summary>The RTTI lookup finds this unit as the declarer of the probe method.</summary>
    [Test] procedure UnitLookupFindsDeclaringUnit;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common;

procedure TDLRegistryDupProbe.SelfTestDupProbeMethod;
begin
  // intentionally empty: only its RTTI is looked up
end;

procedure TDLRegistryDuplicateTest.SecondRegistrationIsRefused;
begin
  var Err: string;
  Assert.IsTrue(TC4Registry.TryAdd('SelfTestDupMethodA', ['a1'], Err), 'first registration accepted');
  Assert.IsFalse(TC4Registry.TryAdd('SelfTestDupMethodA', ['b1', 'b2'], Err), 'second registration refused');
  Assert.IsTrue(Err.Contains('SelfTestDupMethodA'), 'message names the method: ' + Err);
  Assert.AreEqual(1, Length(TC4Registry.Ids('SelfTestDupMethodA')), 'first ids survive');
end;

procedure TDLRegistryDuplicateTest.MessageNamesMethodAndBothUnits;
begin
  var Msg: string:= TC4Registry.DuplicateMessage('SelfTestDupMethodB', ['DLT.Area1.One', 'DLT.Area2.Two']);
  Assert.IsTrue(Msg.Contains('SelfTestDupMethodB'), 'method named: ' + Msg);
  Assert.IsTrue(Msg.Contains('DLT.Area1.One'), 'first unit named: ' + Msg);
  Assert.IsTrue(Msg.Contains('DLT.Area2.Two'), 'second unit named: ' + Msg);
end;

procedure TDLRegistryDuplicateTest.UnitLookupFindsDeclaringUnit;
begin
  var Units: TArray<string>:= TC4Registry.UnitsDeclaring('SelfTestDupProbeMethod');
  Assert.AreEqual(1, Length(Units), 'exactly one declaring unit');
  Assert.AreEqual('DLT.SelfTest.RegistryDuplicate', Units[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLRegistryDuplicateTest);

end.
