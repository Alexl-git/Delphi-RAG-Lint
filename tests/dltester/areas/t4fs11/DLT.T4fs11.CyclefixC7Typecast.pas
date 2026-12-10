unit DLT.T4fs11.CyclefixC7Typecast;

/// <summary>Twin of run_cyclefix_c7_typecast.ps1 (plan 2026-10-25 C7 `type-cast`; DTEST4F slice 11, 1.68/1.69, under the parity gate): recipe R2 (member hand-over through an extracted interface) accepts a HARD CAST followed by a member, TX(Y).M, and rewrites it to (Y as ISurface).M, or (TAnc(Y) as ISurface).M when Y's static type does not implement IInterface; the plan states the EIntfCastError behaviour change. Every case is tests\fixtures\cyclefix\memberwrite without its `with`-body write (the clean pair, positive control pc0) plus one line in DemoUIConnect.pas: ACCEPTED castmember, castowner, castwrite (carried by the B1 read/write property); REFUSED castnil, castwith, castinherited, castmethod (type-cast) and castunknownrecv (receiver-unknown), each naming line 60; s0 the library copy and z1 the real library DBs unchanged (size + mtime).</summary>
/// <remarks>Twin of run_cyclefix_c7_typecast.ps1, check for check (23 labels: s0, pc0, the three accepted cases with a0 / a1 / a2 and castwrite's a3, the five refused cases with r0 / r1, z1). `cycles --plan` reads class ancestry from the ONE scratch copy of the platform library DB (TS11Lib.Path); z1 compares the stat stamp of the real library DBs before and after, reading directory entries only. Without the library the twin SKIPs exactly as the runner does. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_c7_typecast.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CyclefixC7TypecastTest = class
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
    procedure T1TypecastCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s5b.Common,
  DLT.T4fs11.Common;

const
  FileUic = 'DemoUIConnect.pas';
  WriteLine = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#10;
  AfterExit = '  if not (Sender is TDemoGagePort) then'#10'    Exit;'#10;
  OwnerGuard = '  if not (Owner is TDemoGagePort) then'#10'    Exit;'#10;
  CastLine = 60;
  OwnerLine = 52;
  IdS0 = 's0 the platform library was copied into the scratch dir';
  IdPc0 = 'pc0 clean pair: mechanical, no refusal';
  IdZ1 = 'z1 the real library DBs are unchanged (size + mtime)';

type
  /// <summary>One accepted case of the runner's $Accepted table.</summary>
  TAccCase = record
    Name: string;
    Old: string;
    New: string;
    Line: Integer;
    Want: string;
    Extra: string;
  end;

  /// <summary>One refused case of the runner's $Refused table.</summary>
  TRefCase = record
    Name: string;
    Kind: string;
    Reason: string;
    New: string;
  end;

function Acc(const pName, pOld, pNew: string; pLine: Integer; const pWant, pExtra: string): TAccCase;
begin
  Result.Name:= pName;
  Result.Old:= pOld;
  Result.New:= pNew;
  Result.Line:= pLine;
  Result.Want:= pWant;
  Result.Extra:= pExtra;
end;

function Ref(const pName, pKind, pReason, pNew: string): TRefCase;
begin
  Result.Name:= pName;
  Result.Kind:= pKind;
  Result.Reason:= pReason;
  Result.New:= pNew;
end;

