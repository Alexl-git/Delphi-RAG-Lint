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
    { IFACECYCLEORDER25: the same cycle declared in two orders (Zeta first / Alpha first), in two units, reports at the lowest name }
    Fx.Put('fx\uOrdA.pas', Src(['unit uOrdA;', 'interface', 'type', '  IZetaA = interface', '  end;', '  IAlphaA = interface', '  end;',
      '  TZetaA = class(TInterfacedObject, IZetaA)', '  private', '    FA: IAlphaA;', '  end;',
      '  TAlphaA = class(TInterfacedObject, IAlphaA)', '  private', '    FZ: IZetaA;', '  end;',
      'implementation', 'end.']));
    Fx.Put('fx\uOrdB.pas', Src(['unit uOrdB;', 'interface', 'type', '  IZetaB = interface', '  end;', '  IAlphaB = interface', '  end;',
      '  TAlphaB = class(TInterfacedObject, IAlphaB)', '  private', '    FZ: IZetaB;', '  end;',
      '  TZetaB = class(TInterfacedObject, IZetaB)', '  private', '    FA: IAlphaB;', '  end;',
      'implementation', 'end.']));
    { uOrdC: two distinct cycles = two findings (control) }
    Fx.Put('fx\uOrdC.pas', Src(['unit uOrdC;', 'interface', 'type', '  IP1 = interface', '  end;', '  IQ1 = interface', '  end;', '  IP2 = interface', '  end;', '  IQ2 = interface', '  end;',
      '  TQ2 = class(TInterfacedObject, IQ2)', '  private', '    FP: IP2;', '  end;',
      '  TP2 = class(TInterfacedObject, IP2)', '  private', '    FQ: IQ2;', '  end;',
      '  TQ1 = class(TInterfacedObject, IQ1)', '  private', '    FP: IP1;', '  end;',
      '  TP1 = class(TInterfacedObject, IP1)', '  private', '    FQ: IQ1;', '  end;',
      'implementation', 'end.']));    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]);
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
    { 3 lint runs: the identical finding (file, line, message) each time; lowest name wins whatever the order }
    var Sig: string:= '';
    var Stable: Boolean:= True;
    for var Run: Integer:= 1 to 3 do
    begin
      var Ro: TArray<TT4bFind>:= TT4b.LintAll(Fx, Fx.Db, 'interface-reference-cycle');
      var Cur: string:= '';
      for var Fd: TT4bFind in Ro do
        if (Pos('uOrd', Fd.FilePath) > 0) then
          Cur:= Cur + ExtractFileName(Fd.FilePath) + ':' + IntToStr(Fd.StartLine) + ':' + Fd.Msg + '|';  // dl:ok concat-in-loop@cde3 -- REVIEWED 2026-12-23 IFACECYCLEORDER25: three findings
      if Run = 1 then Sig:= Cur else Stable:= Stable and (Cur = Sig);
    end;
    var OA: TArray<TT4bFind>:= TT4b.InFile(Cy, 'uOrdA.pas');
    var OB: TArray<TT4bFind>:= TT4b.InFile(Cy, 'uOrdB.pas');
    FRec.Add('order_a: one finding at TAlphaA (line 12), Alpha first in message', (Length(OA) = 1) and (OA[0].StartLine = 12) and (Pos('cycle: TAlphaA and TZetaA ', OA[0].Msg) > 0),
      'count=' + IntToStr(Length(OA)));
    FRec.Add('order_b: one finding at TAlphaB (line 8), Alpha first in message', (Length(OB) = 1) and (OB[0].StartLine = 8) and (Pos('cycle: TAlphaB and TZetaB ', OB[0].Msg) > 0),
      'count=' + IntToStr(Length(OB)));
    FRec.Add('stable_3_runs: identical file/line/message over 3 runs', Stable and (Sig <> ''), Sig);
    FRec.Add('two_cycles_two_findings: uOrdC.pas has 2', Length(TT4b.InFile(Cy, 'uOrdC.pas')) = 2,
      'count=' + IntToStr(Length(TT4b.InFile(Cy, 'uOrdC.pas'))));  finally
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
    'strong_cycle_ctl: one finding in uCtl.pas',
    'order_a: one finding at TAlphaA (line 12), Alpha first in message',
    'order_b: one finding at TAlphaB (line 8), Alpha first in message',
    'stable_3_runs: identical file/line/message over 3 runs',
    'two_cycles_two_findings: uOrdC.pas has 2']);
  TDUnitX.RegisterTestFixture(TDLTV250ifacecycle25CycleTest);

end.