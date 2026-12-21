unit DLT.T5bs1.FinalizationAfterDependency;
// positive-control: finalization-after-dependency

/// <summary>Twin of tests\lint-project\finalization-after-dependency\run_finalization_after_dependency.ps1: a finalization section that reaches a global an earlier-finalized unit tears down fires on exactly the TRIGGER line of uFadSecond (guarded read and untouched variable silent), ships ON, and flips to uFadFirst when the .dpr lists uFadSecond first.</summary>
/// <remarks>5 Checks -> 5 tests. .pas and .dpr fixtures are copied to two scratch folders (a, b); the .dpr reorder is a rewrite of the scratch copy. Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_finalization_after_dependency.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1FinalizationAfterDependencyTest = class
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
    procedure T1FinalizationAfterDependencyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'finalization-after-dependency';
  IDS: array[0..4] of string = ('RUN 1 exactly the TRIGGER line fires', 'RUN 1 it fires in uFadSecond, on GFirst', 'RUN 2 plain lint-all: the rule ships ON',
    'RUN 3 the other .dpr order: uFadSecond is silent', 'RUN 3 the other .dpr order: uFadFirst now fires on GSecond');

/// <summary>Number of findings in a leaf file whose message matches a pattern.</summary>
function CountIn(const pSet: TArray<TTwinFind>; const pLeaf, pRx: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pSet do
    if SameText(F.FileName, pLeaf) and ((pRx = '') or C4Rx(F.Msg, pRx)) then
      Inc(Result);
end;

procedure TDLT5bs1FinalizationAfterDependencyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1fad');
  try
    for var Sub: string in ['a', 'b'] do
    begin
      TT5.Stage(Fx, 'tests\lint-project\finalization-after-dependency', Sub);
      TT5.Stage(Fx, 'tests\lint-project\finalization-after-dependency', Sub, '*.dpr');
    end;
    var Db: string:= Fx.P('a.sqlite');
    TT3.Go(Fx, ['index', Fx.P('a'), '--db', Db]);
    var Hits: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE]), RULE);
    var Lines: TArray<Integer>:= TT5.LinesOf(Hits, RULE);
    var Want: TArray<Integer>:= [TT5.OneLine(Fx.Text('a\uFadSecond.pas'), '// TRIGGER-CALL')];
    FRec.Add(IDS[0], TT5.Same(Lines, Want), 'got [' + TT5.J(Lines) + '] want [' + TT5.J(Want) + ']');
    FRec.Add(IDS[1], (CountIn(Hits, 'uFadSecond.pas', 'GFirst') = 1) and (CountIn(Hits, 'uFadSecond.pas', 'fxFad.dpr') = 1));
    var Off: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db]), RULE);
    FRec.Add(IDS[2], (Length(Off) = Length(Hits)) and (Length(Hits) > 0), IntToStr(Length(Off)) + ' finding(s)');
    var Dpr: string:= Fx.Text('b\fxFad.dpr');
    var Flipped: string:= Dpr.Replace('  uFadFirst in ''uFadFirst.pas'',' + #13#10 + '  uFadSecond in ''uFadSecond.pas'';', '  uFadSecond in ''uFadSecond.pas'',' + #13#10 + '  uFadFirst in ''uFadFirst.pas'';');
    Fx.Put('b\fxFad.dpr', Flipped);
    var Db3: string:= Fx.P('b.sqlite');
    TT3.Go(Fx, ['index', Fx.P('b'), '--db', Db3]);
    var Flip: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db3, '--rule', RULE]), RULE);
    FRec.Add(IDS[3], CountIn(Flip, 'uFadSecond.pas', '') = 0, IntToStr(Length(Flip)) + ' total');
    FRec.Add(IDS[4], CountIn(Flip, 'uFadFirst.pas', 'GSecond') = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1FinalizationAfterDependencyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1FinalizationAfterDependencyTest.T1FinalizationAfterDependencyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FinalizationAfterDependencyCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1FinalizationAfterDependencyTest);

end.
