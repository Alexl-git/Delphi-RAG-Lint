unit DLT.Doc1.NoFabricatedCallers;

/// <summary>Called from: never names a caller that constructs a different class; unresolved sites are marked uncertain and an unanchored ambiguous name claims no callers (run_doc_no_fabricated_callers.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_no_fabricated_callers.ps1 (7 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>Called from: never names a caller that constructs a different class; unresolved sites are marked uncertain and an unanchored ambiguous name claims no callers (run_doc_no_fabricated_callers.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1NoFabricatedCallersTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FEdges: string;
    FMaker: string;
    FLonely: string;
    FPoke: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>RESOLVED: TMaker.Create has a real call edge (type-name receiver).</summary>
    [Test] procedure MakerCreateHasEdge;
    /// <summary>TMaker.Create lists MakerHost, its one real caller.</summary>
    [Test] procedure MakerListsMakerHost;
    /// <summary>NOT fabricated: OtherHost (constructs a different class) is absent.</summary>
    [Test] procedure OtherHostAbsent;
    /// <summary>if ThirdHost appears at all it is MARKED uncertain, never plain.</summary>
    [Test] procedure ThirdHostMarkedIfPresent;
    /// <summary>UNANCHORED + ambiguous name: claims NO callers at all.</summary>
    [Test] procedure LonelyClaimsNoCallers;
    /// <summary>CONTROL: ambiguous Poke does not claim the OTHER Poke's call site.</summary>
    [Test] procedure PokeNotOtherSite;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir;

const
  SOURCE =
    'unit fab;' + #10 +
    'interface' + #10 +
    'type' + #10 +
    '  TMaker = class' + #10 +
    '  public' + #10 +
    '    constructor Create(const AName: string);' + #10 +
    '    procedure Poke;' + #10 +
    '  end;' + #10 +
    '  TOther = class' + #10 +
    '  public' + #10 +
    '    { Takes an argument ON PURPOSE. The unresolved-name bucket collects CALL-SITE' + #10 +
    '      refs only, and a parenthesis-less `TOther.Create;` is parsed as a' + #10 +
    '      member-access rather than a call -- so a decoy without arguments generates' + #10 +
    '      no ref at all and quietly fails to reproduce the bug it exists to catch. }' + #10 +
    '    constructor Create(const AId: Integer);' + #10 +
    '  end;' + #10 +
    '  TWidget = class' + #10 +
    '  public' + #10 +
    '    procedure Poke;' + #10 +
    '  end;' + #10 +
    '  { Constructed NOWHERE. With no resolved caller its list would be uniformly' + #10 +
    '    uncertain -- the exact shape that rendered 107 unmarked guesses. }' + #10 +
    '  TLonely = class' + #10 +
    '  public' + #10 +
    '    constructor Create(const AZ: string);' + #10 +
    '  end;' + #10 +
    'procedure MakerHost;' + #10 +
    'procedure OtherHost;' + #10 +
    'procedure ThirdHost;' + #10 +
    'implementation' + #10 +
    'constructor TMaker.Create(const AName: string);' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    'procedure TMaker.Poke;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    'constructor TOther.Create(const AId: Integer);' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    'constructor TLonely.Create(const AZ: string);' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    'procedure TWidget.Poke;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    '{ The ONLY construction of TMaker in this unit. }' + #10 +
    'procedure MakerHost;' + #10 +
    'var' + #10 +
    '  M: TMaker;' + #10 +
    'begin' + #10 +
    '  M:= TMaker.Create(''x'');' + #10 +
    '  M.Free;' + #10 +
    'end;' + #10 +
    '{ Constructs something ELSE. Must never be listed as a caller of TMaker.Create. }' + #10 +
    'procedure OtherHost;' + #10 +
    'var' + #10 +
    '  O: TOther;' + #10 +
    'begin' + #10 +
    '  O:= TOther.Create(7);' + #10 +
    '  O.Free;' + #10 +
    'end;' + #10 +
    '{ Constructs an RTL type the index does not hold -- an UNRESOLVED `Create(` site,' + #10 +
    '  which is precisely the kind the name bucket used to hand to every constructor. }' + #10 +
    'procedure ThirdHost;' + #10 +
    'var' + #10 +
    '  L: TStringList;' + #10 +
    'begin' + #10 +
    '  L:= TStringList.Create(True);' + #10 +
    '  L.Free;' + #10 +
    'end;' + #10 +
    'end.' + #10;

  function CalledFrom(const pDb, pWork, pQname: string): string;
  begin
    Result:= '';
    for var L: string in TD1.Lines(TD1.Spawn(['document', '--qname', pQname, '--db', pDb], pWork).StdOut) do
      if TD1.M(L, '^\s*///') and TD1.M(L, 'Called from:') then
        Exit(L.Trim);
  end;

procedure TDLDoc1NoFabricatedCallersTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('fabcallers', Dir);
  var Db: string:= FWork + '\f.sqlite';
  TD1.Put(Dir + '\fab.pas', SOURCE);
  FIdxRc:= TD1.Idx(Dir, Db, FWork);
  FEdges:= TD1.Spawn(['dump-call-edges', '--db', Db], FWork).StdOut;
  FMaker:= CalledFrom(Db, FWork, 'fab.TMaker.Create');
  FLonely:= CalledFrom(Db, FWork, 'fab.TLonely.Create');
  FPoke:= CalledFrom(Db, FWork, 'fab.TWidget.Poke');
end;

procedure TDLDoc1NoFabricatedCallersTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1NoFabricatedCallersTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1NoFabricatedCallersTest.MakerCreateHasEdge;
begin
  Assert.IsTrue(TD1.M(FEdges, 'fab\.TMaker\.Create'), FEdges);
end;

procedure TDLDoc1NoFabricatedCallersTest.MakerListsMakerHost;
begin
  Assert.IsTrue(TD1.M(FMaker, 'fab\.MakerHost'), FMaker);
end;

procedure TDLDoc1NoFabricatedCallersTest.OtherHostAbsent;
begin
  Assert.IsFalse(TD1.M(FMaker, 'fab\.OtherHost'), FMaker);
end;

procedure TDLDoc1NoFabricatedCallersTest.ThirdHostMarkedIfPresent;
begin
  Assert.IsTrue((not TD1.M(FMaker, 'fab\.ThirdHost')) or TD1.M(FMaker, 'fab\.ThirdHost \(fab\.pas\) \?'), FMaker);
end;

procedure TDLDoc1NoFabricatedCallersTest.LonelyClaimsNoCallers;
begin
  Assert.AreEqual('', FLonely, FLonely);
end;

procedure TDLDoc1NoFabricatedCallersTest.PokeNotOtherSite;
begin
  Assert.IsFalse(TD1.M(FPoke, 'fab\.MakerHost'), FPoke);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1NoFabricatedCallersTest);

end.
