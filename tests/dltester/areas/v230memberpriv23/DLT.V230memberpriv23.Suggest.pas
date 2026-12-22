unit DLT.V230memberpriv23.Suggest;

/// <summary>2.3 MEMBERPRIV23 (gap G-24): without params.member-could-be-private.suggest-strict the rule never reports a
/// private or protected member for a strict form; with it (true) it does, with the strict text. The default still
/// reports a public member used only in its own class / descendants (could be private / could be protected).</summary>
/// <remarks>Engine run on a copy of tests\autotest\fixtures\v156-G24R, lint-all --rule member-could-be-private.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Default off, opt-in on, controls on the wider-than-private advice.</summary>
  [TestFixture]
  [Category('v230memberpriv23')]
  TDLV230MemberprivSuggestTest = class
  strict private
    FDefault: string;
    FStrict : string;
    FCount  : Integer;
  public
    /// <summary>Indexes the fixture and lints it twice (no config, then suggest-strict true).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The fixture is non-empty (guards a vacuous run).</summary>
    [Test] procedure C0_RunsNonEmpty;
    /// <summary>Default: no finding proposes a strict form.</summary>
    [Test] procedure N1_DefaultHasNoStrictAdvice;
    /// <summary>Control: default still reports public to protected and public to private.</summary>
    [Test] procedure P1_DefaultKeepsWiderAdvice;
    /// <summary>suggest-strict true: private and protected members get the strict text.</summary>
    [Test] procedure P2_OptInReportsStrict;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.TwinKit;

const
  RULE = 'member-could-be-private';
  CFG  = '{"params":{"member-could-be-private":{"suggest-strict":true}}}';

function Msgs(const pFx: TC4Fx; const pExtra: array of string): string;
begin
  Result:= '';
  var Args: TArray<string>:= ['lint-all', '--db', pFx.Db];
  for var A: string in pExtra do
    Args:= Args + [A];
  Args:= Args + ['--rule', RULE];
  for var F: TTwinFind in TTwinKit.Lint(pFx, Args) do
    if (F.Rule = RULE) and SameText(F.FileName, 'UTight.pas') then
      Result:= Result + F.Msg + #10;
end;

procedure TDLV230MemberprivSuggestTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v230memberpriv23');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v156-G24R', 'src');
    var Rc: Integer:= TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode;
    Assert.AreEqual(0, Rc, 'index exit code');
    Fx.Put('cfg.json', CFG);
    FDefault:= Msgs(Fx, []);
    FStrict := Msgs(Fx, ['--config', Fx.P('cfg.json')]);
    FCount  := Length(FDefault.Split([#10], TStringSplitOptions.ExcludeEmpty));
  finally
    Fx.Free;
  end;
end;

procedure TDLV230MemberprivSuggestTest.C0_RunsNonEmpty;
begin
  Assert.IsTrue(FCount > 0, 'default run reported nothing: ' + FDefault);
end;

procedure TDLV230MemberprivSuggestTest.N1_DefaultHasNoStrictAdvice;
begin
  Assert.IsFalse(FDefault.Contains('strict'), FDefault);
end;

procedure TDLV230MemberprivSuggestTest.P1_DefaultKeepsWiderAdvice;
begin
  Assert.IsTrue(FDefault.Contains('could be protected'), FDefault);
  Assert.IsTrue(FDefault.Contains('could be private'), FDefault);
end;

procedure TDLV230MemberprivSuggestTest.P2_OptInReportsStrict;
begin
  Assert.IsTrue(FStrict.Contains('strict private'), FStrict);
  Assert.IsTrue(FStrict.Contains('strict protected'), FStrict);
  Assert.IsTrue(FStrict.Contains('could be protected'), 'opt-in keeps the wider advice: ' + FStrict);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230MemberprivSuggestTest);

end.
