unit DLT.V210parwalk.HeapPool;

/// <summary>The memory manager of the walk with workers (src\cli\DRagLint.CLI.HeapMM.pas) asks for every block whether it belongs to its pool, also for blocks
/// of the process heap below the pool. Windows chooses both places, so a run of the engine meets that case only by chance; here it is asked directly.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The borders of the pool.</summary>
  [TestFixture]
  [Category('v210parwalk')]
  TDLV210parwalkHeapPoolTest = class
  public
    /// <summary>Below, first, last, behind the pool, the highest address, and no pool at all. Before the repair in 2.11 the first two ended with an integer overflow.</summary>
    [Test]
    [TestCase('far below', '65536,False')]
    [TestCase('one below', '2199023255551,False')]
    [TestCase('first', '2199023255552,True')]
    [TestCase('last', '2267742732287,True')]
    [TestCase('behind', '2267742732288,False')]
    [TestCase('highest', '18446744073709551615,False')]
    procedure Borders(const pAddress: string; pWant: Boolean);
    /// <summary>Without a pool every block belongs to the heap.</summary>
    [Test] procedure NoPool;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.CLI.HeapMM;

const
  START = UInt64(1) shl 41;
  STOP  = START + UInt64(1) shl 36;
  SOME_BLOCK = 65_536;

procedure TDLV210parwalkHeapPoolTest.Borders(const pAddress: string; pWant: Boolean);
begin
  Assert.AreEqual(pWant, AddressWithin(NativeUInt(StrToUInt64(pAddress)), NativeUInt(START), NativeUInt(STOP)));
end;

procedure TDLV210parwalkHeapPoolTest.NoPool;
begin
  Assert.IsFalse(AddressWithin(SOME_BLOCK, 0, 0));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210parwalkHeapPoolTest);

end.
