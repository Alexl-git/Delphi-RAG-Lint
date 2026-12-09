unit DLT.T4fs11.CyclefixB1Memberwrite;

/// <summary>Twin of run_cyclefix_b1_memberwrite.ps1 (recipe B1, DTEST4F slice 11, 1.68/1.69, under the parity gate): where the consumer of an R2 cut WRITES a member of the class, `cycles --plan` carries the write by a read/write interface property with a one-line setter; the write shapes no property can carry stay REFUSED as member-write, each with its own reason. Variants of tests\fixtures\cyclefix\memberwrite: ACCEPTED a1 the fixture as shipped (followed and re-indexed: no cycle remains), a2 a public FIELD write, the positive controls a3 (member passed to a const parameter) and a4 (write into a class-typed member); REFUSED r1 Inc, r2 Dec, r3 var parameter, r4 out parameter, r5 record member write, r6 duplicate-identifier.</summary>
/// <remarks>Twin of run_cyclefix_b1_memberwrite.ps1, check for check (18 labels, loop-free). `cycles --plan` reads class ancestry from the ONE scratch copy of the platform library DB (TS11Lib.Path), never from the real DB; without the library the twin SKIPs exactly as the runner does. Check a1e spawns the follower tools\follow-cycle-plan.ps1 in a pwsh child, as the runner does (PWSH-ALLOW: subject tools\follow-cycle-plan.ps1, unit DLT.T4fs11.CyclefixB1Memberwrite, why: the check asserts the follower's exit code on the plan). Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b1_memberwrite.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CyclefixB1MemberwriteTest = class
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
    procedure T1MemberwriteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s5.Common,
  DLT.T3s5b.Common,
  DLT.T4fs11.Common;

const
  LF = #10;
  WriteLine = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it';
  ImplUses = 'uses'#10'  DemoGagePort; // <-- the edge to cut: `is`/`as` + two member reads'#10;
  Mechanical = 'by **member hand-over through an extracted interface**';
  FileUic = 'DemoUIConnect.pas';
  FileGage = 'DemoGagePort.pas';
  FieldAnchor = '    FLastGage: Integer;'#10'  public'#10;
  WhyA1 = 'the fixture as shipped (`LastGage := 0` in the with body)';
  WhyA2 = 'a write of a public field (`Count := 3`)';
  WhyA3 = 'the member passed to a `const` parameter is a plain read';
  WhyA4 = 'a write into a class-typed member (`Log.Text := InBuf`)';
  ReasonInc = 'changes `LastGage` with Inc / Dec, which takes a variable';
  ReasonVar = 'passes `LastGage` as an argument of `Adjust`, which may take it as a var / out parameter';
  ReasonOut = 'passes `LastGage` as an argument of `Fetch`, which may take it as a var / out parameter';
  ReasonRec = 'writes into `Origin` (of type `TPoint`), which is no class or interface';
  ReasonDup = 'already declares `SetLastGage` (line 55), the setter the interface needs';
  KindWrite = 'member-write';
  KindDup = 'duplicate-identifier';
  IdA1 = 'a1 mechanical: ' + WhyA1;
  IdA1b = 'a1b the leaf declares the setter and a read/write property; Log stays read-only';
  IdA1c = 'a1c TDemoGagePort declares the setter and implements it as one assignment';
  IdA1d = 'a1d the prose names the setter';
  IdA1e = 'a1e the follower applies it (exit 0)';
  IdA1f = 'a1f re-indexed, no cycle remains';
  IdA2 = 'a2 mechanical: ' + WhyA2;
  IdA2b = 'a2b setter SetCount, body `Count := pValue;`';
  IdA3 = 'a3 mechanical: ' + WhyA3;
  IdA3b = 'a3b no setter (nothing is written)';
  IdA4 = 'a4 mechanical: ' + WhyA4;
  IdA4b = 'a4b no setter for Log';
  IdR1 = 'r1 refused: ' + KindWrite + ' -- ' + ReasonInc;
  IdR2 = 'r2 refused: ' + KindWrite + ' -- ' + ReasonInc;
  IdR3 = 'r3 refused: ' + KindWrite + ' -- ' + ReasonVar;
  IdR4 = 'r4 refused: ' + KindWrite + ' -- ' + ReasonOut;
  IdR5 = 'r5 refused: ' + KindWrite + ' -- ' + ReasonRec;
  IdR6 = 'r6 refused: ' + KindDup + ' -- ' + ReasonDup;

