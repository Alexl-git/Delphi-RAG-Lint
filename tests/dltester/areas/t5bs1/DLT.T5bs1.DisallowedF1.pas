unit DLT.T5bs1.DisallowedF1;

/// <summary>Twin of tests\lint-project\disallowed-f1\run_disallowed_f1.ps1: disallowed-method on the project index: bare Sleep and TStringList.LoadFromFile by receiver type fire, Obj.Sleep (a bound member) and Mine.LoadFromFile (another type) stay silent; an index without ref_types, or without bound refs, or no index at all answers as the textual rule always did.</summary>
/// <remarks>6 Checks -> 6 tests. uDfUse.pas is copied to scratch; the config is read in place; DlSqlite DROP TABLE / UPDATE become FireDAC on DB copies. Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_disallowed_f1.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1DisallowedF1Test = class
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
    procedure T1DisallowedF1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  ID1 = 'fixture has triggers and controls';
  ID2 = 'with the index: exactly the TRIGGER lines fire (Obj.Sleep and Mine.LoadFromFile silent)';
  ID3 = 'the control DB really has no ref_types';
  ID4 = 'no ref_types (index older than 1.44): the binding still silences Obj.Sleep, RECV is not added';
  ID5 = 'no ref_types and no bound refs: textual answer as today';
  ID6 = 'no --db: textual answer as today';
  RULE = 'disallowed-method';

procedure TDLT5bs1DisallowedF1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1disallowed');
  try
    TT5.Stage(Fx, 'tests\lint-project\disallowed-f1', 'src', 'uDfUse.pas');
    var Cfg: string:= TDLPaths.Repo('tests\lint-project\disallowed-f1\disallowed.config.json');
    var File_: string:= Fx.P('src\uDfUse.pas');
    var Txt: string:= Fx.Text('src\uDfUse.pas');
    var Db: string:= Fx.P('df.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Bare: TArray<Integer>:= TT5.Marks(Txt, '// TRIGGER-DISM-BARE');
    var Recv: TArray<Integer>:= TT5.Marks(Txt, '// TRIGGER-DISM-RECV');
    var Owner: TArray<Integer>:= TT5.Marks(Txt, '// CONTROL-DISM-OWNER');
    var Mine: TArray<Integer>:= TT5.Marks(Txt, '// CONTROL-DISM-RECV');
    FRec.Add(ID1, (Length(Bare) = 1) and (Length(Recv) = 1) and (Length(Owner) = 1) and (Length(Mine) = 1));
    var With_: TArray<Integer>:= TT5.LinesOf(TT3.Finds(Fx, ['lint', File_, '--db', Db, '--config', Cfg]), RULE);
    var Want: TArray<Integer>:= TT5.Cat(Bare, Recv);
    FRec.Add(ID2, TT5.Same(With_, Want), 'got [' + TT5.J(With_) + '] want [' + TT5.J(Want) + ']');
    var NoTypes: string:= Fx.P('notypes.sqlite');
    TFile.Copy(Db, NoTypes, True);
    TT5.Exec(NoTypes, 'DROP TABLE ref_types');
    var Gone: string:= TT3.Go(Fx, ['sql', '--db', NoTypes, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types''']).Both;
    FRec.Add(ID3, C4Rx(Gone, '\b0 row'), Gone);
    var R1: TArray<Integer>:= TT5.LinesOf(TT3.Finds(Fx, ['lint', File_, '--db', NoTypes, '--config', Cfg]), RULE);
    FRec.Add(ID4, TT5.Same(R1, Bare), 'got [' + TT5.J(R1) + '] want [' + TT5.J(Bare) + ']');
    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Db, Old, True);
    TT5.Exec(Old, 'DROP TABLE ref_types; UPDATE refs SET symbol_id = NULL');
    var Today: TArray<Integer>:= TT5.Cat(Bare, Owner);
    var Without: TArray<Integer>:= TT5.LinesOf(TT3.Finds(Fx, ['lint', File_, '--db', Old, '--config', Cfg]), RULE);
    FRec.Add(ID5, TT5.Same(Without, Today), 'got [' + TT5.J(Without) + '] want [' + TT5.J(Today) + ']');
    var NoIdx: TArray<Integer>:= TT5.LinesOf(TT3.Finds(Fx, ['lint', File_, '--config', Cfg]), RULE);
    FRec.Add(ID6, TT5.Same(NoIdx, Today), 'got [' + TT5.J(NoIdx) + '] want [' + TT5.J(Today) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1DisallowedF1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1DisallowedF1Test.T1DisallowedF1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DisallowedF1Check', [ID1, ID2, ID3, ID4, ID5, ID6]);
  TDUnitX.RegisterTestFixture(TDLT5bs1DisallowedF1Test);

end.
