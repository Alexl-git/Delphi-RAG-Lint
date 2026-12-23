unit DLT.T170ag.CyclefixCtorinvDcc;

/// <summary>Twin of the retired tests/autotest/run_cyclefix_ctorinv_dcc.ps1: B8 constructor inversion. Four accepted trees (ctor, str, init, impl) are
/// planned, applied through the dcc gate, rebuilt and compared byte for byte; ten refused shapes (r1-r10) must say `ctor-inversion-surface` and name the
/// site; `TX.ClassName` alone keeps the old blocked-symbol text (k1); a positive control (the pointer assignment removed) changes stdout.</summary>
/// <remarks>69 checks -> 69 tests, check for check (the runner's loops expand: four trees of 8 checks plus 4 text checks of str, pc1a / pc1b, ten
/// refusals of 3 checks, k1). Trees: docs\examples\cycle-lab LabCtorOwner / LabCtorChild / LabCtorStrOwner / LabCtorStrChild with a generated
/// CtorLab.dpr / .dproj. Every msbuild goes through the dcc gate; `cycles --fix --apply` is a spawned engine under the same gate; the platform library DB
/// is passed read only (the runner copied it). RAD Studio or the library DB missing records the runner's SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_ctorinv_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixCtorinvDccTest = class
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
    procedure TT170agCyclefixCtorinvDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc,  // dl:unit DLT.T170ag.Dcc accepted
  DLT.T170ag.Ps02Common;

const
  OWN = 'LabCtorStrOwner.pas';
  KID = 'LabCtorStrChild.pas';
  DPR_CTOR = 'program CtorLab;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  LabCtorOwner in ''LabCtorOwner.pas'','#10 +
    '  LabCtorChild in ''LabCtorChild.pas'';'#10'var'#10'  O: TLabCtorOwner;'#10'begin'#10'  try'#10'    O := TLabCtorOwner.Create;'#10 +
    '    try'#10'      O.Poke;'#10'    finally'#10'      O.Free;'#10'    end;'#10'  except'#10'    on E: Exception do Writeln(''died: '', E.ClassName);'#10 +
    '  end;'#10'end.'#10;
  DPR_STR = 'program CtorLab;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  LabCtorStrOwner in ''LabCtorStrOwner.pas'','#10 +
    '  LabCtorStrChild in ''LabCtorStrChild.pas'';'#10'var'#10'  O: TLabCtorStrOwner;'#10'begin'#10'  try'#10'    O := TLabCtorStrOwner.Create;'#10 +
    '    try'#10'      O.Run;'#10'    finally'#10'      O.Free;'#10'    end;'#10'  except'#10'    on E: Exception do Writeln(''died: '', E.ClassName);'#10 +
    '  end;'#10'end.'#10;
  GUID_CTOR = '{7C3E9AB6-4D8F-4125-AEBC-905D3F2B4CA7}';
  TAGS: array[0..3] of string = ('ctor', 'str', 'init', 'impl');
  KEEP: array[0..3] of string = ('FChild.Configure(''TLabCtorStrChild.Create(nil)'', 1);', 'NewTLabCtorStrArgPtr(''TLabCtorStrArg.Create'', 2);',
    'NewTLabCtorStrBarePtr();', '// TLabCtorStrArg.Create in a comment');
  REFUSED_LINES: array[1..10] of string = ('LabCtorStrOwner.pas:', 'LabCtorStrOwner.pas:', 'LabCtorStrOwner.pas:', 'overloaded',
    'in the initialization section', 'does not list', 'of this cycle', 'LabCtorStrOwner.pas:', 'LabCtorStrOwner.pas:', 'cannot move');

