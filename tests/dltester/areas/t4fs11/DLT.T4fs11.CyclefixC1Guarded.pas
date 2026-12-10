unit DLT.T4fs11.CyclefixC1Guarded;

/// <summary>Twin of run_cyclefix_c1_guarded.ps1 (plan 2026-10-25 C1 rest, `receiver-unknown` when `is`-guarded, and the C9 plan wording; DTEST4F slice 11, 1.68/1.69, under the parity gate): recipe R2 casts a receiver whose static type it cannot tell (GetOwner as TX, TX(GetOwner).M) through the IInterface ancestor when an `X is TX` test on the same receiver text precedes the cast inside the same routine. Every case is tests\fixtures\cyclefix\memberwrite without its `with`-body write (the clean pair, positive control pc0) edited in DemoUIConnect.pas: ACCEPTED guardedas, guardedcast, unguardedas (raise-preserving helper AsDemoGagePortSurface), REFUSED guardelsewhere (receiver-unknown naming the missing guard), C9 WORDING keptgetter (the hand-over step says the getter is reused), kg2 the clean pair carries no such clause; s0 the library copy and z1 the real library DBs unchanged (size + mtime).</summary>
/// <remarks>Twin of run_cyclefix_c1_guarded.ps1, check for check (13 labels; the three accepted cases print a0 / a1 each). `cycles --plan` reads class ancestry from the ONE scratch copy of the platform library DB (TS11Lib.Path); z1 compares the stat stamp of the real library DBs before and after, reading directory entries only. Without the library the twin SKIPs exactly as the runner does. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_c1_guarded.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CyclefixC1GuardedTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GuardedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s5b.Common,
  DLT.T4fs11.Common;

const
  LF = #10;
  FileUic = 'DemoUIConnect.pas';
  FileGage = 'DemoGagePort.pas';
  WriteLine = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#10;
  AttachOld = '  if not (Owner is TDemoGagePort) then'#10'    Exit;'#10'  with Owner as TDemoGagePort do'#10;
  OnDataOld = '  if not (Sender is TDemoGagePort) then'#10'    Exit;'#10;
  GuardGetOwner = '  if not (GetOwner is TDemoGagePort) then'#10'    Exit;'#10;
  AttachAs = '  with TComponent(GetOwner) as IDemoGagePortSurface do';
  CastAs = '  (TComponent(GetOwner) as IDemoGagePortSurface).Log.Add(''g'');';
  HelperAs = '  with AsDemoGagePortSurface(GetOwner) do';
  IdS0 = 's0 the platform library was copied into the scratch dir';
  IdPc0 = 'pc0 clean pair: mechanical, no refusal';
  IdGa0 = 'guardedas a0 mechanical, no refusal';
  IdGa1 = 'guardedas a1 line 52 becomes ' + 'with TComponent(GetOwner) as IDemoGagePortSurface do';
  IdGc0 = 'guardedcast a0 mechanical, no refusal';
  IdGc1 = 'guardedcast a1 line 62 becomes ' + '(TComponent(GetOwner) as IDemoGagePortSurface).Log.Add(''g'');';
  IdUa0 = 'unguardedas a0 mechanical, no refusal';
  IdUa1 = 'unguardedas a1 line 52 becomes ' + 'with AsDemoGagePortSurface(GetOwner) do';
  IdGe = 'guardelsewhere r0 refused: receiver-unknown, naming the missing guard';
  IdKg0 = 'kg0 mechanical, no refusal';
  IdKg1 = 'kg1 the hand-over step names GetLog as reused, not declared';
  IdKg2 = 'kg2 positive control: the clean pair (no kept getter) carries no such clause';
  IdZ1 = 'z1 the real library DBs are unchanged (size + mtime)';

type
  /// <summary>The runner script over one scratch fixture, one library copy and one recorder.</summary>
  TC1Script = class
  strict private
    FRec: TC4Rec;
    FMw: TS11Mw;
    FFrom: string;
    function Plan(const pTag: string; const pEdits: TArray<TEd>): TS11Plan;
    procedure Guarded(const pTag, pId0, pId1: string; const pEdit: TEd; pLine: Integer; const pNew: string);
    procedure GuardElsewhere;
    procedure KeptGetter(const pClean: TS11Plan);
  public
    /// <summary>Binds the script.</summary>
    /// <param name="pFx">The scratch fixture (not owned).</param>
    /// <param name="pRec">The recorder (not owned).</param>
    /// <param name="pLib">The library copy.</param>
    constructor Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
    /// <summary>Frees the machinery.</summary>
    destructor Destroy; override;
    /// <summary>The runner's body between s0 and z1, check for check.</summary>
    procedure Run;
  end;

constructor TC1Script.Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
begin
  inherited Create;
  FRec:= pRec;
  FMw:= TS11Mw.Create(pFx, pLib);
  FFrom:= TDLPaths.Repo('tests\fixtures\cyclefix\memberwrite');
end;

destructor TC1Script.Destroy;
begin
  FMw.Free;
  inherited Destroy;
end;

/// <summary>The runners' Get-VariantPlan (New-Variant): the clean pair (the with-body write removed) plus pEdits.</summary>
function TC1Script.Plan(const pTag: string; const pEdits: TArray<TEd>): TS11Plan;
begin
  Result:= FMw.Plan(FMw.Variant(FFrom, pTag, [TT3s5bTx.Ed(FileUic, WriteLine, '')] + pEdits), pTag);
end;

