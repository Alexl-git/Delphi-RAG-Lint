unit DLT.T170ag.CyclefixCtorw4Default;

/// <summary>150-CY-10b: the list whitelist w4 of `--ctor-wide` holds on the DEFAULT constructor inversion, without the flag: each of the
/// four shapes alone plans mechanical, all four together apply through the dcc gate, build and print byte for byte what the untouched
/// copy printed; two shapes (Extract, First) stay refused; a positive control with the pointer assignment removed differs.</summary>
/// <remarks>Twin of the retired tests/autotest/run_cyclefix_ctorw4_default_dcc.ps1: 17 checks -> 17 tests, check for check (the runner
/// has 13 Check lines, the k and refused loops expand to 17). Every msbuild goes through the dcc gate (TAgDcc.Build); `cycles --fix
/// --apply` is a spawned engine under the same gate. The platform library DB is passed read only. RAD Studio or the library DB missing
/// records the runner's SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_ctorw4_default_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixCtorw4DefaultDccTest = class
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
    procedure TT170agCyclefixCtorw4DefaultDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc;

const
  W4_HUB_ADD = '    for I := 1 to 2 do FWorkers.Add(TW4Worker.Create(I, FSink));';
  W4_HUB_ADD_K = '    for I := 1 to 2 do'#10'    begin'#10'      W := TW4Worker.Create(I, FSink);'#10'      FWorkers.Add(W);'#10'    end;';
  W4_HUB_INH = '      Writeln(''[hub] '', W.ID, '' done '', W.Done, '' finished '', FWorkers[I].Finished);';
  W4_HUB_INH_K = '      Writeln(''[hub] '', W.ID, '' done '', W.Done, '' finished '', W.Finished);';
  W4_HUB_OWN = '    FWorkers.OwnsObjects := True;';
  W4_HUB_VAR = '    var FW: TW4Worker := FWorkers[0];'#10'    Writeln(''[hub] first '', FW.ID);';
  W4_HUB_VAR_K = '    W := FWorkers[0];'#10'    Writeln(''[hub] first '', W.ID);';


