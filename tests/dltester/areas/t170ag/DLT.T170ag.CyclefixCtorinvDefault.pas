unit DLT.T170ag.CyclefixCtorinvDefault;

/// <summary>E-CTORINV-DEFAULT-PATH (wave 147): four fixes that were behind `--ctor-wide` hold on the DEFAULT constructor inversion
/// without the flag (a dotted uses entry named like the slot, a comment spelling a cast, a protected `Execute; override`, a public
/// `ToString; override`), each built, planned, applied through the dcc gate and compared byte for byte; the refusals that stay
/// (a published field read through the slot, a public Execute override) and the positive controls that keep the accept checks honest.</summary>
/// <remarks>Twin of the retired tests\autotest\run_cyclefix_ctorinv_default_dcc.ps1: 33 checks -> 33 tests, check for check (the
/// runner has 12 Check lines; the four-case loop expands to 33). Tree: docs\examples\cycle-lab LabCtorOwner / LabCtorChild with a
/// generated CtorLab.dpr / .dproj. Every msbuild goes through the dcc gate (TAgDcc.Build), `cycles --fix --apply` is a spawned engine
/// under the same gate; the platform library DB is passed read only. RAD Studio or the library DB missing records the runner's SKIP
/// text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_ctorinv_default_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixCtorinvDefaultDccTest = class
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
    procedure TT170agCyclefixCtorinvDefaultDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc;

const
  OWN = 'LabCtorOwner.pas';
  TOUCH = '  FChild.Touch;';
  CAST_LINE = '  Writeln(TObject(FChild).ClassName);';
  CTOR_DPR = 'program CtorLab;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  Lab.FChild in ''Lab.FChild.pas'','#10 +
    '  LabCtorOwner in ''LabCtorOwner.pas'','#10'  LabCtorChild in ''LabCtorChild.pas'';'#10'var'#10'  O: TLabCtorOwner;'#10'begin'#10 +
    '  try'#10'    O := TLabCtorOwner.Create;'#10'    try'#10'      O.Poke;'#10'    finally'#10'      O.Free;'#10'    end;'#10 +
    '  except'#10'    on E: Exception do Writeln(''died: '', E.ClassName);'#10'  end;'#10'end.'#10;
  DOT_UNIT = 'unit Lab.FChild;'#10'interface'#10'/// <summary>A unit whose last segment is the slot''s name.</summary>'#10 +
    '/// <returns>A tag.</returns>'#10'function LabDotTag: string;'#10'implementation'#10'function LabDotTag: string;'#10'begin'#10 +
    '  Result := ''dot'';'#10'end;'#10'end.'#10;
  CASES: array[0..3] of string = ('uc', 'mc', 'ov', 'pu');

function Ids: TArray<string>;
begin
  Result:= nil;
  for var C: string in CASES do
  begin
    for var K: Integer:= 0 to 5 do  // dl:ok magic-literal@7147 -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
      Result:= Result + [C + IntToStr(K)];
    Result:= Result + ['pc-' + C];
  end;
  Result:= Result + ['pc1a', 'pc1b', 'pb1', 'pb2', 'op1'];
end;

