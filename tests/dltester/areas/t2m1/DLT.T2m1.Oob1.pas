unit DLT.T2m1.Oob1;

/// <summary>Twin of run_v156_OOB1.ps1: field-could-be-local (ON by default since 1.67, DEFAULTS167) and repeated-string-literal (OFF by default) against FIRE markers of tests\fixtures\v156\OOB1, the defaults control (field-could-be-local fires without --rule on exactly its FIRE lines, repeated-string-literal stays silent) and the catalogue.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_OOB1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Oob1Test = class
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
    procedure M1Oob1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T2m1.Fire;

// positive-control: field-could-be-local
// positive-control: repeated-string-literal
procedure TDLT2m1Oob1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT2mFire.Run(FRec, 't2moob1', 'tests\fixtures\v156\OOB1', ['field-could-be-local', 'repeated-string-literal'], [], ['repeated-string-literal'], 1, False, False, False, False, [2, 1]);
  var Fx: TC4Fx:= TC4Fx.Create('t2moob1d');
  try
    Fx.CopyFixture('tests\fixtures\v156\OOB1', 'src');
    Fx.Put('cfg.json', '{}');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var All: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Fx.P('cfg.json')]));
    var Fcl: TArray<string>:= nil;
    var Leak: TArray<string>:= nil;
    for var K: string in All do
      if K.EndsWith(' field-could-be-local') then
        Fcl:= Fcl + [K]
      else if K.EndsWith(' repeated-string-literal') then
        Leak:= Leak + [K];
    // field-could-be-local: ON by default since 1.67 (DEFAULTS167) -- the same lines as the --rule run; repeated-string-literal stays OFF
    var WantFcl: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), 'field-could-be-local');
    FRec.Add('field-could-be-local fires without --rule', (Length(WantFcl) > 0) and (Length(TTwinKit.Minus(WantFcl, Fcl)) = 0) and (Length(TTwinKit.Minus(Fcl, WantFcl)) = 0),
      'missed: ' + TTwinKit.Join(TTwinKit.Minus(WantFcl, Fcl)) + ' extra: ' + TTwinKit.Join(TTwinKit.Minus(Fcl, WantFcl)));
    FRec.Add('repeated-string-literal silent without --rule', Length(Leak) = 0, TTwinKit.Join(Leak));
    var Cat: string:= TTwinKit.Eng(Fx, ['rules', '--json']).StdOut;
    FRec.Add('catalogue field-could-be-local', Cat.Contains('"field-could-be-local"'), 'rules --json does not list field-could-be-local');
    FRec.Add('catalogue repeated-string-literal', Cat.Contains('"repeated-string-literal"'), 'rules --json does not list repeated-string-literal');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1Oob1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Oob1Test.M1Oob1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids of the fixture, in the order the runner prints its checks (one fires id per FIRE line).</summary>
function M1Oob1CheckIds: TArray<string>;
begin
  Result:= ['field-could-be-local controls'];
  Result:= Result + TTwinKit.FireIds('field-could-be-local fires', 2) + ['field-could-be-local silent', 'repeated-string-literal controls'] + TTwinKit.FireIds('repeated-string-literal fires', 1) + ['repeated-string-literal silent', 'field-could-be-local fires without --rule', 'repeated-string-literal silent without --rule', 'catalogue field-could-be-local', 'catalogue repeated-string-literal'];
end;

initialization
  TC4Registry.Add('M1Oob1Check', M1Oob1CheckIds);
  TDUnitX.RegisterTestFixture(TDLT2m1Oob1Test);

end.