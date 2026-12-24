unit DLT.V260fpfix263.Packages;

/// <summary>2.6 FPFIX26-3: what a package gets through its `requires` clause. used-unit-not-resolvable is silent for a
/// unit a required package contains (also through that package's own requires), and speculative-generality is silent
/// for one interface per entity whose common ancestor interface sits in a required package.</summary>
/// <remarks>Fixture: Host.dpk requires Base.dpk (same folder) and Far.dpk (another folder, through the project group);
/// Base requires Deep.dpk. Other.dpk lies beside them and nobody requires it.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V260fpfix263.Kit;

type
  /// <summary>Both rules over the package Host, and the lookup itself.</summary>
  [TestFixture]
  [Category('v260fpfix263')]
  TDLV260RequiredPackages = class
  strict private
    FKit : TFixtureKit;
    FUses: string;
    FSpec: string;
    function Unresolved(const pUnit: string): Boolean;
    function Speculative(const pName: string): Boolean;
  public
    /// <summary>Writes and indexes the packages, runs both rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Units of a required package, a package it requires and a package of the group are silent.</summary>
    [Test] procedure RequiredPackageUnitsSilent;
    /// <summary>Control: a unit nobody has still fires.</summary>
    [Test] procedure UnknownUnitFires;
    /// <summary>Control: a unit of a package that nobody requires, and one named only in a comment of the
    /// contains clause, still fire.</summary>
    [Test] procedure UnitOfUnrequiredPackageFires;
    /// <summary>One interface per entity under a root interface of a required package is silent.</summary>
    [Test] procedure EntityPairsSilent;
    /// <summary>Control: a hand-written interface with one implementor fires.</summary>
    [Test] procedure PlainPairFires;
    /// <summary>Control: a common ancestor that no index and no required package declares proves nothing.</summary>
    [Test] procedure UnknownAncestorFires;
    /// <summary>FindType gives kind, heritage and file, and answers False for a forward-only or doubly declared name.</summary>
    [Test] procedure LookupFindsTypes;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Project.RequiredPackages;

procedure TDLV260RequiredPackages.SetupFixture;
begin
  FKit:= TFixtureKit.Create;
  FKit.PutProject('pk\Host.dproj', 'Host.dpk');
  FKit.Put('pk\Host.dpk', ['package Host;', 'requires', '  rtl, { Other, } Base,', '  Far;', 'contains', '  HostU in ''HostU.pas'';', 'end.']);
  FKit.Put('pk\Base.dpk', ['package Base;', 'requires', '  rtl, Deep;', 'contains',
    '  BaseIntf in ''..\shared\BaseIntf.pas'', // the contract', '  { CommentU in ''..\shared\CommentU.pas'', }',
    '  BaseTwin in ''..\shared\BaseTwin.pas'';', 'end.']);
  FKit.Put('pk\Deep.dpk', ['package Deep;', 'requires', '  rtl, Base;', 'contains', '  DeepU in ''..\shared\DeepU.pas'';', 'end.']);
  FKit.Put('pk\Other.dpk', ['package Other;', 'contains', '  OtherU in ''..\shared\OtherU.pas'';', 'end.']);
  FKit.Put('far\Far.dpk', ['package Far;', 'contains', '  FarU in ''FarU.pas'';', 'end.']);
  FKit.Put('All.groupproj', ['<Project>', '  <ItemGroup>', '    <Projects Include="pk\Host.dproj"/>', '    <Projects Include="far\Far.dproj"/>',
    '  </ItemGroup>', '</Project>']);
  FKit.Put('shared\BaseIntf.pas', ['unit BaseIntf;', 'interface', 'type', '  IEntity = interface;', '  IEntity = interface',
    '    [''{5B0E7C8B-92C0-4D0C-8D53-5B2C6A0D1F01}'']', '  end;', '  TEntityBase = class(TInterfacedObject,', '    IEntity)', '  end;',
    '  ITwin = interface', '  end;', '  IForwardOnly = interface;', 'implementation', 'end.']);
  FKit.Put('shared\BaseTwin.pas', ['unit BaseTwin;', 'interface', 'type', '  ITwin = interface', '  end;', 'implementation', 'end.']);
  FKit.Put('pk\HostU.pas', ['unit HostU;', 'interface', 'uses', '  System.SysUtils, BaseIntf, DeepU, FarU, OtherU, CommentU, NoSuchUnit;', 'type',
    '  IOrder = interface(IEntity)', '  end;', '  TOrder = class(TInterfacedObject, IOrder)', '  end;',
    '  ICustomer = interface(IEntity)', '  end;', '  TCustomer = class(TInterfacedObject, ICustomer)', '  end;',
    '  IPlain = interface', '  end;', '  TPlain = class(TInterfacedObject, IPlain)', '  end;',
    '  IGhostA = interface(INowhere)', '  end;', '  TGhostA = class(TInterfacedObject, IGhostA)', '  end;',
    '  IGhostB = interface(INowhere)', '  end;', '  TGhostB = class(TInterfacedObject, IGhostB)', '  end;',
    'implementation', 'end.']);
  FKit.Index('pk\Host.dproj', 'Host');
  FUses:= FKit.Messages('Host', 'used-unit-not-resolvable');
  FSpec:= FKit.Messages('Host', 'speculative-generality');