procedure NewTree(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var U: string in ['LabCtorOwner', 'LabCtorChild'] do
    TFile.Copy(TDLPaths.Repo('docs\examples\cycle-lab\' + U + '.pas'), TPath.Combine(pDir, U + '.pas'), True);
  TAgDcc.SetText(TPath.Combine(pDir, 'Lab.FChild.pas'), DOT_UNIT);
  TAgDcc.SetText(TPath.Combine(pDir, 'CtorLab.dpr'), CTOR_DPR);
  TAgDcc.WriteLabDproj(pDir, 'CtorLab', '{4B7D2E19-6A3C-4F58-9E01-3D8C5B7A2F64}', ['Lab.FChild', 'LabCtorOwner', 'LabCtorChild']);
end;

/// <summary>149-CY-10: the child becomes a suspended TThread whose Execute overrides the library's (pVis = its section).</summary>
procedure SetOverrideShape(const pDir, pVis: string);
begin
  var Ch: string:= TPath.Combine(pDir, 'LabCtorChild.pas');
  TAgDcc.MustEdit(Ch, 'interface'#10#10'type'#10'  TLabCtorChild = class'#10, 'interface'#10#10'uses'#10'  System.Classes;'#10#10'type'#10'  TLabCtorChild = class(TThread)'#10);
  TAgDcc.MustEdit(Ch, '  public'#10'    constructor Create(pOwner: TObject);', '  ' + pVis + #10'    procedure Execute; override;'#10'  public'#10'    constructor Create(pOwner: TObject);');
  TAgDcc.MustEdit(Ch, '  inherited Create;'#10'  FOwner := pOwner;'#10'end;', '  inherited Create(True);'#10'  FOwner := pOwner;'#10'end;'#10#10 +
    'procedure TLabCtorChild.Execute;'#10'begin'#10'  if not Terminated then Writeln(''[ov] ran'');'#10'end;');
  var Ow: string:= TPath.Combine(pDir, OWN);
  TAgDcc.MustEdit(Ow, 'uses'#10'  LabCtorChild;', 'uses'#10'  System.Classes,'#10'  LabCtorChild;');
  TAgDcc.MustEdit(Ow, TOUCH, '  FAct := nil;'#10'  if Assigned(FAct) then FAct.Execute;'#10 + TOUCH);
  TAgDcc.MustEdit(Ow, '    FChild: TLabCtorChild;', '    FChild: TLabCtorChild;'#10'    FAct  : TBasicAction;');
end;

/// <summary>150-CY-10c: the child overrides TObject.ToString in its PUBLIC section.</summary>
procedure SetPublicOverrideShape(const pDir: string);
begin
  var Ch: string:= TPath.Combine(pDir, 'LabCtorChild.pas');
  TAgDcc.MustEdit(Ch, '  public'#10'    constructor Create(pOwner: TObject);', '  public'#10'    function ToString: string; override;'#10'    constructor Create(pOwner: TObject);');
  TAgDcc.MustEdit(Ch, '  inherited Create;'#10'  FOwner := pOwner;'#10'end;', '  inherited Create;'#10'  FOwner := pOwner;'#10'end;'#10#10 +
    'function TLabCtorChild.ToString: string;'#10'begin'#10'  Result := ''child'';'#10'end;');
  var Ow: string:= TPath.Combine(pDir, OWN);
  TAgDcc.MustEdit(Ow, 'uses'#10'  LabCtorChild;', 'uses'#10'  System.Classes,'#10'  LabCtorChild;');
  TAgDcc.MustEdit(Ow, TOUCH, '  FAct := nil;'#10'  if Assigned(FAct) then Writeln(FAct.ToString);'#10 + TOUCH);
  TAgDcc.MustEdit(Ow, '    FChild: TLabCtorChild;', '    FChild: TLabCtorChild;'#10'    FAct  : TBasicAction;');
end;

procedure Prep(const pCase, pDir: string);
begin
  var Ow: string:= TPath.Combine(pDir, OWN);
  if pCase = 'uc' then  // dl:ok string-if-chain@dd65 -- TESTCONVAG: four fixed fixture case names, mirrors the runner switch
  begin
    TAgDcc.MustEdit(Ow, 'uses'#10'  LabCtorChild;', 'uses'#10'  LabCtorChild,'#10'  Lab.FChild;');
    TAgDcc.MustEdit(Ow, '  Result := ''owner'';', '  Result := ''owner '' + LabDotTag;');
  end
  else if pCase = 'mc' then
    TAgDcc.MustEdit(Ow, TOUCH, '  { the old way:'#10'      Writeln(TObject(FChild).ClassName);'#10'    is gone }'#10 + TOUCH)
  else if pCase = 'ov' then
    SetOverrideShape(pDir, 'protected')
  else
    SetPublicOverrideShape(pDir);
end;

procedure TDLT170agCyclefixCtorinvDefaultDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agctordef');
  try
    for var C: string in CASES do
    begin
      var Base: string:= Fx.P(C + '-base');
      var Edit: string:= Fx.P(C + '-edit');
      for var D: string in [Base, Edit] do
      begin
        NewTree(D);
        Prep(C, D);
      end;
      var Errs: string;
      FRec.Add(C + '0', TAgDcc.Build(Fx, TPath.Combine(Base, 'CtorLab.dproj'), Errs), Errs);
      var Out0: string:= TAgDcc.ProgramOut(TPath.Combine(Base, 'CtorLab.dproj'));
      var Dproj: string:= TPath.Combine(Edit, 'CtorLab.dproj');
      var Pt: string:= TAgDcc.Plan(Fx, Dproj, C + '-plan', AG_LIBRARY_WIN64);
      FRec.Add(C + '1', Pt.Contains('**Constructor inversion:**') and not Pt.Contains('Fix it: not available'), TAgDcc.RefusalLine(Pt));
      var ApExit: Integer;
      var ApOut: string;
      TAgDcc.Apply(Fx, Dproj, C + '-apply', AG_LIBRARY_WIN64, ApExit, ApOut);
      FRec.Add(C + '2', ApExit = 0, 'exit=' + IntToStr(ApExit) + ' ' + TAgDcc.TailLines(ApOut, 3));  // dl:ok magic-literal@9b22 -- TESTCONVAG: scripted-fixture tail-line count of a twin that mirrors the runner check by check
      var Ft: string:= TFile.ReadAllText(TPath.Combine(Edit, OWN));
      FRec.Add(C + '3', Ft.Contains('NewTLabCtorChildPtr(Self)'), 'the consumer calls the pointer');
      FRec.Add(C + '4', TAgDcc.Build(Fx, Dproj, Errs), Errs);
      var Out1: string:= TAgDcc.ProgramOut(Dproj);
      FRec.Add(C + '5', (Out0 <> AG_NO_EXE) and (Out1 = Out0), 'stdout of the applied build differs');
      if C = 'uc' then
      begin
        if ApExit <> 0 then
        begin
          FRec.Add('pc1a', False, 'nothing was applied');
          FRec.Add('pc1b', False, 'nothing was applied');
        end
        else
        begin
          TAgDcc.MustEdit(TPath.Combine(Edit, 'LabCtorChild.pas'), '  NewTLabCtorChildPtr := NewTLabCtorChild;', '');
          FRec.Add('pc1a', TAgDcc.Build(Fx, Dproj, Errs), Errs);
          var OutC: string:= TAgDcc.ProgramOut(Dproj);
          FRec.Add('pc1b', (OutC <> AG_NO_EXE) and (OutC <> Out0), 'stdout must DIFFER (the compare has teeth)');
        end;
      end;
      // positive control: the same tree with the slot's name in code still refuses
      var Ctl: string:= Fx.P(C + '-ctl');
      NewTree(Ctl);
      Prep(C, Ctl);
      TAgDcc.MustEdit(TPath.Combine(Ctl, OWN), TOUCH, TOUCH + #10 + CAST_LINE);
      var Pc: string:= TAgDcc.Plan(Fx, TPath.Combine(Ctl, 'CtorLab.dproj'), C + '-ctl', AG_LIBRARY_WIN64);
      var Cl: Integer:= 0;
      var Lines: TArray<string>:= TAg.Lf(TFile.ReadAllText(TPath.Combine(Ctl, OWN))).Split([#10]);
      for var K: Integer:= 0 to High(Lines) do
        if Lines[K] = CAST_LINE then
          Cl:= K + 1;
      FRec.Add('pc-' + C, TAg.Rx(Pc, 'refused: ctor-inversion-surface -- .*LabCtorOwner\.pas:' + IntToStr(Cl) + '\b'),
        'a real use of the slot (line ' + IntToStr(Cl) + ') ' + TAgDcc.RefusalLine(Pc));
    end;
    // refused without the flag: a published field read through the slot
    var Pb: string:= Fx.P('pb-edit');
    NewTree(Pb);
    TAgDcc.MustEdit(TPath.Combine(Pb, 'LabCtorChild.pas'), '  public'#10'    constructor Create(pOwner: TObject);',
      '  public'#10'    constructor Create(pOwner: TObject);'#10'  published'#10'    Src: TObject;'#10'  public');
    TAgDcc.MustEdit(TPath.Combine(Pb, OWN), TOUCH, '  if FChild.Src = nil then Writeln(''[pb] no src'');'#10 + TOUCH);
    var Ppb: string:= TAgDcc.Plan(Fx, TPath.Combine(Pb, 'CtorLab.dproj'), 'pb', AG_LIBRARY_WIN64);
    FRec.Add('pb1', Ppb.Contains('Fix it: not available'), 'the plan is not mechanical');
    FRec.Add('pb2', TAg.Rx(Ppb, 'field `Src` is published'), TAgDcc.RefusalLine(Ppb));
    // refused without the flag: a PUBLIC override
    var Op: string:= Fx.P('op-edit');
    NewTree(Op);
    SetOverrideShape(Op, 'public');
    var Pop: string:= TAgDcc.Plan(Fx, TPath.Combine(Op, 'CtorLab.dproj'), 'op', AG_LIBRARY_WIN64);
    FRec.Add('op1', Pop.Contains('Fix it: not available') and TAg.Rx(Pop, 'method `Execute` already carries directives \(override\)'),
      TAgDcc.RefusalLine(Pop));
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixCtorinvDefaultDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixCtorinvDefaultDccTest.TT170agCyclefixCtorinvDefaultDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixCtorinvDefaultDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixCtorinvDefaultDccTest);

end.
