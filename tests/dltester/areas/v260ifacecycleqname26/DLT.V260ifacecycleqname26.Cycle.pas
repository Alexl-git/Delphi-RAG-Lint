unit DLT.V260ifacecycleqname26.Cycle;

/// <summary>2.6 IFACECYCLEQNAME26: interface-reference-cycle tells classes apart by unit, so two units that declare
/// the same class name both report their cycle, and it reports a cycle of three or more classes once, at the class
/// with the lowest name.</summary>
/// <remarks>One scratch fixture (fx\), indexed by the engine under test into a scratch DB; lint-all --json once.
/// Silent shapes: a ring with one [weak] field, an open chain, a same-named interface of a unit that is not used.
/// Category v260ifacecycleqname26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Same-named classes and rings longer than a pair, with silent controls.</summary>
  [TestFixture]  // dl:ok middle-man@e3d9 -- REVIEWED 2026-12-23 IFACECYCLEQNAME26: DLTester house shape (TC4Rec recorder + TestCaseProvider), the fixture forwards to the recorder by design
  [Category('v260ifacecycleqname26')]
  TDLTV260ifacecycleqname26CycleTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes it and lints it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260ifacecycleqname26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

const
  CRLF      = #13#10;
  C_RULE    = 'interface-reference-cycle';
  C_INDEXED = 'index exits 0';
  C_DUP     = 'dup_class: TLink of uDupA and TLink of uDupB each report their pair';
  C_TWIN    = 'twin_units: two units with the same class and interface names report one pair each, none across';
  C_PAIR    = 'pair_ctl: the pair message and place are unchanged';
  C_TRI     = 'tri: a ring of three is reported once, at the lowest name, in holding order';
  C_QUAD    = 'quad_units: a ring of four over two units is reported once';
  C_BOTH    = 'pair_and_ring: a pair and the ring that shares its edge are two findings';
  C_WEAK    = 'tri_weak: one [weak] field opens the ring';
  C_CHAIN   = 'chain: a chain that does not close is silent';
  C_DECOY   = 'decoy: a same-named interface of an unused unit adds no pair';

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + CRLF;  // dl:ok concat-in-loop@cde3 -- REVIEWED 2026-12-23 IFACECYCLEQNAME26: joins a handful of fixture lines
end;

/// <summary>An interface declaration line.</summary>
function Intf(const pName: string): string;
begin
  Result:= '  ' + pName + ' = interface end;';
end;

/// <summary>A one-line class pName that implements pImpl and holds pHeld in a field (pAttr goes before the field name).</summary>
function Cls(const pName, pImpl, pHeld: string; const pAttr: string = ''): string;  // dl:ok primitive-obsession@84e9 -- REVIEWED 2026-12-23 IFACECYCLEQNAME26: test helper that writes one source line
begin
  Result:= '  ' + pName + ' = class(TInterfacedObject, ' + pImpl + ') private ' + pAttr + 'FRef: ' + pHeld + '; end;';
end;

/// <summary>A unit pName with an optional uses clause and one type section.</summary>
function UnitSrc(const pName, pUses: string; const pTypes: array of string): string;
begin
  Result:= Src(['unit ' + pName + ';', 'interface', if pUses = '' then '' else 'uses ' + pUses + ';', 'type']) + Src(pTypes)
    + Src(['implementation', 'end.']);
end;

procedure TDLTV260ifacecycleqname26CycleTest.SetupFixture;
var
  Fx : TC4Fx           ;
  All: TArray<TT4bFind>;

  { count, lines and messages of the findings in pFile }
  function Show(const pFile: string): string;
  begin
    Result:= '';
    for var Fd: TT4bFind in TT4b.InFile(All, pFile) do
      Result:= Result + IntToStr(Fd.StartLine) + ':' + Fd.Msg + ' | ';
  end;

  { exactly one finding in pFile, at pLine, whose message holds pText }
  function One(const pFile: string; pLine: Integer; const pText: string): Boolean;
  begin
    var Hits: TArray<TT4bFind>:= TT4b.InFile(All, pFile);
    Result:= (Length(Hits) = 1) and (Hits[0].StartLine = pLine) and Hits[0].Msg.Contains(pText);
  end;

begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('v260ifacecycleqname26');
  try
    { line 1 unit, 2 interface, 3 uses or empty, 4 type, 5.. the type lines }
    Fx.Put('fx\uDupA.pas', UnitSrc('uDupA', '', [Intf('ILinkA'), Intf('IKidA'), Cls('TLink', 'ILinkA', 'IKidA'), Cls('TPartA', 'IKidA', 'ILinkA')]));
    Fx.Put('fx\uDupB.pas', UnitSrc('uDupB', '', [Intf('ILinkB'), Intf('IKidB'), Cls('TLink', 'ILinkB', 'IKidB'), Cls('TPartB', 'IKidB', 'ILinkB')]));
    Fx.Put('fx\uTwinA.pas', UnitSrc('uTwinA', '', [Intf('INode'), Intf('ILeaf'), Cls('TNode', 'INode', 'ILeaf'), Cls('TLeaf', 'ILeaf', 'INode')]));
    Fx.Put('fx\uTwinB.pas', UnitSrc('uTwinB', '', [Intf('INode'), Intf('ILeaf'), Cls('TNode', 'INode', 'ILeaf'), Cls('TLeaf', 'ILeaf', 'INode')]));
    Fx.Put('fx\uTri.pas', UnitSrc('uTri', '', [Intf('ITriC'), Intf('ITriA'), Intf('ITriB'),
      Cls('TTriC', 'ITriC', 'ITriA'), Cls('TTriA', 'ITriA', 'ITriB'), Cls('TTriB', 'ITriB', 'ITriC')]));
    Fx.Put('fx\uQuadI.pas', UnitSrc('uQuadI', '', [Intf('IQ1'), Intf('IQ2'), Intf('IQ3'), Intf('IQ4')]));
    Fx.Put('fx\uQuad1.pas', UnitSrc('uQuad1', 'uQuadI', [Cls('TQuad3', 'IQ3', 'IQ4'), Cls('TQuad1', 'IQ1', 'IQ2')]));
    Fx.Put('fx\uQuad2.pas', UnitSrc('uQuad2', 'uQuadI', [Cls('TQuad2', 'IQ2', 'IQ3'), Cls('TQuad4', 'IQ4', 'IQ1')]));
    { TBothA <-> TBothB, and TBothA -> TBothB -> TBothC -> TBothA }
    Fx.Put('fx\uBoth.pas', UnitSrc('uBoth', '', [Intf('IBothA'), Intf('IBothB'), Intf('IBothC'),
      Cls('TBothA', 'IBothA', 'IBothB'), Cls('TBothB', 'IBothB', 'IBothA; FNext: IBothC'), Cls('TBothC', 'IBothC', 'IBothA')]));
    Fx.Put('fx\uTriWeak.pas', UnitSrc('uTriWeak', '', [Intf('IWkA'), Intf('IWkB'), Intf('IWkC'),
      Cls('TWkA', 'IWkA', 'IWkB'), Cls('TWkB', 'IWkB', 'IWkC'), Cls('TWkC', 'IWkC', 'IWkA', '[weak] ')]));
    Fx.Put('fx\uChain.pas', UnitSrc('uChain', '', [Intf('IChA'), Intf('IChB'), Intf('IChC'),
      Cls('TChA', 'IChA', 'IChB'), Cls('TChB', 'IChB', 'IChC'), '  TChC = class(TInterfacedObject, IChC) end;']));
    { TBack holds the ICrs of uCrsI; TDecoy implements uDecoy's own ICrs }
    Fx.Put('fx\uCrsI.pas', UnitSrc('uCrsI', '', [Intf('ICrs'), Intf('IBack')]));
    Fx.Put('fx\uBack.pas', UnitSrc('uBack', 'uCrsI', [Cls('TBack', 'IBack', 'ICrs')]));
    Fx.Put('fx\uCrs.pas', UnitSrc('uCrs', 'uCrsI', [Cls('TCrs', 'ICrs', 'IBack')]));
    Fx.Put('fx\uDecoy.pas', UnitSrc('uDecoy', 'uCrsI', [Intf('ICrs'), Cls('TADecoy', 'ICrs', 'IBack')]));

    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]);
    FRec.Add(C_INDEXED, Ix.ExitCode = 0, Copy(Ix.StdOut + Ix.StdErr, 1, 300));
    All:= TT4b.LintAll(Fx, Fx.Db, C_RULE);

    FRec.Add(C_DUP, One('uDupA.pas', 7, 'cycle: TLink and TPartA each') and One('uDupB.pas', 7, 'cycle: TLink and TPartB each'),
      Show('uDupA.pas') + Show('uDupB.pas'));
    FRec.Add(C_TWIN, One('uTwinA.pas', 8, 'cycle: TLeaf and TNode each') and One('uTwinB.pas', 8, 'cycle: TLeaf and TNode each'),
      Show('uTwinA.pas') + Show('uTwinB.pas'));
    FRec.Add(C_PAIR, One('uBack.pas', 5, 'Interface reference cycle: TBack and TCrs each hold an interface the other implements -- under ARC this leaks; '
      + 'mark one side''s field [weak] or [unsafe]'), Show('uBack.pas'));
    FRec.Add(C_TRI, One('uTri.pas', 9, 'cycle: TTriA -> TTriB -> TTriC -> TTriA:'), Show('uTri.pas'));
    FRec.Add(C_QUAD, One('uQuad1.pas', 6, 'cycle: TQuad1 -> TQuad2 -> TQuad3 -> TQuad4 -> TQuad1:') and (Show('uQuad2.pas') = ''),
      Show('uQuad1.pas') + Show('uQuad2.pas'));
    var Both: string:= Show('uBoth.pas');
    FRec.Add(C_BOTH, (Length(TT4b.InFile(All, 'uBoth.pas')) = 2) and Both.Contains('8:Interface reference cycle: TBothA and TBothB each')
      and Both.Contains('8:Interface reference cycle: TBothA -> TBothB -> TBothC -> TBothA:'), Both);
    FRec.Add(C_WEAK, Show('uTriWeak.pas') = '', Show('uTriWeak.pas'));
    FRec.Add(C_CHAIN, Show('uChain.pas') = '', Show('uChain.pas'));
    FRec.Add(C_DECOY, Show('uDecoy.pas') = '', Show('uDecoy.pas'));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260ifacecycleqname26CycleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260ifacecycleqname26CycleTest.V260ifacecycleqname26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260ifacecycleqname26Check', [C_INDEXED, C_DUP, C_TWIN, C_PAIR, C_TRI, C_QUAD, C_BOTH, C_WEAK, C_CHAIN, C_DECOY]);
  TDUnitX.RegisterTestFixture(TDLTV260ifacecycleqname26CycleTest);

end.