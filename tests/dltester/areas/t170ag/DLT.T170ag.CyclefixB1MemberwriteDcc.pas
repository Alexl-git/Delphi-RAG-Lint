unit DLT.T170ag.CyclefixB1MemberwriteDcc;

/// <summary>Twin of the retired tests/autotest/run_cyclefix_b1_memberwrite_dcc.ps1: recipe B1 (an R2 cut whose consumer WRITES a member of the class),
/// followed, compiles and the program behaves exactly as before (trees: a property with a write accessor, and a public field), plus two positive
/// controls (an emptied setter changes stdout; the class cast put back does not compile).</summary>
/// <remarks>25 checks -> 25 tests, check for check (H1, H0, two trees of nine checks, pc1a-pc2b, H2). The script runs once in [SetupFixture] into a TC4Rec.
/// Every msbuild goes through the dcc gate; the follower is the native port DLT.T170ag.Follow (no pwsh child); the platform library DB is passed
/// read only (DLT.T170ag.Ps02Common). RAD Studio or the library DB missing records the runner's SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b1_memberwrite_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixB1MemberwriteDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT170agCyclefixB1MemberwriteDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc,  // dl:unit DLT.T170ag.Dcc accepted
  DLT.T170ag.Follow,
  DLT.T170ag.Ps02Common;

const
  WRITE_LINE = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#10;
  DPR_ANCHOR = '        Writeln(''[gageport] '', GPort.Log[I]);'#10;
  TREES: array[0..1] of string = ('property', 'field');

function Ids: TArray<string>;
begin
  Result:= ['H1', 'H0'];
  for var T: string in TREES do
    for var K: string in ['0a', '0b', '0c', '1', '2', '3', '4', '5', '6'] do
      Result:= Result + [T + ' ' + K];
  Result:= Result + ['pc1a', 'pc1b', 'pc2a', 'pc2b', 'H2'];
end;

