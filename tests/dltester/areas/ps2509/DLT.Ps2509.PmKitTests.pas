unit DLT.Ps2509.PmKitTests;

/// <summary>The kit of the data-module tests says at set-up that engine and modules are of different versions, instead of one failure per check.</summary>
/// <remarks>2.6: modules of 2.5.0 beside an engine 2.6.0 gave 45 failures that spoke of missing files and exit codes. Category ps2509.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Version check of TPmKit.</summary>
  [TestFixture]
  [Category('ps2509')]
  TDLTPs2509PmKitTest = class
  public
    /// <summary>A module refused for its version is named with both versions. Controls: a usable module, and one refused for another reason, are not.</summary>
    [Test] procedure MismatchNamesBothVersions;
    /// <summary>A fixture with modules of another version gets one failure and skips; with modules of its own version it runs.</summary>
    [Test] procedure MismatchIsOneFailure;
  end;

implementation

uses
  System.SysUtils,
  DLT.Ps2509.PmKit,
  DLT.T2c4.Common;

const
  OUTPUT = 'data: 3 module(s) found (engine 2.7.0)'#13#10 +
    '  csv        installed    2.7.0  protocol 1..1 rev 0  64-bit  caps a  C:\x\dl-data-csv.exe  [ok]'#13#10 +
    '  fake       installed    UNUSABLE E_MODULE_VERSION: module version 2.5.0, engine 2.7.0: an installed module ships with its engine  C:\x\f.exe'#13#10 +
    '  excel      installed    UNUSABLE E_TIMEOUT: module version unknown  C:\x\e.exe'#13#10;

procedure TDLTPs2509PmKitTest.MismatchNamesBothVersions;
begin
  Assert.AreEqual('fake: module version 2.5.0, engine 2.7.0', TPmKit.VersionMismatch(OUTPUT));
  Assert.AreEqual('', TPmKit.VersionMismatch('data: 0 module(s) found (engine 2.7.0)'), 'control: nothing refused');
end;

procedure TDLTPs2509PmKitTest.MismatchIsOneFailure;
begin
  var Kit: TPmKit:= TPmKit.Create('ps2509kit');
  var Rec: TC4Rec:= TC4Rec.Create;
  try
    if Kit.Missing <> '' then Assert.Pass('SKIP: needs an engine and the fake + csv modules; missing:' + Kit.Missing);
    Assert.IsFalse(Kit.Unusable(Rec, ['a', 'b', 'c']), 'control: engine and modules of this checkout fit; a failure here says the modules must be rebuilt (DLBattery.exe prepare)');
    Kit.TakeModules(OUTPUT);
    Assert.IsTrue(Kit.Unusable(Rec, ['a', 'b', 'c']));
    var Failed: string;
    Assert.AreEqual(1, Rec.Failures(Failed), 'one failure for the whole fixture; ' + Failed);
    Assert.IsTrue(Failed.Contains('a') and Failed.Contains('module version 2.5.0, engine 2.7.0'), 'it names both versions; ' + Failed);
    Assert.AreEqual(3, Rec.Count, 'the others are booked as skips');
  finally
    Rec.Free;
    Kit.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTPs2509PmKitTest);

end.