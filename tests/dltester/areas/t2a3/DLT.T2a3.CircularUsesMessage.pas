unit DLT.T2a3.CircularUsesMessage;

/// <summary>circular-uses gives advice that MATCHES the cycle: an implementation-section cycle says it already
/// routes through an implementation uses, an interface-only cycle keeps the original advice, and a DOTTED
/// un-indexed unit does not resolve by its last segment while a bare name still does (stem control).</summary>
/// <remarks>Twin of tests\autotest\run_circular_uses_message.ps1 (8 checks -> 8 tests, same expectations).
/// Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_circular_uses_message.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CircularUsesMessageTest = class
  strict private
    FWork: string;
    FImpl: string;
    FIntf: string;
    FDotted: string;
    FBare: string;
    function CycleMessage(const pName: string): string;
    procedure Unit2(const pDir, pName: string; const pIntfUses, pImplUses: string);
  public
    /// <summary>Builds the four fixtures, indexes each and reads its circular-uses output once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A DOTTED un-indexed library unit creates NO edge, so no cycle.</summary>
    [Test] procedure DottedUnitCreatesNoEdge;
    /// <summary>CONTROL: a bare `uses SQLite` still resolves by stem, so the cycle IS reported.</summary>
    [Test] procedure BareUnitResolvesByStem;
    /// <summary>CONTROL: the implementation-section cycle IS reported.</summary>
    [Test] procedure ImplCycleReported;
    /// <summary>CONTROL: the interface-section cycle IS reported.</summary>
    [Test] procedure IntfCycleReported;
    /// <summary>The impl cycle says it already routes through an implementation uses.</summary>
    [Test] procedure ImplSaysAlreadyRoutes;
    /// <summary>The impl cycle does NOT repeat the advice already taken.</summary>
    [Test] procedure ImplDoesNotRepeatAdvice;
    /// <summary>The interface-only cycle keeps the original advice.</summary>
    [Test] procedure IntfKeepsOriginalAdvice;
    /// <summary>The interface-only cycle does NOT claim it already routes through implementation.</summary>
    [Test] procedure IntfDoesNotClaimImplementation;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2a3.Util,
  DLT.WorkDir;

procedure TDLT2a3CircularUsesMessageTest.Unit2(const pDir, pName: string; const pIntfUses, pImplUses: string);
var
  L: TArray<string>;
begin
  L:= ['unit ' + pName + ';', '', 'interface', ''];
  if pIntfUses <> '' then
    L:= L + ['uses', '  ' + pIntfUses + ';', ''];
  L:= L + ['type', '  T' + pName.Replace('.', '') + ' = class', '  end;', '', 'implementation', ''];
  if pImplUses <> '' then
    L:= L + ['uses', '  ' + pImplUses + ';', ''];
  L:= L + ['end.'];
  TT2a3.Put(TPath.Combine(pDir, pName + '.pas'), L);
end;

function TDLT2a3CircularUsesMessageTest.CycleMessage(const pName: string): string;
begin
  var C: Integer;
  var Db: string:= TPath.Combine(FWork, pName + '.sqlite');
  TT2a3.Verb(['index', TPath.Combine(FWork, pName), '--db', Db], FWork, C);
  Result:= TT2a3.Verb(['lint-project', '--db', Db, '--rule', 'circular-uses'], FWork, C);
end;

procedure TDLT2a3CircularUsesMessageTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-cycmsg');
  // IMPL: uA interface-uses uB, uB's back-edge to uA is in its IMPLEMENTATION uses (legal Delphi).
  Unit2(TPath.Combine(FWork, 'impl'), 'uA', 'uB', '');
  Unit2(TPath.Combine(FWork, 'impl'), 'uB', '', 'uA');
  // INTF: both edges are interface uses (not legal Delphi; the linter parses, it does not compile).
  Unit2(TPath.Combine(FWork, 'intf'), 'uC', 'uD', '');
  Unit2(TPath.Combine(FWork, 'intf'), 'uD', 'uC', '');
  // STEM fixtures: differ ONLY in whether the unresolved name carries a dot.
  Unit2(TPath.Combine(FWork, 'stemdotted'), 'Proj.Storage.SQLite', 'uE', '');
  Unit2(TPath.Combine(FWork, 'stemdotted'), 'uE', '', 'Vendor.Phys.SQLite');
  Unit2(TPath.Combine(FWork, 'stembare'), 'Proj.Storage.SQLite', 'uF', '');
  Unit2(TPath.Combine(FWork, 'stembare'), 'uF', '', 'SQLite');
  // A bare name binds through a unit scope of the PROJECT (A3-b): give both stem fixtures a program and a .dproj with DCC_Namespace.
  for var I: Integer:= 0 to 1 do
  begin
    var Dir: string:= TPath.Combine(FWork, if I = 0 then 'stemdotted' else 'stembare');
    var Mine: string:= (if I = 0 then 'uE' else 'uF');
    TT2a3.Put(TPath.Combine(Dir, 'Stem.dpr'), ['program Stem;', '', 'uses', '  ' + Mine + ' in ''' + Mine + '.pas'',',
      '  Proj.Storage.SQLite in ''Proj.Storage.SQLite.pas'';', '', 'begin', 'end.']);
    TT2a3.Put(TPath.Combine(Dir, 'Stem.dproj'), ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">',
      '  <PropertyGroup><MainSource>Stem.dpr</MainSource><DCC_Namespace>Proj.Storage;Vendor.Phys;System</DCC_Namespace></PropertyGroup>',
      '</Project>']);
  end;
  FImpl:= CycleMessage('impl');
  FIntf:= CycleMessage('intf');
  FDotted:= CycleMessage('stemdotted');
  FBare:= CycleMessage('stembare');
end;

procedure TDLT2a3CircularUsesMessageTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CircularUsesMessageTest.DottedUnitCreatesNoEdge;
begin
  Assert.IsFalse(TT2a3.Rx(FDotted, 'circular-uses'), 'out=' + FDotted);
end;

procedure TDLT2a3CircularUsesMessageTest.BareUnitResolvesByStem;
begin
  Assert.IsTrue(TT2a3.Rx(FBare, 'circular-uses'), 'out=' + FBare);
end;

procedure TDLT2a3CircularUsesMessageTest.ImplCycleReported;
begin
  Assert.IsTrue(TT2a3.Rx(FImpl, 'circular-uses'), 'out=' + FImpl);
end;

procedure TDLT2a3CircularUsesMessageTest.IntfCycleReported;
begin
  Assert.IsTrue(TT2a3.Rx(FIntf, 'circular-uses'), 'out=' + FIntf);
end;

procedure TDLT2a3CircularUsesMessageTest.ImplSaysAlreadyRoutes;
begin
  Assert.IsTrue(TT2a3.Rx(FImpl, 'already routes through an implementation-section uses'), 'out=' + FImpl);
end;

procedure TDLT2a3CircularUsesMessageTest.ImplDoesNotRepeatAdvice;
begin
  Assert.IsFalse(TT2a3.Rx(FImpl, 'extract shared code or move a use to the implementation section'), 'out=' + FImpl);
end;

procedure TDLT2a3CircularUsesMessageTest.IntfKeepsOriginalAdvice;
begin
  Assert.IsTrue(TT2a3.Rx(FIntf, 'extract shared code or move a use to the implementation section'), 'out=' + FIntf);
end;

procedure TDLT2a3CircularUsesMessageTest.IntfDoesNotClaimImplementation;
begin
  Assert.IsFalse(TT2a3.Rx(FIntf, 'already routes through an implementation-section uses'), 'out=' + FIntf);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CircularUsesMessageTest);

end.
