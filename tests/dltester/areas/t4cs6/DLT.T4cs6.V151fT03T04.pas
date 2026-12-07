unit DLT.T4cs6.V151fT03T04;

/// <summary>Twin of run_v1511_V151F_t03_t04.ps1 (v1511 lane V151F, T03 + T04, plain `lint`, no index): form-object-without-field stays silent for TdxBar* / TdxLayout* objects without a name-reachable use but fires for a plain TLabel and a bar button whose name the unit uses by string; dataset-edit-without-post stays silent for an Edit whose dataset is posted in ANOTHER routine and fires for a lone Edit; --disable removes every finding (positive control).</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner Check names). The fixtures tests\autotest\fixtures\v1511-V151F\t03 and t04 are linted in place (read only); the rule list for T03 is switched off with a scratch config. The engine is spawned. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_V151F_t03_t04.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6V151fT03T04Test = class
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
    procedure T4cs6T03T04_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_T03_LABEL = 'T03 fires for Label1';
  ID_T03_BTN2 = 'T03 fires for dxBarButton2';
  ID_T03_MGR = 'T03 silent for dxBarManager1';
  ID_T03_BTN1 = 'T03 silent for dxBarButton1';
  ID_T03_LAYOUT = 'T03 silent for dxLayoutItem1';
  ID_T03_CTRL = 'T03 positive control: rule disabled -> no finding';
  ID_T04_HIT = 'T04 fires on the lone Edit';
  ID_T04_OK = 'T04 silent when posted in another routine';
  ID_T04_CTRL = 'T04 positive control: rule disabled -> no finding';
  RULE_T03 = 'form-object-without-field';
  RULE_T04 = 'dataset-edit-without-post';

/// <summary>The runner's Lines(): the rule's start lines in one file; --disable is passed without --rule, anything else with --rule.</summary>
function RuleLines(pFx: TC4Fx; const pFile, pRule, pFindFile: string; const pExtra: array of string): TArray<Integer>;
begin
  var A: TArray<string>:= ['lint', pFile, '--json'];
  if (Length(pExtra) > 0) and (pExtra[0] <> '--disable') then
    A:= A + ['--rule', pRule];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TT4cs6.Lines(TTwinKit.FindsOf(TT3.Go(pFx, A).StdOut), pRule, pFindFile);
end;

procedure TDLT4cs6V151fT03T04Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6t03t04');
  try
    var Root: string:= TDLPaths.Repo('tests\autotest\fixtures\v1511-V151F');
    var Pas: string:= Root + '\t03\UBars.pas';
    var Dfm: string:= Root + '\t03\UBars.dfm';
    Fx.Put('nolist.json', '{"form_object_without_field": {"use_default_list": false}}');
    var NoList: string:= Fx.P('nolist.json');
    var Got: TArray<Integer>:= RuleLines(Fx, Pas, RULE_T03, 'UBars.dfm', ['--enable', RULE_T03, '--config', NoList]);
    FRec.Add(ID_T03_LABEL, TT4cs6.Has(Got, TT4cs6.LineOf(Dfm, 'object Label1\b')), TT4cs6.Show(Got));
    FRec.Add(ID_T03_BTN2, TT4cs6.Has(Got, TT4cs6.LineOf(Dfm, 'object dxBarButton2\b')), TT4cs6.Show(Got));
    FRec.Add(ID_T03_MGR, not TT4cs6.Has(Got, TT4cs6.LineOf(Dfm, 'object dxBarManager1\b')), TT4cs6.Show(Got));
    FRec.Add(ID_T03_BTN1, not TT4cs6.Has(Got, TT4cs6.LineOf(Dfm, 'object dxBarButton1\b')), TT4cs6.Show(Got));
    FRec.Add(ID_T03_LAYOUT, not TT4cs6.Has(Got, TT4cs6.LineOf(Dfm, 'object dxLayoutItem1\b')), TT4cs6.Show(Got));
    var Off: TArray<Integer>:= RuleLines(Fx, Pas, RULE_T03, 'UBars.dfm', ['--disable', RULE_T03, '--config', NoList]);
    FRec.Add(ID_T03_CTRL, Length(Off) = 0, TT4cs6.Show(Off));

    Pas:= Root + '\t04\UEd.pas';
    Got:= RuleLines(Fx, Pas, RULE_T04, 'UEd.pas', ['--enable', RULE_T04]);
    FRec.Add(ID_T04_HIT, TT4cs6.Has(Got, TT4cs6.LineOf(Pas, '\{HIT\}')), TT4cs6.Show(Got));
    FRec.Add(ID_T04_OK, not TT4cs6.Has(Got, TT4cs6.LineOf(Pas, '\{OK\}')), TT4cs6.Show(Got));
    Off:= RuleLines(Fx, Pas, RULE_T04, 'UEd.pas', ['--disable', RULE_T04]);
    FRec.Add(ID_T04_CTRL, Length(Off) = 0, TT4cs6.Show(Off));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6V151fT03T04Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6V151fT03T04Test.T4cs6T03T04_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6T03T04_Check', [
    ID_T03_LABEL,
    ID_T03_BTN2,
    ID_T03_MGR,
    ID_T03_BTN1,
    ID_T03_LAYOUT,
    ID_T03_CTRL,
    ID_T04_HIT,
    ID_T04_OK,
    ID_T04_CTRL]);
  TDUnitX.RegisterTestFixture(TDLT4cs6V151fT03T04Test);

end.