/// <summary>The runner's $Accepted table.</summary>
function AcceptedCases: TArray<TAccCase>;
begin
  Result:= [
    Acc('castmember', AfterExit, AfterExit + '  TDemoGagePort(Sender).Log.Add(''cast'');'#10, CastLine, '  (TComponent(Sender) as IDemoGagePortSurface).Log.Add(''cast'');', ''),
    Acc('castowner', OwnerGuard, OwnerGuard + '  TDemoGagePort(Owner).Log.Add(''attach cast'');'#10, OwnerLine, '  (Owner as IDemoGagePortSurface).Log.Add(''attach cast'');', ''),
    Acc('castwrite', AfterExit, AfterExit + '  TDemoGagePort(Sender).LastGage := 0;'#10, CastLine, '  (TComponent(Sender) as IDemoGagePortSurface).LastGage := 0;',
      '    property LastGage: Integer read GetLastGage write SetLastGage;')];
end;

/// <summary>The runner's $Refused table.</summary>
function RefusedCases: TArray<TRefCase>;
begin
  Result:= [
    Ref('castnil', 'type-cast', 'casts to `TDemoGagePort`', AfterExit + '  if TDemoGagePort(Sender) = nil then'#10'    Exit;'#10),
    Ref('castwith', 'type-cast', 'casts to `TDemoGagePort`', AfterExit + '  with TDemoGagePort(Sender) do'#10'    Log.Add(''w'');'#10),
    Ref('castinherited', 'type-cast', '`Name`', AfterExit + '  InBuf := TDemoGagePort(Sender).Name;'#10),
    Ref('castmethod', 'type-cast', '`ReadGage`', AfterExit + '  TDemoGagePort(Sender).ReadGage(1);'#10),
    Ref('castunknownrecv', 'receiver-unknown', '`GetOwner`', AfterExit + '  TDemoGagePort(GetOwner).Log.Add(''x'');'#10)];
end;

/// <summary>The a0..a3 check ids of one accepted case, in the runner's print order.</summary>
function AcceptedIds(const pC: TAccCase): TArray<string>;
begin
  Result:= [pC.Name + ' a0 mechanical, no refusal', Format('%s a1 line %d becomes %s', [pC.Name, pC.Line, pC.Want.Trim])];
  if pC.Extra <> '' then
    Result:= Result + [Format('%s a3 the plan carries: %s', [pC.Name, pC.Extra.Trim])];
  Result:= Result + [Format('%s a2 the plan states the EIntfCastError behaviour change for the hard cast (line %d)', [pC.Name, pC.Line])];
end;

/// <summary>The r0 / r1 check ids of one refused case.</summary>
function RefusedIds(const pC: TRefCase): TArray<string>;
begin
  Result:= [Format('%s r0 refused: %s (%s)', [pC.Name, pC.Kind, pC.Reason]), pC.Name + ' r1 the refusal names line 60'];
end;

/// <summary>Every check id of the runner in print order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [IdS0, IdPc0];
  for var C: TAccCase in AcceptedCases do
    Result:= Result + AcceptedIds(C);
  for var C: TRefCase in RefusedCases do
    Result:= Result + RefusedIds(C);
  Result:= Result + [IdZ1];
end;

/// <summary>The runner's hard-cast behaviour-change regex over one line.</summary>
function ChangeRx(pLine: Integer): string;
begin
  var L: string:= IntToStr(pLine);
  Result:= 'hard cast[^\n]*line ' + L + '[^\n]*EIntfCastError|EIntfCastError[^\n]*hard cast[^\n]*line ' + L + '|line ' + L + '[^\n]*hard cast[^\n]*EIntfCastError';
end;

type
  /// <summary>The runner script over one scratch fixture, one library copy and one recorder.</summary>
  TC7Script = class
  strict private
    FRec: TC4Rec;
    FMw: TS11Mw;
    FFrom: string;
    function Plan(const pTag: string; const pEdit: TEd): TS11Plan;
    procedure Accepted(const pC: TAccCase);
    procedure Refused(const pC: TRefCase);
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

constructor TC7Script.Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
begin
  inherited Create;
  FRec:= pRec;
  FMw:= TS11Mw.Create(pFx, pLib);
  FFrom:= TDLPaths.Repo('tests\fixtures\cyclefix\memberwrite');
end;

destructor TC7Script.Destroy;
begin
  FMw.Free;
  inherited Destroy;
end;

function TC7Script.Plan(const pTag: string; const pEdit: TEd): TS11Plan;
begin
  var Edits: TArray<TEd>:= [TT3s5bTx.Ed(FileUic, WriteLine, '')];
  if pEdit.FileName <> '' then
    Edits:= Edits + [pEdit];
  Result:= FMw.Plan(FMw.Variant(FFrom, pTag, Edits), pTag);
end;

procedure TC7Script.Accepted(const pC: TAccCase);
begin
  var Ids: TArray<string>:= AcceptedIds(pC);
  var V: TS11Plan:= Plan(pC.Name, TT3s5bTx.Ed(FileUic, pC.Old, pC.New));
  FRec.Add(Ids[0], V.Ok and (V.Verdict = 'mechanical') and (V.Refusals = ''), V.Detail + ' ok=' + BoolToStr(V.Ok, True));
  var Got: string:= TS11Mw.NewText(V.Text, pC.Line);
  FRec.Add(Ids[1], Got = pC.Want, 'got: ' + Got);
  if pC.Extra <> '' then
    FRec.Add(Ids[2], V.Text.Contains(pC.Extra));
  FRec.Add(Ids[High(Ids)], PsMatch(V.Text, ChangeRx(pC.Line)));
end;

procedure TC7Script.Refused(const pC: TRefCase);
begin
  var Ids: TArray<string>:= RefusedIds(pC);
  var V: TS11Plan:= Plan(pC.Name, TT3s5bTx.Ed(FileUic, AfterExit, pC.New));
  FRec.Add(Ids[0], V.Ok and (V.Verdict = 'refused') and V.HasKind(pC.Kind) and V.Text.Contains('refused: ' + pC.Kind + ' -- ') and V.Text.Contains(pC.Reason),
    V.Detail + ' ok=' + BoolToStr(V.Ok, True));
  FRec.Add(Ids[1], PsMatch(V.Text, 'refused: [a-z-]+ -- line 60\b'));
end;

procedure TC7Script.Run;
begin
  var V0: TS11Plan:= Plan('clean', Default(TEd));
  FRec.Add(IdPc0, V0.Ok and (V0.Verdict = 'mechanical') and (V0.Refusals = ''), V0.Detail);
  for var C: TAccCase in AcceptedCases do
    Accepted(C);
  for var C: TRefCase in RefusedCases do
    Refused(C);
end;

procedure TDLT4fs11CyclefixC7TypecastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TS11Lib.Available(True) then
  begin
    FSkip:= 'SKIP: no platform library DB';
    Exit;
  end;
  var Stamp0: string:= TS11Lib.Stamp;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-c7');
  try
    var Lib: string:= TS11Lib.Path(True);
    FRec.Add(IdS0, TS11Lib.SizeOf(Lib) = TS11Lib.SizeOf(TS11Lib.Source(True)), Lib);
    var Script: TC7Script:= TC7Script.Create(Fx, FRec, Lib);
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

procedure TDLT4fs11CyclefixC7TypecastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CyclefixC7TypecastTest.T1TypecastCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TypecastCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs11CyclefixC7TypecastTest);

end.