type
  /// <summary>The runner script over one scratch fixture, one library copy and one recorder.</summary>
  TB1Script = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FMw: TS11Mw;
    FFrom: string;
    function Accepted(const pTag, pWhy: string; const pEdits: TArray<TEd>): TS11Plan;
    procedure Refused(const pTag, pKind, pReason: string; const pEdits: TArray<TEd>);
    procedure PartA1;
    procedure PartAccepted;
    procedure PartRefused;
  public
    /// <summary>Binds the script.</summary>
    /// <param name="pFx">The scratch fixture (not owned).</param>
    /// <param name="pRec">The recorder (not owned).</param>
    /// <param name="pLib">The library copy.</param>
    constructor Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
    /// <summary>Frees the machinery.</summary>
    destructor Destroy; override;
    /// <summary>The runner's body, check for check.</summary>
    procedure Run;
  end;

constructor TB1Script.Create(pFx: TC4Fx; pRec: TC4Rec; const pLib: string);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FMw:= TS11Mw.Create(pFx, pLib);
  FFrom:= TDLPaths.Repo('tests\fixtures\cyclefix\memberwrite');
end;

destructor TB1Script.Destroy;
begin
  FMw.Free;
  inherited Destroy;
end;

function TB1Script.Accepted(const pTag, pWhy: string; const pEdits: TArray<TEd>): TS11Plan;
begin
  Result:= FMw.Plan(FMw.Variant(FFrom, pTag, pEdits), pTag);
  FRec.Add(pTag + ' mechanical: ' + pWhy,
    Result.Ok and (Result.Verdict = 'mechanical') and (Result.Refusals = '') and Result.Text.Contains(Mechanical), Result.Detail);
end;

procedure TB1Script.Refused(const pTag, pKind, pReason: string; const pEdits: TArray<TEd>);
begin
  var V: TS11Plan:= FMw.Plan(FMw.Variant(FFrom, pTag, pEdits), pTag);
  FRec.Add(pTag + ' refused: ' + pKind + ' -- ' + pReason,
    V.Ok and (V.Verdict = 'refused') and V.HasKind(pKind) and V.Text.Contains('refused: ' + pKind + ' -- ') and V.Text.Contains(pReason) and not V.Text.Contains('### Step 4'), V.Detail);  // dl:ok boolean-expression-complexity@2603 -- REVIEWED 2026-12-09 DTEST4F: one check of the runner transcribed 1:1; splitting its condition would hide the parity with the runner line
end;