function Ids: TArray<string>;
begin
  Result:= nil;
  for var T: string in TAGS do
  begin
    Result:= Result + [T + '0', T + '1', T + '2', T + '3'];
    if T = 'str' then
      for var K: Integer:= 1 to Length(KEEP) do
        Result:= Result + [T + '3b' + IntToStr(K)];
    Result:= Result + [T + '4', T + '5', T + '6', T + '7'];
    if T = 'ctor' then
      Result:= Result + ['pc1a', 'pc1b'];
  end;
  for var R: Integer:= 1 to 10 do  // dl:ok magic-literal@ff79 -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAG: the runner's ten refused shapes
    Result:= Result + ['r' + IntToStr(R) + '1', 'r' + IntToStr(R) + '2', 'r' + IntToStr(R) + '3'];
  Result:= Result + ['k1'];
end;

procedure NewTree(const pDir, pDpr: string; const pUnits: array of string);
begin
  TDirectory.CreateDirectory(pDir);
  for var U: string in pUnits do
    TFile.Copy(TDLPaths.Repo('docs\examples\cycle-lab\' + U + '.pas'), TPath.Combine(pDir, U + '.pas'), True);
  TAgDcc.SetText(TPath.Combine(pDir, 'CtorLab.dpr'), pDpr);
  TAgDcc.WriteLabDproj(pDir, 'CtorLab', GUID_CTOR, pUnits);
end;

procedure NewCtor(const pDir: string);
begin
  NewTree(pDir, DPR_CTOR, ['LabCtorOwner', 'LabCtorChild']);
end;

procedure NewStr(const pDir: string);
begin
  NewTree(pDir, DPR_STR, ['LabCtorStrOwner', 'LabCtorStrChild']);
end;

/// <summary>The tree and the Prep of one accepted tag.</summary>
procedure PrepAccepted(const pTag, pDir: string);
begin
  if (pTag = 'ctor') or (pTag = 'impl') then
    NewCtor(pDir)
  else
    NewStr(pDir);
  if pTag = 'init' then
    TAgDcc.MustEdit(TPath.Combine(pDir, KID), 'Writeln(''[bare] ping of '', TLabCtorStrOwner.Label_);'#10'end;'#10,
      'Writeln(''[bare] ping of '', TLabCtorStrOwner.Label_);'#10'end;'#10#10'initialization'#10'  Writeln(''[child] init'');'#10)
  else if pTag = 'impl' then
  begin
    var U: string:= TPath.Combine(pDir, 'LabCtorOwner.pas');
    TAgDcc.MustEdit(U, 'interface'#10#10'uses'#10'  LabCtorChild;'#10#10'type', 'interface'#10#10'type');
    TAgDcc.MustEdit(U, '  private'#10'    FChild: TLabCtorChild;'#10'  public'#10'    constructor Create;'#10'    destructor Destroy; override;'#10, '  public'#10);
    TAgDcc.MustEdit(U, 'implementation'#10#10'constructor TLabCtorOwner.Create;'#10'begin'#10'  inherited Create;'#10'  FChild := TLabCtorChild.Create(Self);'#10 +
      'end;'#10#10'destructor TLabCtorOwner.Destroy;'#10'begin'#10'  FChild.Free;'#10'  inherited;'#10'end;'#10, 'implementation'#10#10'uses'#10'  LabCtorChild;'#10);
    TAgDcc.MustEdit(U, 'procedure TLabCtorOwner.Poke;'#10'begin'#10'  FChild.Touch;'#10'end;', 'procedure TLabCtorOwner.Poke;'#10'var'#10'  Child: TLabCtorChild;'#10 +
      'begin'#10'  Child := TLabCtorChild.Create(Self);'#10'  try'#10'    Child.Touch;'#10'  finally'#10'    Child.Free;'#10'  end;'#10'end;');
    TAgDcc.MustEdit(TPath.Combine(pDir, 'LabCtorChild.pas'), 'Writeln(''[ctor] touched by '', TLabCtorOwner(FOwner).Title);',
      'Writeln(''[ctor] touched by '', TLabCtorOwner.ClassName, '' '', TLabCtorOwner(FOwner).Title);');
  end;
end;

/// <summary>The edit of refused shape pIdx on a fresh str tree.</summary>
procedure PrepRefused(pIdx: Integer; const pDir: string);
begin
  var Ow: string:= TPath.Combine(pDir, OWN);
  var Kd: string:= TPath.Combine(pDir, KID);
  case pIdx of
    1: TAgDcc.MustEdit(Ow, '  FBare.Ping;', '  FBare.Ping;'#10'  TLabCtorStrChild.Create(nil).Greet;');  // dl:ok case-magic-numbers@5bcb -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
    2:  // dl:ok case-magic-numbers@0c9d -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
      begin
        TAgDcc.MustEdit(Ow, '  System.SysUtils;'#10#10'constructor', '  System.SysUtils;'#10#10'var'#10'  GArg: TLabCtorStrArg;'#10#10'constructor');
        TAgDcc.MustEdit(Ow, '  FBare.Ping;', '  FBare.Ping;'#10'  GArg := TLabCtorStrArg.Create(''g'');'#10'  GArg.Free;');
      end;
    3:  // dl:ok case-magic-numbers@d94a -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
      begin
        TAgDcc.MustEdit(Ow, '  System.SysUtils;'#10#10'constructor', '  System.SysUtils;'#10#10'procedure Fill(var pArg: TLabCtorStrArg);'#10'begin'#10'  pArg := nil;'#10'end;'#10#10'constructor');
        TAgDcc.MustEdit(Ow, '  FBare.Ping;', '  FBare.Ping;'#10'  Fill(FArg);');
      end;
    4:  // dl:ok case-magic-numbers@4409 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
      begin
        TAgDcc.MustEdit(Kd, '    constructor Create(const pText: string; pId: Integer = 7);', '    constructor Create(const pText: string; pId: Integer = 7); overload;'#10'    constructor Create(pId: Integer); overload;');
        TAgDcc.MustEdit(Kd, 'procedure TLabCtorStrArg.Show;', 'constructor TLabCtorStrArg.Create(pId: Integer);'#10'begin'#10'  inherited Create;'#10'  FText := IntToStr(pId);'#10'end;'#10#10'procedure TLabCtorStrArg.Show;');
      end;
    5: TAgDcc.MustEdit(Ow, '  Result := ''owner'';'#10'end;'#10, '  Result := ''owner'';'#10'end;'#10#10'initialization'#10'  TLabCtorStrOwner.Create.Free;'#10);  // dl:ok case-magic-numbers@84d2 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
    6: TAgDcc.MustEdit(TPath.Combine(pDir, 'CtorLab.dpr'), '  LabCtorStrChild in ''LabCtorStrChild.pas'';', '  System.Classes;');  // dl:ok case-magic-numbers@ce48 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
    7:  // dl:ok case-magic-numbers@70fb -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
      begin
        TAgDcc.MustEdit(Kd, '    constructor Create;'#10, '    constructor Create(pOwner: TLabCtorStrArg);'#10);
        TAgDcc.MustEdit(Kd, 'constructor TLabCtorStrBare.Create;', 'constructor TLabCtorStrBare.Create(pOwner: TLabCtorStrArg);');
        TAgDcc.MustEdit(Ow, 'FBare := TLabCtorStrBare.Create;', 'FBare := TLabCtorStrBare.Create(nil);');
      end;
    8: TAgDcc.MustEdit(Ow, '  FChild.Greet;', '  FChild.Name := ''x'';'#10'  FChild.Greet;');  // dl:ok case-magic-numbers@8ffb -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
    9:  // dl:ok case-magic-numbers@5276 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the case labels are the runner numbered fixture variants
      begin
        TAgDcc.MustEdit(Ow, '    procedure Run;'#10, '    procedure Run;'#10'    /// <summary>Makes one.</summary>'#10'    /// <returns>A new child.</returns>'#10'    function Make: TLabCtorStrBare;'#10);
        TAgDcc.MustEdit(Ow, 'class function TLabCtorStrOwner.Label_: string;', 'function TLabCtorStrOwner.Make: TLabCtorStrBare;'#10'begin'#10'  Result := TLabCtorStrBare.Create;'#10'end;'#10#10'class function TLabCtorStrOwner.Label_: string;');
      end;
  else
    begin
      TAgDcc.MustEdit(Kd, '    procedure Greet;'#10, '    procedure Greet;'#10'    /// <summary>Takes an argument object.</summary>'#10'    /// <param name="pArg">Ignored.</param>'#10'    procedure Attach(pArg: TObject; pBare: TLabCtorStrBare);'#10);
      TAgDcc.MustEdit(Kd, 'procedure TLabCtorStrChild.Greet;', 'procedure TLabCtorStrChild.Attach(pArg: TObject; pBare: TLabCtorStrBare);'#10'begin'#10'end;'#10#10'procedure TLabCtorStrChild.Greet;');
      TAgDcc.MustEdit(Kd, '  TLabCtorStrChild = class(TComponent)', '  TLabCtorStrBare = class;'#10#10'  TLabCtorStrChild = class(TComponent)');
      TAgDcc.MustEdit(Ow, '  FChild.Greet;', '  FChild.Attach(nil, nil);'#10'  FChild.Greet;');
    end;
  end;
end;

/// <summary>The consumer file, the pointer text and the extra texts of one accepted tag.</summary>
procedure AcceptedFacts(const pTag: string; out pFile, pPtr: string);
begin
  if (pTag = 'ctor') or (pTag = 'impl') then
  begin
    pFile:= 'LabCtorOwner.pas';
    pPtr:= 'NewTLabCtorChildPtr(Self)';
  end
  else
  begin
    pFile:= OWN;
    pPtr:= 'NewTLabCtorStrChildPtr(nil)';
  end;
end;

procedure RunAccepted(pRec: TC4Rec; pFx: TT4e6Fx; const pT: string);
begin
  var Base: string:= pFx.P(pT + '-base');
  var Edit: string:= pFx.P(pT + '-edit');
  PrepAccepted(pT, Base);
  PrepAccepted(pT, Edit);
  var Errs: string;
  var Built1: Boolean:= TAgDcc.Build(pFx, TPath.Combine(Base, 'CtorLab.dproj'), Errs);
  pRec.Add(pT + '0', Built1, Errs);
  var Out0: string:= TAgDcc.ProgramOut(TPath.Combine(Base, 'CtorLab.dproj'));
  var Dproj: string:= TPath.Combine(Edit, 'CtorLab.dproj');
  var Code: Integer;
  var PlanTxt: string:= TPs02.PlanOf(pFx, Dproj, pT + '-plan', TPs02.LibDb, [], Code);
  pRec.Add(pT + '1', PlanTxt.Contains('**Constructor inversion:**') and not PlanTxt.Contains('Fix it: not available'), TAgDcc.RefusalLine(PlanTxt));
  var ApExit: Integer;
  var ApOut: string;
  TPs02.ApplyOf(pFx, Dproj, pT + '-apply', ['--no-backup', '--build-timeout', '600', '--cycle', '1'], ApExit, ApOut);
  pRec.Add(pT + '2', ApExit = 0, 'exit=' + IntToStr(ApExit) + ' ' + TAgDcc.TailLines(ApOut, 4));  // dl:ok magic-literal@9bf3 -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAG: the runner's tail-line count
  var CFile: string;
  var CPtr: string;
  AcceptedFacts(pT, CFile, CPtr);
  var Ft: string:= TFile.ReadAllText(TPath.Combine(Edit, CFile));
  pRec.Add(pT + '3', Ft.Contains(CPtr), CPtr);
  if pT = 'str' then
    for var K: Integer:= 0 to High(KEEP) do
      pRec.Add(pT + '3b' + IntToStr(K + 1), Ft.Contains(KEEP[K]), 'text in the applied consumer: ' + KEEP[K]);
  var Code2: string:= '';
  for var L: string in TAg.Lf(Ft).Split([#10]) do
    Code2:= Code2 + TRegEx.Replace(TRegEx.Replace(L, '//.*$', ''), '''[^'']*''', '''''') + #10;  // dl:ok concat-in-loop@8b99, regex-created-in-loop@8b99 -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAG: a consumer of a few hundred lines; REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
  pRec.Add(pT + '4', not TAg.Rx(Code2, '(?i)\buses\b[^;]*\bLab(CtorChild|CtorStrChild)\b(?!\.)'), 'the consumer''s code no longer names the unit of the class');
  var Cy: string:= TAgDcc.CyclesText(pFx, Dproj, pT + '-after', False);
  pRec.Add(pT + '5', TAg.Rx(Cy, '(?i)No circular|0 circular|no circular'), 'the cycle is gone: ' + Cy.Trim);
  var Built2: Boolean:= TAgDcc.Build(pFx, Dproj, Errs);
  pRec.Add(pT + '6', Built2, Errs);
  var Out1: string:= TAgDcc.ProgramOut(Dproj);
  pRec.Add(pT + '7', (Out0 <> AG_NO_EXE) and (Out1 = Out0), 'stdout of the applied build differs');
  if pT = 'ctor' then
  begin
    TAgDcc.MustEdit(TPath.Combine(Edit, 'LabCtorChild.pas'), '  NewTLabCtorChildPtr := NewTLabCtorChild;', '');
    var Built3: Boolean:= TAgDcc.Build(pFx, Dproj, Errs);
    pRec.Add('pc1a', Built3, Errs);
    var OutC: string:= TAgDcc.ProgramOut(Dproj);
    pRec.Add('pc1b', (OutC <> AG_NO_EXE) and (OutC <> Out0), 'stdout must DIFFER (the compare has teeth)');
  end;
end;

procedure RunRefused(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  for var R: Integer:= 1 to 10 do  // dl:ok magic-literal@ff79 -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAG: the runner's ten refused shapes
  begin
    var Rt: string:= 'r' + IntToStr(R);
    var D: string:= pFx.P(Rt + '-edit');
    NewStr(D);
    PrepRefused(R, D);
    var Code: Integer;
    var Rp: string:= TPs02.PlanOf(pFx, TPath.Combine(D, 'CtorLab.dproj'), Rt, TPs02.LibDb, [], Code);
    var Line: string:= REFUSED_LINES[R];
    pRec.Add(Rt + '1', TAg.Rx(Rp, 'refused: ctor-inversion-surface -- '), TAgDcc.RefusalLine(Rp));
    pRec.Add(Rt + '2', Rp.Contains(Line) and TAg.Rx(Rp, 'ctor-inversion-surface -- .*' + TRegEx.Escape(Line)), 'it names the site (' + Line + ')');
    pRec.Add(Rt + '3', Rp.Contains('Fix it: not available -- ctor-inversion-surface'), 'the cycle''s verdict is that refusal');
  end;
end;

procedure TDLT170agCyclefixCtorinvDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agctorinv');
  try
    for var T: string in TAGS do
      RunAccepted(FRec, Fx, T);
    RunRefused(FRec, Fx);
    var D: string:= Fx.P('k1-edit');
    NewStr(D);
    TAgDcc.MustEdit(TPath.Combine(D, OWN), 'FBare := TLabCtorStrBare.Create;', 'FBare := nil;'#10'  Writeln(TLabCtorStrBare.ClassName);');
    var Code: Integer;
    var Pt: string:= TPs02.PlanOf(Fx, TPath.Combine(D, 'CtorLab.dproj'), 'k1', TPs02.LibDb, [], Code);
    FRec.Add('k1', Pt.Contains('(the class itself, not an instance)') and not TAg.Rx(Pt, 'ctor-inversion-surface.*TLabCtorStrBare'),
      '`TX.ClassName` keeps the old text, not the new kind');
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixCtorinvDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixCtorinvDccTest.TT170agCyclefixCtorinvDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixCtorinvDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixCtorinvDccTest);

end.
