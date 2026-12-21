unit DLT.T5bs1.GlobalSetInInitializationNeverFreed;
// positive-control: global-set-in-initialization-never-freed

/// <summary>Twin of tests\lint-project\global-set-in-initialization-never-freed\run_global_set_in_initialization_never_freed.ps1: the rule fires on exactly the four TRIGGER lines (message names GLeaked and its class), ships ON, and GLeaked goes silent once a finalization frees it while the other three stay.</summary>
/// <remarks>5 Checks -> 5 tests. Fixtures copied to scratch; the finalization edit is a rewrite of the scratch copy followed by a re-index. Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_global_set_in_initialization_never_freed.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1GlobalSetInInitializationNeverFreedTest = class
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
    procedure T1GlobalSetInInitializationNeverFreedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'global-set-in-initialization-never-freed';
  IDS: array[0..4] of string = ('RUN 1 exactly the TRIGGER lines fire', 'RUN 1 the message names the variable and the class', 'RUN 2 plain lint-all: the rule ships ON',
    'RUN 3 freed in a finalization: GLeaked goes', 'RUN 3 the other three stay');

procedure TDLT5bs1GlobalSetInInitializationNeverFreedTest.SetupFixture;  // dl:ok duplicate-code@7a90 -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1gsini');
  try
    TT5.Stage(Fx, 'tests\lint-project\global-set-in-initialization-never-freed', 'a');
    var Db: string:= Fx.P('a.sqlite');
    TT3.Go(Fx, ['index', Fx.P('a'), '--db', Db]);
    var Leak: string:= Fx.Text('a\uGfLeak.pas');
    var Hits: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE]), RULE);
    var Lines: TArray<Integer>:= TT5.LinesOf(Hits, RULE);
    var Want: TArray<Integer>:= TT5.Cat(TT5.Cat([TT5.OneLine(Leak, '// TRIGGER-PLAIN')], [TT5.OneLine(Leak, '// TRIGGER-ROUTINE')]),
      TT5.Cat([TT5.OneLine(Leak, '// TRIGGER-NILOWNER')], [TT5.OneLine(Leak, '// TRIGGER-LOCALCLASS')]));
    FRec.Add(IDS[0], TT5.Same(Lines, Want), 'got [' + TT5.J(Lines) + '] want [' + TT5.J(Want) + ']');
    var Named: Integer:= 0;
    for var F: TTwinFind in Hits do
      if C4Rx(F.Msg, 'GLeaked is set to a new TStringList') then
        Inc(Named);
    FRec.Add(IDS[1], Named = 1);
    var Off: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db]), RULE);
    FRec.Add(IDS[2], (Length(Off) = Length(Hits)) and (Length(Hits) > 0), IntToStr(Length(Off)) + ' finding(s)');
    Fx.Put('a\uGfLeak.pas', Leak.Replace('  GFreed.Free;', '  GFreed.Free;' + #13#10 + '  GLeaked.Free;'));
    TT3.Go(Fx, ['index', Fx.P('a'), '--db', Db]);
    var After: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE]), RULE);
    var Still: Integer:= 0;
    for var F: TTwinFind in After do
      if F.Msg.Contains('GLeaked') then
        Inc(Still);
    FRec.Add(IDS[3], Still = 0, IntToStr(Length(After)) + ' total');
    FRec.Add(IDS[4], Length(After) = 3, IntToStr(Length(After)) + ' total');  // dl:ok magic-literal@c477 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1GlobalSetInInitializationNeverFreedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1GlobalSetInInitializationNeverFreedTest.T1GlobalSetInInitializationNeverFreedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GlobalSetInInitializationNeverFreedCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1GlobalSetInInitializationNeverFreedTest);

end.
