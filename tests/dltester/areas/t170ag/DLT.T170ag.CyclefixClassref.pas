unit DLT.T170ag.CyclefixClassref;

/// <summary>149-CY-7, the cycle-declared metaclass whose class can move: `cycles --fix --apply` through the real dcc gate moves
/// `TXClass = class of TX;` into the leaf together with TX; the untouched copy builds and runs, the plan, the apply, the applied copy
/// builds, stdout byte-identical, no cycle after a re-index; control k1: a class that cannot move keeps its classref refused.</summary>
/// <remarks>Twin of the retired tests/autotest/run_cyclefix_classref_dcc.ps1: 8 checks -> 8 tests, check for check. Every msbuild goes
/// through the dcc gate (TAgDcc.Build); `cycles --fix --apply` is a spawned engine under the same gate (TT4eDcc.GatedRun on
/// TDLPaths.EngineExe). The platform library DB is passed read only (the runner copied 3.7 GB per run). RAD Studio or the library DB
/// missing records the runner's SKIP text for every id. Category t170ag.</remarks>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_classref_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixClassrefDccTest = class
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
    procedure TT170agCyclefixClassrefDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc;

const
  CLS_DPR = 'program ClsLab;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  LabClsRegistry in ''LabClsRegistry.pas'','#10 +
    '  LabClsWidget in ''LabClsWidget.pas'';'#10'begin'#10'  LabClsRunAll;'#10'end.'#10;

procedure ClsTree(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var U: string in ['LabClsRegistry', 'LabClsWidget'] do
    TFile.Copy(TDLPaths.Repo('docs\examples\cycle-lab\' + U + '.pas'), TPath.Combine(pDir, U + '.pas'), True);
  TAgDcc.SetText(TPath.Combine(pDir, 'ClsLab.dpr'), CLS_DPR);
  TAgDcc.WriteLabDproj(pDir, 'ClsLab', '{7C2E5A31-9D4B-4E86-A1F0-2B6D8E3C5A97}', ['LabClsRegistry', 'LabClsWidget']);
end;

{ TDLT170agCyclefixClassrefDccTest }

procedure TDLT170agCyclefixClassrefDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agclsref');
  try
    var Base: string:= Fx.P('c-base');
    var Edit: string:= Fx.P('c-edit');
    ClsTree(Base);
    ClsTree(Edit);
    var Errs: string;
    FRec.Add('c0', TAgDcc.Build(Fx, TPath.Combine(Base, 'ClsLab.dproj'), Errs), Errs);
    var Out0: string:= TAgDcc.ProgramOut(TPath.Combine(Base, 'ClsLab.dproj'));
    var Dproj: string:= TPath.Combine(Edit, 'ClsLab.dproj');
    var Pt: string:= TAgDcc.Plan(Fx, Dproj, 'c-plan', AG_LIBRARY_WIN64);
    FRec.Add('c1', TAg.Rx(Pt, '`TLabClsWidgetClass` -- \*\*classref\*\*') and TAg.Rx(Pt, '`TLabClsWidget` -- \*\*class with methods\*\*') and
      TRegEx.IsMatch(Pt, 'TLabClsWidget = class.*TLabClsWidgetClass = class of TLabClsWidget;', [roSingleLine]) and
      not Pt.Contains('cannot be moved mechanically'), Pt);
    var ApExit: Integer;
    var ApOut: string;
    TAgDcc.Apply(Fx, Dproj, 'c-apply', AG_LIBRARY_WIN64, ApExit, ApOut);
    FRec.Add('c2', ApExit = 0, 'exit=' + IntToStr(ApExit) + ' ' + TAgDcc.TailLines(ApOut, 3));  // dl:ok magic-literal@b314 -- TESTCONVAG: scripted-fixture tail-line count of a twin that mirrors the runner check by check
    var Leaf: string:= TPath.Combine(Edit, 'LabClsWidget.Untangle.pas');
    FRec.Add('c2b', TFile.Exists(Leaf) and TAg.Rx(TFile.ReadAllText(Leaf), 'TLabClsWidgetClass = class of TLabClsWidget;'), 'the leaf');
    FRec.Add('c3', TAgDcc.Build(Fx, Dproj, Errs), Errs);
    var Out1: string:= TAgDcc.ProgramOut(Dproj);
    FRec.Add('c4', (Out0 <> AG_NO_EXE) and (Out1 = Out0) and Out0.Contains('widget runs'), 'before=[' + Out0 + '] after=[' + Out1 + ']');
    var Left: string:= TAgDcc.CyclesText(Fx, Dproj, 'c-after', True);
    FRec.Add('c5', TAg.Rx(Left, '(?i)No circular unit dependencies'), Left);

    var K: string:= Fx.P('k-edit');
    ClsTree(K);
    TAgDcc.MustEdit(TPath.Combine(K, 'LabClsWidget.pas'), '  Writeln(''[cls] widget runs'');',
      '  Writeln(''[cls] widget runs'');'#10'  LabClsRegister(nil);');
    var Pk: string:= TAgDcc.Plan(Fx, TPath.Combine(K, 'ClsLab.dproj'), 'k-plan', AG_LIBRARY_WIN64);
    FRec.Add('k1', TAg.Rx(Pk, '`TLabClsWidgetClass` \(classref[^\n]*it needs `TLabClsWidget` \(class\), which cannot move') and
      not TAg.Rx(Pk, '`TLabClsWidgetClass` -- \*\*classref\*\*'), TAg.Line(Pk, 'TLabClsWidgetClass'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixClassrefDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixClassrefDccTest.TT170agCyclefixClassrefDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixClassrefDccCheck', ['c0', 'c1', 'c2', 'c2b', 'c3', 'c4', 'c5', 'k1']);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixClassrefDccTest);

end.
