unit DLT.T3s2.FpTail;

/// <summary>Twin of run_v163_fp_tail.ps1 (1.63 FP-TAIL163): hardcoded-string skips DUnit/DUnitX assertion calls, programmer-error exception constructors and `CodeLocation:` diagnostics (fixtures tests\lint\hardcoded-string-v163-excl.pas negatives, -pos.pas positive controls) and method-pascalcase exempts a class method the sibling DFM binds through a non-On* event property (AfterScroll / BeforePost) while a method named by a non-event property (Afterward) and an unbound method still fire.</summary>
/// <remarks>Same 6 checks as the runner (H, D SANITY, D1-D4 -> 6 tests). The runner's H delegates to `run_lint_tests.ps1 -Filter hardcoded-string-v163*` (which also syncs rules into the exe folder); the twin lints the two fixtures itself with their .config.json and judges their .expected directives (the same directive kinds as DLT.Lint.Fixtures, DLT.T3s2.Common ExpectedProblems), and expects 2 fixtures with directives. The engine is the HERMETIC engine copy (the runner's Get-HermeticEngine), SPAWNED, with --library-db none as the runner. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_fp_tail.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2FpTailTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FpTailCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  FixPas = 'unit dmx;'#10'interface'#10'type'#10'  TDmX = class'#10'  public'#10 +
    '    procedure qryafterScroll(DataSet: TObject);'#10 +
    '    procedure checkBeforePost(DataSet: TObject);'#10 +
    '    procedure afterward(DataSet: TObject);'#10 +
    '    procedure notBound(DataSet: TObject);'#10 +
    '  end;'#10#10'implementation'#10#10 +
    'procedure TDmX.qryafterScroll(DataSet: TObject); begin end;'#10 +
    'procedure TDmX.checkBeforePost(DataSet: TObject); begin end;'#10 +
    'procedure TDmX.afterward(DataSet: TObject); begin end;'#10 +
    'procedure TDmX.notBound(DataSet: TObject); begin end;'#10#10'end.'#10;
  FixDfm = 'object DmX: TDmX'#10'  object qry: TFDQuery'#10'    AfterScroll = qryafterScroll'#10'    BeforePost = checkBeforePost'#10 +
    '    Afterward = afterward'#10'  end'#10'end'#10;

/// <summary>The H check: both hardcoded-string v163 fixtures hold their .expected directives (the runner's run_lint_tests.ps1 -Filter, which passes only on "2 pass / 0 fail").</summary>
function FixturesHold(pFx: TC4Fx; out pDetail: string): Boolean;
begin
  Result:= True;
  pDetail:= '';
  var Fixtures: TArray<string>:= ['hardcoded-string-v163-excl', 'hardcoded-string-v163-pos'];
  for var Name: string in Fixtures do
  begin
    var Path: string:= TDLPaths.Repo('tests\lint\' + Name + '.pas');
    var Rows: TArray<TTwinFind>:= TT3.Finds(pFx, ['lint', Path, '--config', TDLPaths.Repo('tests\lint\' + Name + '.config.json')], True);
    var P: string:= TT3s2.ExpectedProblems(Rows, TDLPaths.Repo('tests\lint\' + Name + '.expected'));
    if P <> '' then
    begin
      Result:= False;
      pDetail:= pDetail + Name + ': ' + P + ' ';
    end;
  end;
end;

procedure TDLT3s2FpTailTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2fptail');
  try
    var Detail: string;
    var Held: Boolean:= FixturesHold(Fx, Detail);
    FRec.Add('H: hardcoded-string v163 fixtures (excl negatives + pos controls)', Held, Detail);

    Fx.Put('dfm\dmx.pas', FixPas);
    Fx.Put('dfm\dmx.dfm', FixDfm);
    Fx.Cwd:= Fx.P('dfm');  // dl:ok duplicate-code@3901 -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
    var Db: string:= Fx.P('dmx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('dfm'), '--db', Db, '--library-db', 'none'], True);
    var Rows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', 'none'], True);
    FRec.Add('D SANITY: lint-all JSON parsed', Length(Rows) >= 1, 'no findings parsed');
    FRec.Add('D1: AfterScroll-bound qryafterScroll not method-pascalcase', TT3s2.CountAt(Rows, 'method-pascalcase', 6) = 0);
    FRec.Add('D2: BeforePost-bound checkBeforePost not method-pascalcase', TT3s2.CountAt(Rows, 'method-pascalcase', 7) = 0);
    FRec.Add('D3 CONTROL: afterward named by non-event property Afterward still fires', TT3s2.CountAt(Rows, 'method-pascalcase', 8) >= 1);
    FRec.Add('D4 CONTROL: unbound notBound still fires', TT3s2.CountAt(Rows, 'method-pascalcase', 9) >= 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2FpTailTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2FpTailTest.T1FpTailCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpTailCheck', ['H: hardcoded-string v163 fixtures (excl negatives + pos controls)', 'D SANITY: lint-all JSON parsed',
    'D1: AfterScroll-bound qryafterScroll not method-pascalcase', 'D2: BeforePost-bound checkBeforePost not method-pascalcase',
    'D3 CONTROL: afterward named by non-event property Afterward still fires', 'D4 CONTROL: unbound notBound still fires']);
  TDUnitX.RegisterTestFixture(TDLT3s2FpTailTest);

end.