/// <summary>New-Tree: a copy of the fixture whose program prints pMember after the write; pFieldVariant applies the 'field' edits.</summary>
function NewTree(const pDir, pMember: string; pFieldVariant: Boolean): Boolean;
begin
  TDirectory.CreateDirectory(pDir);
  var Src: string:= TDLPaths.Repo('tests\fixtures\cyclefix\memberwrite');
  for var F: string in TDirectory.GetFiles(Src) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
      TFile.Copy(F, TPath.Combine(pDir, TPath.GetFileName(F)), True);
  end;
  Result:= TAgDcc.EditFile(TPath.Combine(pDir, 'MemberWrite.dpr'), DPR_ANCHOR,
    DPR_ANCHOR + '      Writeln(''[gageport] ' + pMember + ' after the run: '', GPort.' + pMember + ');'#10);
  if pFieldVariant then
  begin
    var A: Boolean:= TAgDcc.EditFile(TPath.Combine(pDir, 'DemoGagePort.pas'), '    FLastGage: Integer;'#10'  public'#10,
      '    FLastGage: Integer;'#10'  public'#10'    /// <summary>A public field the UI connection writes.</summary>'#10'    Count: Integer;'#10);
    var B: Boolean:= TAgDcc.EditFile(TPath.Combine(pDir, 'DemoUIConnect.pas'), WRITE_LINE, '    Count := 3;'#10);
    Result:= Result and A and B;
  end;
end;

/// <summary>Test-Tree: untouched build and stdout, then plan / follow / build / run on a second copy.</summary>
function TestTree(pRec: TC4Rec; pFx: TT4e6Fx; const pTag, pMember: string; pFieldVariant: Boolean; out pDir, pOut0: string): Boolean;
begin
  var Base: string:= pFx.P(pTag + '-base');
  pDir:= pFx.P(pTag + '-edit');
  var OkB: Boolean:= NewTree(Base, pMember, pFieldVariant);
  var OkW: Boolean:= NewTree(pDir, pMember, pFieldVariant);
  pRec.Add(pTag + ' 0a', OkB and OkW, 'the variant edits applied');
  var Errs: string;
  var Built1: Boolean:= TAgDcc.Build(pFx, TPath.Combine(Base, 'MemberWrite.dproj'), Errs);
  pRec.Add(pTag + ' 0b', Built1, Errs);
  pOut0:= TAgDcc.ProgramOut(TPath.Combine(Base, 'MemberWrite.dproj'));
  pRec.Add(pTag + ' 0c', (pOut0 <> AG_NO_EXE) and TAg.Rx(pOut0, '(?m)^\[gageport\] ' + pMember + ' after the run: '), 'the untouched program prints the member');
  var Dproj: string:= TPath.Combine(pDir, 'MemberWrite.dproj');
  var Code: Integer;
  var Plan: string:= TPs02.PlanOf(pFx, Dproj, pTag + '-plan', TPs02.LibDb, [], Code);
  pRec.Add(pTag + ' 1', (Code = 0) and not Plan.Contains('refused: ') and Plan.Contains('procedure Set' + pMember + '(const pValue: '), 'exit=' + IntToStr(Code));
  var PlanFile: string:= pFx.P('plan-' + pTag + '.out');
  TFile.WriteAllBytes(PlanFile, TEncoding.UTF8.GetBytes(Plan));
  var FoOut: string;
  var FoExit: Integer:= TCycleFollow.Run(PlanFile, 1, pDir, False, FoOut);
  pRec.Add(pTag + ' 2', FoExit = 0, FoOut.Trim.Replace(#10, ' | '));
  var LeafP: string:= TPath.Combine(pDir, 'DemoGagePort.Untangle.pas');
  var Leaf: string:= '';
  if TFile.Exists(LeafP) then
    Leaf:= TFile.ReadAllText(LeafP);
  pRec.Add(pTag + ' 3', TAg.Rx(Leaf, 'property ' + pMember + '\s*:\s*Integer read Get' + pMember + ' write Set' + pMember + ';'), 'the leaf carries a read/write property');
  var After: string:= TPs02.CyclesOf(pFx, Dproj, pTag + '-after', TPs02.LibDb);
  pRec.Add(pTag + ' 4', After.Contains('No circular unit dependencies found.'), After.Trim.Replace(#10, ' | '));
  var Built2: Boolean:= TAgDcc.Build(pFx, Dproj, Errs);
  pRec.Add(pTag + ' 5', Built2, Errs);
  var Out1: string:= TAgDcc.ProgramOut(Dproj);
  pRec.Add(pTag + ' 6', (pOut0 <> AG_NO_EXE) and (Out1 = pOut0), 'stdout of the followed build differs from the untouched build');
  Result:= True;
end;

procedure TDLT170agCyclefixB1MemberwriteDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agb1mw');
  try
    FRec.Add('H1', TPs02.Hermetic, 'the engine runs without a drag-lint.json beside it (hermetic)');
    var Ctl: string:= Fx.P('ctl');
    TDirectory.CreateDirectory(Ctl);
    var Big: string:= TPath.Combine(Ctl, 'big.bin');
    var Bytes: TBytes;
    SetLength(Bytes, 2 * 1024 * 1024);  // dl:ok magic-literal@4abd -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAG: the runner's 2 MB control file
    TFile.WriteAllBytes(Big, Bytes);
    FRec.Add('H0', TPs02.BigFiles(Ctl, 1) = 1, 'control: BigFiles sees a 2 MB file at a 1 MB threshold');
    TFile.Delete(Big);
    var PropDir: string;
    var PropOut: string;
    var Dummy: string;
    var DummyOut: string;
    TestTree(FRec, Fx, 'property', 'LastGage', False, PropDir, PropOut);
    TestTree(FRec, Fx, 'field', 'Count', True, Dummy, DummyOut);
    // positive control 1: the followed property tree with an empty setter body
    var GpP: string:= TPath.Combine(PropDir, 'DemoGagePort.pas');
    var Gp0: string:= TFile.ReadAllText(GpP);
    FRec.Add('pc1a', TAgDcc.EditFile(GpP, 'begin'#10'  LastGage := pValue;'#10'end;', 'begin'#10'end;'), 'the setter body was emptied');
    var Errs: string;
    var Bp: Boolean:= TAgDcc.Build(Fx, TPath.Combine(PropDir, 'MemberWrite.dproj'), Errs);
    var Op: string:= TAgDcc.ProgramOut(TPath.Combine(PropDir, 'MemberWrite.dproj'));
    FRec.Add('pc1b', Bp and (Op <> AG_NO_EXE) and (Op <> PropOut), Errs);
    TAgDcc.SetText(GpP, Gp0);
    // positive control 2: the followed property tree with the class cast put back
    FRec.Add('pc2a', TAgDcc.EditFile(TPath.Combine(PropDir, 'DemoUIConnect.pas'), 'with TComponent(Sender) as IDemoGagePortSurface do', 'with Sender as TDemoGagePort do'),
      'the cast line was changed back');
    FRec.Add('pc2b', not TAgDcc.Build(Fx, TPath.Combine(PropDir, 'MemberWrite.dproj'), Errs), 'it must NOT compile (the build check has teeth)');
    FRec.Add('H2', TPs02.BigFiles(Fx.Work, 100) = 0, 'no library copy: the work dir holds no file over 100 MB');  // dl:ok magic-literal@5edc -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAG: the runner's 100 MB threshold
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixB1MemberwriteDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixB1MemberwriteDccTest.TT170agCyclefixB1MemberwriteDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixB1MemberwriteDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixB1MemberwriteDccTest);

end.
