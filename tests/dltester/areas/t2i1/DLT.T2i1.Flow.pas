unit DLT.T2i1.Flow;

/// <summary>The eight FLOW rules of 1.54 (managed-result-read-first, same-variable-two-var-params, address-of-nested-routine, var-param-never-written, value-param-assigned, constant-return, redundant-field-init, absolute-overlay) fire on exactly the "// FIRE rule" lines of tests\fixtures\v154\FLOW, once per line; three of them need the index; three are OFF by default (five before 2.7) and --enable turns them on.</summary>
/// <remarks>Twin of tests\autotest\run_v154_FLOW.ps1. The per-line "fires" checks of the runner are folded into one check per rule ("fires every FIRE line"), so 8 x 4 + 8 + 8 + 5 = 53 tests stand for the runner's Check lines. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_FLOW.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1FlowTest = class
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
    procedure I1FlowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2i1.Common;

const
  AllRules: array[0..7] of string = ('managed-result-read-first', 'same-variable-two-var-params', 'address-of-nested-routine', 'var-param-never-written',
    'value-param-assigned', 'constant-return', 'redundant-field-init', 'absolute-overlay');
  NeedIndex: array[0..2] of string = ('same-variable-two-var-params', 'var-param-never-written', 'constant-return');
  { named with --enable; the first two are ON in the catalogue since 1.67 and run unasked since 2.7 (CLAIMS27-A) }
  OffRules: array[0..4] of string = ('var-param-never-written', 'redundant-field-init', 'value-param-assigned', 'constant-return', 'absolute-overlay');
  DefaultOff: array[0..2] of string = ('value-param-assigned', 'constant-return', 'absolute-overlay');
  MinControls = 3;

function InList(const pList: array of string; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S = pItem then
      Exit(True);
end;

procedure TDLT2i1FlowTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2iflow');
  try
    Fx.CopyFixture('tests\fixtures\v154\FLOW', 'src');
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('p.sqlite');  // dl:ok duplicate-code@bfd8 -- REVIEWED 2026-12-03 DTEST2i: the same compare-rule loop as DLT.T2i1.Expr: each twin mirrors its runner
    var Cfg: string:= Fx.P('cfg.json');
    Fx.Put('cfg.json', '{}');
    Fx.Index(Src, Db);
    for var Rule: string in AllRules do
    begin
      var Want: TArray<string>:= TT2i.Wanted(Src, Rule);
      var Got: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--rule', Rule]);
      FRec.Add('W:' + Rule + ':n', Length(Want) >= MinControls, Rule + ' has at least three firing controls: ' + IntToStr(Length(Want)));
      var Missed: TArray<string>:= TT2i.Minus(Want, Got);
      FRec.Add('W:' + Rule + ':fires', Length(Missed) = 0, 'does not fire: ' + TT2i.Join(Missed));
      var Extra: TArray<string>:= TT2i.Minus(Got, Want);
      FRec.Add('W:' + Rule + ':silent', Length(Extra) = 0, Rule + ' fires elsewhere: ' + TT2i.Join(Extra));
      var Twice: TArray<string>:= TT2i.Dups(Got);
      FRec.Add('W:' + Rule + ':once', Length(Twice) = 0, Rule + ' reports a line twice: ' + TT2i.Join(Twice));
    end;
    var OtherDb: string:= TT2i.LoneDb(Fx, 'other', 'other.sqlite');
    for var Rule: string in AllRules do
    begin
      var Want: TArray<string>:= TT2i.Wanted(Src, Rule);
      var FileName: string:= Want[0].Substring(0, Want[0].IndexOf(':'));
      Want:= TT2i.WithPrefix(Want, FileName + ':');
      var Got: TArray<string>:= TT2i.Found(Fx, ['lint', TPath.Combine(Src, FileName), '--db', OtherDb, '--config', Cfg, '--rule', Rule]);
      if InList(NeedIndex, Rule) then
        FRec.Add('N:' + Rule, Length(Got) = 0, Rule + ' is not silent without the index: ' + TT2i.Join(Got))
      else
        FRec.Add('N:' + Rule, TT2i.Join(TT2i.Sorted(Got), ' ') = TT2i.Join(TT2i.Sorted(Want), ' '), Rule + ' without the index: ' + TT2i.Join(Got));
    end;
    var Default: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--config', Cfg]);
    for var Rule: string in AllRules do
    begin
      var N: Integer:= Length(TT2i.OfRule(Default, Rule));
      if InList(DefaultOff, Rule) then
        FRec.Add('D:' + Rule, N = 0, Rule + ' is not OFF by default: ' + IntToStr(N) + ' findings')
      else
        FRec.Add('D:' + Rule, N = Length(TT2i.Wanted(Src, Rule)), Rule + ' is not ON by default: ' + IntToStr(N) + ' findings');
    end;
    var On: TArray<string>:= TT2i.Found(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--enable', string.Join(',', OffRules)]);
    for var Rule: string in OffRules do
    begin
      var N: Integer:= Length(TT2i.OfRule(On, Rule));
      FRec.Add('E:' + Rule, N = Length(TT2i.Wanted(Src, Rule)), '--enable did not turn ' + Rule + ' on: ' + IntToStr(N) + ' findings');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2i1FlowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1FlowTest.I1FlowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function FlowIds: TArray<string>;
begin
  Result:= nil;
  for var Rule: string in AllRules do
    Result:= Result + ['W:' + Rule + ':n', 'W:' + Rule + ':fires', 'W:' + Rule + ':silent', 'W:' + Rule + ':once'];
  for var Rule: string in AllRules do
    Result:= Result + ['N:' + Rule];
  for var Rule: string in AllRules do
    Result:= Result + ['D:' + Rule];
  for var Rule: string in OffRules do
    Result:= Result + ['E:' + Rule];
end;

initialization
  TC4Registry.Add('I1FlowCheck', FlowIds);
  TDUnitX.RegisterTestFixture(TDLT2i1FlowTest);

end.
// positive-control: managed-result-read-first
// positive-control: same-variable-two-var-params
// positive-control: address-of-nested-routine
// positive-control: var-param-never-written
// positive-control: value-param-assigned
// positive-control: constant-return
// positive-control: redundant-field-init
// positive-control: absolute-overlay