procedure TB1Script.PartA1;
begin
  var A1: TS11Plan:= Accepted('a1', WhyA1, []);
  var T: string:= A1.Text.Replace(#13#10, LF);
  FRec.Add(IdA1b, T.Contains('    procedure SetLastGage(const pValue: Integer);' + LF) and
    T.Contains('    property LastGage: Integer read GetLastGage write SetLastGage;' + LF) and
    T.Contains('    property Log: TStrings read GetLog;' + LF) and not T.Contains('SetLog'));
  FRec.Add(IdA1c, T.Contains('    procedure SetLastGage(const pValue: Integer);' + LF) and
    T.Contains('procedure TDemoGagePort.SetLastGage(const pValue: Integer);' + LF + 'begin' + LF + '  LastGage := pValue;' + LF + 'end;'));
  FRec.Add(IdA1d, PsMatch(T, 'writes are read/write properties instead, each with a one-line setter .*\(SetLastGage\)'));
  var Fo: TCfFollow:= TT3s5.Follow(FFx, A1.OutFile, 1, A1.Dir);
  FRec.Add(IdA1e, Fo.ExitCode = 0, Fo.Text);
  TT3.Go(FFx, ['index', '--project', A1.Dproj, '--db', A1.Db]);
  var After: string:= TT3.Go(FFx, ['cycles', '--db', A1.Db, '--library-db', FMw.Lib]).Both;
  FRec.Add(IdA1f, PsMatch(After, 'No circular unit dependencies found\.'), After.Trim.Replace(#13#10, ' | ').Replace(LF, ' | '));
end;

procedure TB1Script.PartAccepted;
begin
  var A2: TS11Plan:= Accepted('a2', WhyA2, [
    TT3s5bTx.Ed(FileGage, FieldAnchor, '    FLastGage: Integer;'#10'  public'#10'    /// <summary>A public field.</summary>'#10'    Count: Integer;'#10),
    TT3s5bTx.Ed(FileUic, WriteLine, '    Count := 3;')]);
  var T2: string:= A2.Text.Replace(#13#10, LF);
  FRec.Add(IdA2b, T2.Contains('    property Count: Integer read GetCount write SetCount;' + LF) and
    T2.Contains('procedure TDemoGagePort.SetCount(const pValue: Integer);' + LF + 'begin' + LF + '  Count := pValue;' + LF + 'end;'));
  var A3: TS11Plan:= Accepted('a3', WhyA3, [
    TT3s5bTx.Ed(FileUic, WriteLine, '    Show(LastGage);'),
    TT3s5bTx.Ed(FileUic, ImplUses, ImplUses + LF + 'procedure Show(const pV: Integer);'#10'begin'#10'  Writeln(pV);'#10'end;'#10)]);
  FRec.Add(IdA3b, not A3.Text.Contains('SetLastGage'));
  var A4: TS11Plan:= Accepted('a4', WhyA4, [TT3s5bTx.Ed(FileUic, WriteLine, '    Log.Text := InBuf;')]);
  FRec.Add(IdA4b, not A4.Text.Contains('SetLog'));
end;

procedure TB1Script.PartRefused;
begin
  Refused('r1', KindWrite, ReasonInc, [TT3s5bTx.Ed(FileUic, WriteLine, '    Inc(LastGage);')]);
  Refused('r2', KindWrite, ReasonInc, [TT3s5bTx.Ed(FileUic, WriteLine, '    Dec(LastGage, 2);')]);
  Refused('r3', KindWrite, ReasonVar, [TT3s5bTx.Ed(FileUic, WriteLine, '    Adjust(LastGage);'),
    TT3s5bTx.Ed(FileUic, ImplUses, ImplUses + LF + 'procedure Adjust(var pV: Integer);'#10'begin'#10'  pV := pV + 1;'#10'end;'#10)]);
  Refused('r4', KindWrite, ReasonOut, [TT3s5bTx.Ed(FileUic, WriteLine, '    Fetch(LastGage);'),
    TT3s5bTx.Ed(FileUic, ImplUses, ImplUses + LF + 'procedure Fetch(out pV: Integer);'#10'begin'#10'  pV := 1;'#10'end;'#10)]);
  Refused('r5', KindWrite, ReasonRec, [
    TT3s5bTx.Ed(FileGage, FieldAnchor, '    FLastGage: Integer;'#10'  public'#10'    /// <summary>A record field.</summary>'#10'    Origin: TPoint;'#10),
    TT3s5bTx.Ed(FileGage, '  System.Classes;'#10#10'type', '  System.Classes,'#10'  System.Types;'#10#10'type'),
    TT3s5bTx.Ed(FileUic, WriteLine, '    Origin.X := 5;')]);
  Refused('r6', KindDup, ReasonDup, [TT3s5bTx.Ed(FileGage, '    property LastGage: Integer read FLastGage write FLastGage;'#10,
    '    property LastGage: Integer read FLastGage write FLastGage;'#10'    /// <summary>Already there.</summary>'#10'    procedure SetLastGage(const pV: Integer);'#10)]);
end;

procedure TB1Script.Run;
begin
  PartA1;
  PartAccepted;
  PartRefused;
end;

procedure TDLT4fs11CyclefixB1MemberwriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TS11Lib.Available(True) then
  begin
    FSkip:= 'SKIP: no platform library DB';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-b1');
  try
    var Script: TB1Script:= TB1Script.Create(Fx, FRec, TS11Lib.Path(True));
    try
      Script.Run;
    finally
      Script.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11CyclefixB1MemberwriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CyclefixB1MemberwriteTest.T1MemberwriteCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MemberwriteCheck', [IdA1, IdA1b, IdA1c, IdA1d, IdA1e, IdA1f, IdA2, IdA2b, IdA3, IdA3b, IdA4, IdA4b, IdR1, IdR2, IdR3, IdR4, IdR5, IdR6]);
  TDUnitX.RegisterTestFixture(TDLT4fs11CyclefixB1MemberwriteTest);

end.
