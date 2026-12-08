unit DLT.T4ds2.LintFileDiscardedEffectFree;

/// <summary>Twin of run_lint_file_discarded_effect_free.ps1: `lint &lt;file&gt; --db &lt;db&gt;` must report discarded-effect-free-result with NO --rule, as lint-all does (ON by default since 1.20.1, owner ruling DEC-7, but an OptedIn-gated project rule: the per-file verb, the one the IDE gutter runs, never reported it unless --rule named it). With a store that CONTAINS the file the answer for one file is exact, so the verb opts it in and narrows the scan to that file. c1 the bare per-file verb reports it once, at the `Twice(3);` line; c2 control: lint-all on the same DB agrees (the fixture and the index really produce the finding); c3 `--disable discarded-effect-free-result` turns it off again while other findings remain.</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1 (ids = the runner's Check texts without the dynamic numbers). Fixture tests\lint-project\purity-rules\uRules.pas copied into a scratch folder and indexed into a scratch DB; every engine call is a SPAWNED engine run from the scratch folder. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_file_discarded_effect_free.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2LintFileDiscardedEffectFreeTest = class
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
    procedure T1DefrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  RULE = 'discarded-effect-free-result';
  ID_C1 = 'c1 lint <file> --db reports discarded-effect-free-result once at the Twice(3); line';
  ID_C2 = 'c2 control: lint-all reports discarded-effect-free-result once';
  ID_C3 = 'c3 --disable discarded-effect-free-result silences it and other findings remain';

/// <summary>The findings of one rule.</summary>
function OfRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

procedure TDLT4ds2LintFileDiscardedEffectFreeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2defr');
  try
    TDirectory.CreateDirectory(Fx.P('fx'));
    TFile.Copy(TDLPaths.Repo('tests\lint-project\purity-rules\uRules.pas'), Fx.P('fx\uRules.pas'), True);
    var Fixture: string:= Fx.P('fx\uRules.pas');
    var Db: string:= Fx.P('defr.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var Lines: TArray<string>:= Fx.Text('fx\uRules.pas').Split([#10]);
    var StmtLine: Integer:= 0;
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Trim.StartsWith('Twice(3);') then
      begin
        StmtLine:= I + 1;
        Break;
      end;
    var D1: TArray<TTwinFind>:= OfRule(TT3.Finds(Fx, ['lint', Fixture, '--db', Db]), RULE);
    FRec.Add(ID_C1, (Length(D1) = 1) and (D1[0].Line = StmtLine), 'got ' + IntToStr(Length(D1)) + ' want line ' + IntToStr(StmtLine));
    var All2: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--format', 'json']).StdOut);
    FRec.Add(ID_C2, Length(OfRule(All2, RULE)) = 1, 'got ' + IntToStr(Length(OfRule(All2, RULE))));
    var All3: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fixture, '--db', Db, '--disable', RULE]);
    FRec.Add(ID_C3, (Length(OfRule(All3, RULE)) = 0) and (Length(All3) > 0), 'other findings ' + IntToStr(Length(All3)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2LintFileDiscardedEffectFreeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2LintFileDiscardedEffectFreeTest.T1DefrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DefrCheck', [ID_C1, ID_C2, ID_C3]);
  TDUnitX.RegisterTestFixture(TDLT4ds2LintFileDiscardedEffectFreeTest);

end.
