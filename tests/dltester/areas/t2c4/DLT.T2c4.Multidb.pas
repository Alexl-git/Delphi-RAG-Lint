unit DLT.T2c4.Multidb;

/// <summary>`convert-apply` with three --db files, each holding only ONE of the source type, the target type and the form
/// (dbApp first, as the historical bug needed): the instance is located, no false "not indexed" / "could not resolve a
/// unit" message appears, and a qualified #convert header still re-emits a BARE .dfm object header.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_multidb.ps1 (17 checks -> 17 tests, same expectations; the fixture is
/// written fresh into a scratch folder, the unit is passed by its relative name from the app folder, as the runner does).
/// The runs happen once, in order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_multidb.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4MultidbTest = class
  strict private
    FRec: TC4Rec;
    procedure Probe(const pFx: TC4Fx; const pLabel, pRules, pDbApp, pDbA, pDbB: string);
  public
    /// <summary>Writes and indexes the three folders and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure MultidbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  LIB_A = 'unit LibA;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TSrcBtn = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10'    FDown: Boolean;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'    property Down: Boolean read FDown write FDown;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  LIB_B = 'unit LibB;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TDstBtn = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10'    FDown: Boolean;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'    property Down: Boolean read FDown write FDown;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  MY_FORM = 'unit MyForm;'#10#10'interface'#10#10'uses'#10'  Classes, LibA;'#10#10'type'#10'  TMyForm = class(TForm)'#10'    btn1: TSrcBtn;'#10'  end;'#10#10 +
    'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
  MY_DFM = 'object MyForm: TMyForm'#10'  object btn1: TSrcBtn'#10'    Caption = ''Hi'''#10'    Down = True'#10'  end'#10'end'#10;
  RULES_BARE = '#convert TSrcBtn -> TDstBtn, LibB'#10'#link Caption <- Caption'#10'#link Down <- Down'#10;
  RULES_QUAL = '#convert LibA.TSrcBtn -> LibB.TDstBtn, LibB'#10'#link Caption <- Caption'#10'#link Down <- Down'#10;

procedure TDLT2c4MultidbTest.Probe(const pFx: TC4Fx; const pLabel, pRules, pDbApp, pDbA, pDbB: string);
begin
  pFx.Cwd:= pFx.P('app');
  var R: TC4Res:= pFx.Run(['convert-apply', '--unit', 'MyForm.pas', '--rules', pRules, '--db', pDbApp, '--db', pDbA, '--db', pDbB]);
  FRec.Add(pLabel + '1', R.Code = 0, 'exit=' + IntToStr(R.Code));
  FRec.Add(pLabel + '2', R.Out.Contains('1 instance(s) converted'), R.Out);
  FRec.Add(pLabel + '3', not C4Rx(R.Out, 'not indexed \(no skClass symbol found\)'), R.Out);
  FRec.Add(pLabel + '4', not C4Rx(R.Out, 'could not resolve a unit declaring'), R.Out);
  FRec.Add(pLabel + '5', not C4Rx(R.Out, '(?m)^ERROR:'), R.Out);
  // a .dfm object header is never qualified: ReemitComponent bare-tails the To type like FindConvertRuleFor
  FRec.Add(pLabel + '6', R.Out.Contains('object btn1: TDstBtn'), R.Out);
  FRec.Add(pLabel + '7', not R.Out.Contains('object btn1: LibB.TDstBtn'), R.Out);
end;

procedure TDLT2c4MultidbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4multidb');
  try
    Fx.Put('libA\LibA.pas', LIB_A);
    Fx.Put('libB\LibB.pas', LIB_B);
    Fx.Put('app\MyForm.pas', MY_FORM);
    Fx.Put('app\MyForm.dfm', MY_DFM);
    Fx.Put('rules-bare.txt', RULES_BARE);
    Fx.Put('rules-qualified.txt', RULES_QUAL);
    // each folder gets its OWN db: TSrcBtn only in dbA, TDstBtn only in dbB, the btn1 instance only in dbApp
    var DbA: string:= Fx.P('dbA.sqlite');
    var DbB: string:= Fx.P('dbB.sqlite');
    var DbApp: string:= Fx.P('dbApp.sqlite');
    var R: TC4Res:= Fx.Index(Fx.P('libA'), DbA);
    FRec.Add('IA', R.Code = 0, 'exit=' + IntToStr(R.Code) + '; ' + R.Out);
    R:= Fx.Index(Fx.P('libB'), DbB);
    FRec.Add('IB', R.Code = 0, 'exit=' + IntToStr(R.Code) + '; ' + R.Out);
    R:= Fx.Index(Fx.P('app'), DbApp);
    FRec.Add('IP', R.Code = 0, 'exit=' + IntToStr(R.Code) + '; ' + R.Out);
    Probe(Fx, 'bare', Fx.P('rules-bare.txt'), DbApp, DbA, DbB);
    Probe(Fx, 'qualified', Fx.P('rules-qualified.txt'), DbApp, DbA, DbB);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4MultidbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4MultidbTest.MultidbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('MultidbCheck', ['IA', 'IB', 'IP', 'bare1', 'bare2', 'bare3', 'bare4', 'bare5', 'bare6', 'bare7',
    'qualified1', 'qualified2', 'qualified3', 'qualified4', 'qualified5', 'qualified6', 'qualified7']);
  TDUnitX.RegisterTestFixture(TDLT2c4MultidbTest);

end.