procedure W4Tree(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\cyclefix\ctorw4')) do
    TFile.Copy(F, TPath.Combine(pDir, TPath.GetFileName(F)), True);
  TAgDcc.WriteLabDproj(pDir, 'CtorW4', '{7C3E2A19-5D4B-4F8E-A1C6-0B9D8E7F6A54}', ['W4.Sink', 'W4.Worker', 'W4Hub']);
end;

function W4Mech(const pPlan: string): Boolean;
begin
  Result:= pPlan.Contains('**Constructor inversion:** `TW4Worker.') and not pPlan.Contains('Fix it: not available');
end;

{ TDLT170agCyclefixCtorw4DefaultDccTest }

procedure TDLT170agCyclefixCtorw4DefaultDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agctorw4');
  try
    // k: each w4 shape alone, no flag (the other three written the default-whitelist way)
    for var N: Integer:= 1 to 4 do  // dl:ok magic-literal@56ed -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
    begin
      var CaseTag: string:= 'k' + IntToStr(N);
      var D: string:= Fx.P(CaseTag + '-edit');
      W4Tree(D);
      var H: string:= TPath.Combine(D, 'W4Hub.pas');
      if N <> 1 then
        TAgDcc.MustEdit(H, W4_HUB_ADD, W4_HUB_ADD_K);
      if N <> 2 then
        TAgDcc.MustEdit(H, W4_HUB_INH, W4_HUB_INH_K);
      if N <> 3 then  // dl:ok magic-literal@106e -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
        TAgDcc.MustEdit(H, W4_HUB_OWN, '');
      if N <> 4 then  // dl:ok magic-literal@b98f -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
        TAgDcc.MustEdit(H, W4_HUB_VAR, W4_HUB_VAR_K);
      var Pt: string:= TAgDcc.Plan(Fx, TPath.Combine(D, 'CtorW4.dproj'), CaseTag, AG_LIBRARY_WIN64);
      FRec.Add(CaseTag, W4Mech(Pt), TAgDcc.RefusalLine(Pt));
    end;
    // acc: all four shapes, no flag
    var Edit: string:= Fx.P('acc-edit');
    W4Tree(Edit);
    var Dproj: string:= TPath.Combine(Edit, 'CtorW4.dproj');
    var Pt: string:= TAgDcc.Plan(Fx, Dproj, 'acc-plan', AG_LIBRARY_WIN64);
    FRec.Add('acc1', W4Mech(Pt), TAgDcc.RefusalLine(Pt));
    var Base: string:= Fx.P('acc-base');
    W4Tree(Base);
    var Errs: string;
    FRec.Add('acc0', TAgDcc.Build(Fx, TPath.Combine(Base, 'CtorW4.dproj'), Errs), Errs);
    var Out0: string:= TAgDcc.ProgramOut(TPath.Combine(Base, 'CtorW4.dproj'));
    FRec.Add('acc0b', Out0.Contains('[hub] first 1'), 'the untouched run prints the hub lines');
    var ApExit: Integer;
    var ApOut: string;
    TAgDcc.Apply(Fx, Dproj, 'acc-apply', AG_LIBRARY_WIN64, ApExit, ApOut);
    FRec.Add('acc2', ApExit = 0, 'exit=' + IntToStr(ApExit) + ' ' + TAgDcc.TailLines(ApOut, 4));  // dl:ok magic-literal@cddf -- TESTCONVAG: scripted-fixture tail-line count of a twin that mirrors the runner check by check
    var Hub: string:= TFile.ReadAllText(TPath.Combine(Edit, 'W4Hub.pas'));
    FRec.Add('acc3', Hub.Contains('FWorkers.Add(NewTW4WorkerPtr(I, FSink))') and TAg.Rx(Hub, 'TObjectList<TW4WorkerBase>'), 'base class list');
    FRec.Add('acc4', TFile.ReadAllText(TPath.Combine(Edit, 'W4.Worker.pas')).Contains('procedure Execute; override;'), 'Execute override');
    var Cy: string:= TAgDcc.CyclesText(Fx, Dproj, 'acc-after', False);
    FRec.Add('acc5', TAg.Rx(Cy, '(?i)No circular|0 circular|no circular'), TAgDcc.TailLines(Cy, 2));
    FRec.Add('acc6', TAgDcc.Build(Fx, Dproj, Errs), Errs);
    var Out1: string:= TAgDcc.ProgramOut(Dproj);
    FRec.Add('acc7', (Out0 <> AG_NO_EXE) and (Out1 = Out0), 'stdout of the applied build differs');
    // positive control: the applied tree with the pointer assignment removed
    TAgDcc.MustEdit(TPath.Combine(Edit, 'W4.Worker.pas'), '  NewTW4WorkerPtr := NewTW4Worker;', '');
    FRec.Add('pc1a', TAgDcc.Build(Fx, Dproj, Errs), Errs);
    var OutC: string:= TAgDcc.ProgramOut(Dproj);
    FRec.Add('pc1b', (OutC <> AG_NO_EXE) and (OutC <> Out0), 'stdout must DIFFER (the compare has teeth)');
    // refused without the flag
    for var R: Integer:= 3 to 4 do  // dl:ok magic-literal@acdb -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
    begin
      var CaseTag: string:= 'n' + IntToStr(R);
      var D: string:= Fx.P(CaseTag + '-edit');
      W4Tree(D);
      var NewText: string:= (if R = 3 then '    FWorkers.Extract(W);'#10 else '    W := FWorkers.First;'#10) + W4_HUB_OWN;  // dl:ok magic-literal@ea1e -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
      TAgDcc.MustEdit(TPath.Combine(D, 'W4Hub.pas'), W4_HUB_OWN, NewText);
      var Pn: string:= TAgDcc.Plan(Fx, TPath.Combine(D, 'CtorW4.dproj'), CaseTag, AG_LIBRARY_WIN64);
      FRec.Add(CaseTag + '1', TAg.Rx(Pn, 'refused: ctor-inversion-surface -- .*W4Hub\.pas:'), TAgDcc.RefusalLine(Pn));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixCtorw4DefaultDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixCtorw4DefaultDccTest.TT170agCyclefixCtorw4DefaultDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixCtorw4DefaultDccCheck', ['k1', 'k2', 'k3', 'k4', 'acc1', 'acc0', 'acc0b', 'acc2', 'acc3', 'acc4',
    'acc5', 'acc6', 'acc7', 'pc1a', 'pc1b', 'n31', 'n41']);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixCtorw4DefaultDccTest);

end.