procedure TC1Script.Guarded(const pTag, pId0, pId1: string; const pEdit: TEd; pLine: Integer; const pNew: string);
begin
  var V: TS11Plan:= Plan(pTag, [pEdit]);
  FRec.Add(pId0, V.Ok and (V.Verdict = 'mechanical') and (V.Refusals = ''), V.Detail + ' ok=' + BoolToStr(V.Ok, True));
  var Got: string:= TS11Mw.NewText(V.Text, pLine);
  FRec.Add(pId1, Got = pNew, 'got: ' + Got);
end;

procedure TC1Script.GuardElsewhere;
begin
  var V: TS11Plan:= Plan('guardelsewhere', [
    TT3s5bTx.Ed(FileUic, AttachOld, GuardGetOwner + '  with Owner as TDemoGagePort do'#10),
    TT3s5bTx.Ed(FileUic, OnDataOld, OnDataOld + '  TDemoGagePort(GetOwner).Log.Add(''g'');'#10)]);
  FRec.Add(IdGe, V.Ok and (V.Verdict = 'refused') and V.HasKind('receiver-unknown') and V.Text.Contains('refused: receiver-unknown -- line 60') and
    V.Text.Contains('no `GetOwner is TDemoGagePort` guards it earlier in the same routine'), V.Detail + ' ok=' + BoolToStr(V.Ok, True));
end;

procedure TC1Script.KeptGetter(const pClean: TS11Plan);
begin
  var Vk: TS11Plan:= Plan('keptgetter', [
    TT3s5bTx.Ed(FileGage, '    property Log: TStrings read FLog;', '    property Log: TStrings read GetLog;'),
    TT3s5bTx.Ed(FileGage, '    procedure ReadGage(const pValue: Integer);',
      '    procedure ReadGage(const pValue: Integer);'#10'    /// <summary>The log (the getter the interface reuses).</summary>'#10'    function GetLog: TStrings;'),
    TT3s5bTx.Ed(FileGage, 'procedure TDemoGagePort.ReadGage(',
      'function TDemoGagePort.GetLog: TStrings;'#10'begin'#10'  Result := FLog;'#10'end;'#10#10'procedure TDemoGagePort.ReadGage(')]);
  FRec.Add(IdKg0, Vk.Ok and (Vk.Verdict = 'mechanical') and (Vk.Refusals = ''), Vk.Detail + ' ok=' + BoolToStr(Vk.Ok, True));
  FRec.Add(IdKg1, Vk.Text.Contains('-- except `GetLog`, which the class already declares and the interface reuses as is'));
  FRec.Add(IdKg2, not pClean.Text.Contains('which the class already declares and the interface reuses'));
end;

procedure TC1Script.Run;
begin
  var V0: TS11Plan:= Plan('clean', []);
  FRec.Add(IdPc0, V0.Ok and (V0.Verdict = 'mechanical') and (V0.Refusals = ''), V0.Detail);
  Guarded('guardedas', IdGa0, IdGa1, TT3s5bTx.Ed(FileUic, AttachOld, GuardGetOwner + '  with GetOwner as TDemoGagePort do'#10), 52, AttachAs);  // dl:ok large-magic-number@873a -- REVIEWED 2026-12-09 DTEST4F: the runner own line number of its check, transcribed 1:1 for parity
  Guarded('guardedcast', IdGc0, IdGc1, TT3s5bTx.Ed(FileUic, OnDataOld, OnDataOld + GuardGetOwner + '  TDemoGagePort(GetOwner).Log.Add(''g'');'#10), 62, CastAs);  // dl:ok large-magic-number@61e2 -- REVIEWED 2026-12-09 DTEST4F: the runner own line number of its check, transcribed 1:1 for parity
  Guarded('unguardedas', IdUa0, IdUa1, TT3s5bTx.Ed(FileUic, AttachOld, '  if not (Owner is TDemoGagePort) then'#10'    Exit;'#10'  with GetOwner as TDemoGagePort do'#10), 52, HelperAs);  // dl:ok large-magic-number@5d87 -- REVIEWED 2026-12-09 DTEST4F: the runner own line number of its check, transcribed 1:1 for parity
  GuardElsewhere;
  KeptGetter(V0);
end;

procedure TDLT4fs11CyclefixC1GuardedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TS11Lib.Available(True) then
  begin
    FSkip:= 'SKIP: no platform library DB';
    Exit;
  end;
  var Stamp0: string:= TS11Lib.Stamp;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-c1');
  try
    var Lib: string:= TS11Lib.Path(True);
    FRec.Add(IdS0, TS11Lib.SizeOf(Lib) = TS11Lib.SizeOf(TS11Lib.Source(True)), Lib);
    var Script: TC1Script:= TC1Script.Create(Fx, FRec, Lib);
    try
      Script.Run;
    finally
      Script.Free;
    end;
  finally
    Fx.Free;
  end;
  var Stamp1: string:= TS11Lib.Stamp;
  FRec.Add(IdZ1, Stamp0 = Stamp1, 'before [' + Stamp0 + '] after [' + Stamp1 + ']');
end;

procedure TDLT4fs11CyclefixC1GuardedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CyclefixC1GuardedTest.T1GuardedCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GuardedCheck', [IdS0, IdPc0, IdGa0, IdGa1, IdGc0, IdGc1, IdUa0, IdUa1, IdGe, IdKg0, IdKg1, IdKg2, IdZ1]);
  TDUnitX.RegisterTestFixture(TDLT4fs11CyclefixC1GuardedTest);

end.
