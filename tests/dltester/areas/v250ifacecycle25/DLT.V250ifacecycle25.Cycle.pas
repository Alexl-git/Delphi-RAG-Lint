unit DLT.V250ifacecycle25.Cycle;

/// <summary>2.5 IFACECYCLE25: interface-reference-cycle. Two classes that each hold an interface the other
/// implements leak under ARC, unless the holding field is [weak] / [unsafe] (no strong reference). A same-interface wrapper chain
/// is NOT skipped (fail-closed: it cannot be told from a real cycle by type alone) and fires once. A real strong cycle (parent holds IChild, child holds IParent) still fires once.</summary>
/// <remarks>One scratch fixture (fx\), indexed by the engine under test into a scratch DB; lint-all --json once.
/// Control uCtl keeps the negative checks from passing vacuously. Category v250ifacecycle25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>interface-reference-cycle weak / unsafe / wrapper shapes and the strong-cycle control.</summary>
  [TestFixture]  // dl:ok middle-man@8b83 -- REVIEWED 2026-12-23 IFACECYCLE25: DLTester twin house shape (TC4Rec recorder + TestCaseProvider), the fixture forwards to the recorder by design
  [Category('v250ifacecycle25')]
  TDLTV250ifacecycle25CycleTest = class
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
    procedure V250ifacecycle25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

const
  CRLF = #13#10;

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + CRLF;  // dl:ok concat-in-loop@cde3 -- REVIEWED 2026-12-23 IFACECYCLE25: test helper joins a handful of fixture lines
end;

procedure TDLTV250ifacecycle25CycleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250ifacecycle25');
  try
    { uWeak: TOwner holds IKid, TKid holds a [weak] IOwner -- the back reference is not strong }
    Fx.Put('fx\uWeak.pas', Src(['unit uWeak;', 'interface', 'type', '  IOwner = interface', '  end;', '  IKid = interface', '  end;', // dl:ok repeated-string-literal@9370 -- REVIEWED 2026-12-23 IFACECYCLE25: fixture source lines written inline so each unit reads as Delphi
      '  TOwnerW = class(TInterfacedObject, IOwner)', '  private', '    FKid: IKid;', '  end;',
      '  TKidW = class(TInterfacedObject, IKid)', '  private', '    [weak] FOwner: IOwner;', '  end;',
      'implementation', 'end.']));
    { uUnsafe: the same with [unsafe] }
    Fx.Put('fx\uUnsafe.pas', Src(['unit uUnsafe;', 'interface', 'type', '  IOwnerU = interface', '  end;', '  IKidU = interface', '  end;',
      '  TOwnerU = class(TInterfacedObject, IOwnerU)', '  private', '    FKid: IKidU;', '  end;',
      '  TKidU = class(TInterfacedObject, IKidU)', '  private', '    [unsafe] FOwner: IOwnerU;', '  end;',
      'implementation', 'end.']));
    { uWrap: two wrappers of IStore, each holding the IStore it wraps -- NOT skipped (a decorator chain cannot be told from a real cycle by type alone): fires once (control) }
    Fx.Put('fx\uWrap.pas', Src(['unit uWrap;', 'interface', 'type', '  IStore = interface', '  end;',
      '  TLoggingStore = class(TInterfacedObject, IStore)', '  private', '    FInner: IStore;', '  end;',
      '  TCachingStore = class(TInterfacedObject, IStore)', '  private', '    FInner: IStore;', '  end;',
      'implementation', 'end.']));
    { uCtl: a real strong cycle (positive control) }
    Fx.Put('fx\uCtl.pas', Src(['unit uCtl;', 'interface', 'type', '  IParentC = interface', '  end;', '  IChildC = interface', '  end;',
      '  TParentC = class(TInterfacedObject, IParentC)', '  private', '    FKid: IChildC;', '  end;',
      '  TChildC = class(TInterfacedObject, IChildC)', '  private', '    FOwner: IParentC;', '  end;',
      'implementation', 'end.']));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]);
    FRec.Add('index exits 0', Ix.ExitCode = 0, Copy(Ix.StdOut + Ix.StdErr, 1, 300));
    var Cy: TArray<TT4bFind>:= TT4b.LintAll(Fx, Fx.Db, 'interface-reference-cycle');
    FRec.Add('weak_field_silent: no finding in uWeak.pas', Length(TT4b.InFile(Cy, 'uWeak.pas')) = 0,
      'count=' + IntToStr(Length(TT4b.InFile(Cy, 'uWeak.pas'))));
    FRec.Add('unsafe_field_silent: no finding in uUnsafe.pas', Length(TT4b.InFile(Cy, 'uUnsafe.pas')) = 0,
      'count=' + IntToStr(Length(TT4b.InFile(Cy, 'uUnsafe.pas'))));
    FRec.Add('wrapper_chain_fires: one finding in uWrap.pas', Length(TT4b.InFile(Cy, 'uWrap.pas')) = 1,
      'count=' + IntToStr(Length(TT4b.InFile(Cy, 'uWrap.pas'))));
    FRec.Add('strong_cycle_ctl: one finding in uCtl.pas', Length(TT4b.InFile(Cy, 'uCtl.pas')) = 1,
      'count=' + IntToStr(Length(TT4b.InFile(Cy, 'uCtl.pas'))));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250ifacecycle25CycleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250ifacecycle25CycleTest.V250ifacecycle25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250ifacecycle25Check', ['index exits 0',
    'weak_field_silent: no finding in uWeak.pas',
    'unsafe_field_silent: no finding in uUnsafe.pas',
    'wrapper_chain_fires: one finding in uWrap.pas',
    'strong_cycle_ctl: one finding in uCtl.pas']);
  TDUnitX.RegisterTestFixture(TDLTV250ifacecycle25CycleTest);

end.