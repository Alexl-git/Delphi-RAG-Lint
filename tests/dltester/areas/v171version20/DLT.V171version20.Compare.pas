unit DLT.V171version20.Compare;

/// <summary>2.0.0 (no suffix) sorts after every 1.x release in each version comparer of the product, and parses.</summary>
/// <remarks>Comparers: CompareDottedVersions (index stamps), CompareVersions / IsUpdateAvailable (the plugin's update check)
/// and CompareEngineVersions / ProbeCaseFor (the converter editor's engine check). The plugin and converter comparers read
/// the numbers only, so 2.0.0 and 2.0.0-alpha are equal there; the last test states that. Category v171version20.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The version comparers against 2.0.0.</summary>
  [TestFixture]
  [Category('v171version20')]
  TDLV171Version20CompareTest = class
  public
    /// <summary>CompareDottedVersions: 2.0.0 is newer than the older version, in both argument orders.</summary>
    /// <param name="pOlder">An older version text.</param>
    [Test]
    [TestCase('1.70.0-alpha', '1.70.0-alpha')]
    [TestCase('1.70.1-alpha', '1.70.1-alpha')]
    [TestCase('1.71.0-alpha', '1.71.0-alpha')]
    [TestCase('1.9.0-alpha', '1.9.0-alpha')]
    [TestCase('1.9.9', '1.9.9')]
    [TestCase('1.100.0', '1.100.0')]
    [TestCase('2.0.0-alpha', '2.0.0-alpha')]
    procedure IndexStampOrder(const pOlder: string);
    /// <summary>The plugin's update check offers v2.0.0 to the older version and never the reverse.</summary>
    /// <param name="pOlder">An older version text.</param>
    [Test]
    [TestCase('1.70.0-alpha', '1.70.0-alpha')]
    [TestCase('1.70.1-alpha', '1.70.1-alpha')]
    [TestCase('1.71.0-alpha', '1.71.0-alpha')]
    [TestCase('1.9.0-alpha', '1.9.0-alpha')]
    [TestCase('1.9.9', '1.9.9')]
    [TestCase('1.100.0', '1.100.0')]
    procedure PluginUpdateOrder(const pOlder: string);
    /// <summary>The converter editor reads the older version and 2.0.0 and orders them.</summary>
    /// <param name="pOlder">An older version text.</param>
    [Test]
    [TestCase('1.70.0-alpha', '1.70.0-alpha')]
    [TestCase('1.70.1-alpha', '1.70.1-alpha')]
    [TestCase('1.9.9', '1.9.9')]
    [TestCase('1.100.0', '1.100.0')]
    procedure ConverterOrder(const pOlder: string);
    /// <summary>`drag-lint 2.0.0` (the --version line) is read and passes the converter's minimum version.</summary>
    [Test] procedure ConverterAcceptsEngine200;
    /// <summary>The v= limb of a fingerprint without a suffix is read whole.</summary>
    [Test] procedure FingerprintLimbWithoutSuffix;
    /// <summary>Positive control: 2.0.0 is older than 2.0.1 and equal to itself in each comparer.</summary>
    [Test] procedure NewerAndEqualControls;
    /// <summary>The plugin compares numbers only: 2.0.0-alpha against 2.0.0 is "up to date".</summary>
    [Test] procedure PluginIgnoresTheSuffix;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Versions,
  DRagLint.CLI.LibraryReady,
  DragLint.Plugin.Updates,
  ConvRules.CapabilityProbe;

const
  V200 = '2.0.0';
  V201 = '2.0.1';

function EngineVersionOf(const pText: string): TEngineVersion;
begin
  Assert.IsTrue(TryParseEngineVersion(pText, Result), 'parses: ' + pText);
end;

procedure TDLV171Version20CompareTest.IndexStampOrder(const pOlder: string);
begin
  Assert.IsTrue(CompareDottedVersions(V200, pOlder) > 0, '2.0.0 > ' + pOlder);
  Assert.IsTrue(CompareDottedVersions(pOlder, V200) < 0, pOlder + ' < 2.0.0');
end;

procedure TDLV171Version20CompareTest.PluginUpdateOrder(const pOlder: string);
var
  Why: string;
begin
  Assert.IsTrue(CompareVersions('v' + V200, 'v' + pOlder) > 0, '2.0.0 > ' + pOlder);
  Assert.IsTrue(IsUpdateAvailable('v' + V200, 'v' + pOlder, Why), '2.0.0 is offered: ' + Why);
  Assert.IsFalse(IsUpdateAvailable('v' + pOlder, 'v' + V200, Why), 'a 2.0.0 install is not sent back');
  Assert.Contains(Why, 'ahead of the latest release');
end;

procedure TDLV171Version20CompareTest.ConverterOrder(const pOlder: string);
begin
  Assert.IsTrue(CompareEngineVersions(EngineVersionOf(V200), EngineVersionOf(pOlder)) > 0, '2.0.0 > ' + pOlder);
end;

procedure TDLV171Version20CompareTest.ConverterAcceptsEngine200;
begin
  Assert.AreEqual(V200, EngineVersionText('drag-lint ' + V200 + sLineBreak));
  Assert.IsTrue(ProbeCaseFor(V200) = pcVersionOk, '2.0.0 passes the minimum');
  Assert.IsTrue(ProbeCaseFor('1.28.2') = pcVersionTooOld, 'POSITIVE CONTROL: 1.28.2 does not');
end;

procedure TDLV171Version20CompareTest.FingerprintLimbWithoutSuffix;
begin
  Assert.AreEqual(V200, FingerprintLimbValue('v=2.0.0;schema=30;pp=1;plat=win64', 'v='));
end;

procedure TDLV171Version20CompareTest.NewerAndEqualControls;
var
  Why: string;
begin
  Assert.IsTrue(CompareDottedVersions(V200, V201) < 0);
  Assert.AreEqual(0, CompareDottedVersions(V200, V200));
  Assert.IsTrue(IsUpdateAvailable('v' + V201, 'v' + V200, Why), Why);
  Assert.IsFalse(IsUpdateAvailable('v' + V200, 'v' + V200, Why), Why);
  Assert.Contains(Why, 'up to date');
  Assert.IsTrue(CompareEngineVersions(EngineVersionOf(V200), EngineVersionOf(V201)) < 0);
end;

procedure TDLV171Version20CompareTest.PluginIgnoresTheSuffix;
var
  Why: string;
begin
  Assert.IsFalse(IsUpdateAvailable('v' + V200, 'v2.0.0-alpha', Why), Why);
  Assert.Contains(Why, 'up to date');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171Version20CompareTest);

end.