end;

procedure TDLV260RequiredPackages.TearDownFixture;
begin
  FKit.Free;
end;

function TDLV260RequiredPackages.Unresolved(const pUnit: string): Boolean;
begin
  Result:= FUses.Contains('''' + pUnit + '''');
end;

function TDLV260RequiredPackages.Speculative(const pName: string): Boolean;
begin
  Result:= FSpec.Contains('HostU.' + pName + ' has');
end;

procedure TDLV260RequiredPackages.RequiredPackageUnitsSilent;
begin
  Assert.IsFalse(Unresolved('BaseIntf'), 'contained in Base: ' + FUses);
  Assert.IsFalse(Unresolved('DeepU'), 'contained in Deep, which Base requires: ' + FUses);
  Assert.IsFalse(Unresolved('FarU'), 'contained in Far, found through the group: ' + FUses);
end;

procedure TDLV260RequiredPackages.UnknownUnitFires;
begin
  Assert.IsTrue(Unresolved('NoSuchUnit'), FUses);
end;

procedure TDLV260RequiredPackages.UnitOfUnrequiredPackageFires;
begin
  Assert.IsTrue(Unresolved('OtherU'), 'Other is only named in a comment of requires: ' + FUses);
  Assert.IsTrue(Unresolved('CommentU'), 'only a comment of contains names it: ' + FUses);
end;

procedure TDLV260RequiredPackages.EntityPairsSilent;
begin
  Assert.IsFalse(Speculative('IOrder'), FSpec);
  Assert.IsFalse(Speculative('ICustomer'), FSpec);
end;

procedure TDLV260RequiredPackages.PlainPairFires;
begin
  Assert.IsTrue(Speculative('IPlain'), FSpec);
end;

procedure TDLV260RequiredPackages.UnknownAncestorFires;
begin
  Assert.IsTrue(Speculative('IGhostA'), FSpec);
end;

procedure TDLV260RequiredPackages.LookupFindsTypes;
begin
  var Packages: TRequiredPackages:= TRequiredPackages.Create(FKit.Path('pk\Host.dproj'));
  try
    var Found: TRequiredPackageType;
    Assert.IsTrue(Packages.FindType('tentitybase', Found), 'TEntityBase');
    Assert.AreEqual('class', Found.Kind);
    Assert.AreEqual('TInterfacedObject, IEntity', Found.Heritage);
    Assert.IsTrue(SameText(FKit.Path('shared\BaseIntf.pas'), Found.UnitFile), Found.UnitFile);
    Assert.IsTrue(Packages.FindType('IEntity', Found), 'a forward declaration does not hide the declaration');
    Assert.AreEqual('interface', Found.Kind);
    Assert.IsFalse(Packages.FindType('IForwardOnly', Found), 'forward declaration only');
    Assert.IsFalse(Packages.FindType('ITwin', Found), 'declared in two units');
  finally
    Packages.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260RequiredPackages);

end.
