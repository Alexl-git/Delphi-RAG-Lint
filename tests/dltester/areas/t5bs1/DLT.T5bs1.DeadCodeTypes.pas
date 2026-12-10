unit DLT.T5bs1.DeadCodeTypes;

/// <summary>Twin of tests\lint-project\dead-code-types\run_dead_code_types.ps1: index facts (ref_types, type_ancestors) for message-chain, default-encoding-io and exception-constructed-but-not-raised: with facts the ALWAYS + ORACLE-ONLY lines fire, without the table / without an index ALWAYS + SILENCED, and every tag has a control line.</summary>
/// <remarks>2 + 3 rules x 5 = 17 tests (ids = the runner's Check names). Fixture uDcTypes.pas is copied to scratch; the DlSqlite DROP TABLE / DELETE become FireDAC statements on a DB copy. Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dead_code_types.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1DeadCodeTypesTest = class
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
    procedure T1DeadCodeTypesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULES: array[0..2] of string = ('exception-constructed-but-not-raised', 'default-encoding-io', 'message-chain');
  TAGS: array[0..2] of string = ('EXC', 'ENC', 'CHAIN');

/// <summary>Lines of a fixture text marked "// (KIND)-TAG" for the one kind.</summary>
function Marked(const pText, pKind, pTag: string): TArray<Integer>;
begin
  Result:= TT5.Marks(pText, '// (' + pKind + ')-' + pTag + '\b');
end;

/// <summary>Check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['the fixture DB has ref_types rows', 'the control DB really has no ref_types'];
  for var R: string in RULES do
    Result:= Result + [R + ' fixture has an ALWAYS line and a CONTROL line', R + ' lint-all with facts: ALWAYS + ORACLE-ONLY',
      R + ' lint <file> --db with facts: ALWAYS + ORACLE-ONLY', R + ' lint-all, ref_types dropped: as before (ALWAYS + SILENCED)',
      R + ' lint <file>, no index: as before (ALWAYS + SILENCED)'];
end;

procedure TDLT5bs1DeadCodeTypesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1deadcode');
  try
    TT5.Stage(Fx, 'tests\lint-project\dead-code-types', 'src');
    var Use: string:= Fx.P('src\uDcTypes.pas');
    var Txt: string:= Fx.Text('src\uDcTypes.pas');
    var Db: string:= Fx.P('dc.sqlite');
    var Old: string:= Fx.P('old.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    TFile.Copy(Db, Old, True);
    TT5.Exec(Old, 'DROP TABLE ref_types; DELETE FROM type_ancestors');
    var Rows: string:= TT3.Go(Fx, ['sql', '--db', Db, '--query', 'SELECT count(*) FROM ref_types']).Both;
    var Gone: string:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types''']).Both;
    FRec.Add('the fixture DB has ref_types rows', not C4Rx(Rows, '\b0\b\s*$'), Rows);
    FRec.Add('the control DB really has no ref_types', C4Rx(Gone, '\b0 row'), Gone);
    var WithFacts: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--enable', 'default-encoding-io']);
    var NoTable: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Old, '--enable', 'default-encoding-io']);
    var NoIndex: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Use, '--enable', 'default-encoding-io']);
    var OneFile: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Use, '--db', Db, '--enable', 'default-encoding-io']);
    for var I: Integer:= 0 to High(RULES) do
    begin
      var R: string:= RULES[I];
      var Always: TArray<Integer>:= Marked(Txt, 'ALWAYS', TAGS[I]);
      var Only: TArray<Integer>:= Marked(Txt, 'ORACLE-ONLY', TAGS[I]);
      var Silenced: TArray<Integer>:= Marked(Txt, 'SILENCED', TAGS[I]);
      var Control: TArray<Integer>:= Marked(Txt, 'CONTROL', TAGS[I]);
      var WantOn: TArray<Integer>:= TT5.Cat(Always, Only);
      var WantOff: TArray<Integer>:= TT5.Cat(Always, Silenced);
      FRec.Add(R + ' fixture has an ALWAYS line and a CONTROL line', (Length(Always) > 0) and (Length(Control) > 0));
      var G: TArray<Integer>:= TT5.LinesOf(WithFacts, R, 'uDcTypes');
      FRec.Add(R + ' lint-all with facts: ALWAYS + ORACLE-ONLY', TT5.Same(G, WantOn), 'got [' + TT5.J(G) + '] want [' + TT5.J(WantOn) + ']');
      G:= TT5.LinesOf(OneFile, R, 'uDcTypes');
      FRec.Add(R + ' lint <file> --db with facts: ALWAYS + ORACLE-ONLY', TT5.Same(G, WantOn), 'got [' + TT5.J(G) + '] want [' + TT5.J(WantOn) + ']');
      G:= TT5.LinesOf(NoTable, R, 'uDcTypes');
      FRec.Add(R + ' lint-all, ref_types dropped: as before (ALWAYS + SILENCED)', TT5.Same(G, WantOff), 'got [' + TT5.J(G) + '] want [' + TT5.J(WantOff) + ']');
      G:= TT5.LinesOf(NoIndex, R, 'uDcTypes');
      FRec.Add(R + ' lint <file>, no index: as before (ALWAYS + SILENCED)', TT5.Same(G, WantOff), 'got [' + TT5.J(G) + '] want [' + TT5.J(WantOff) + ']');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1DeadCodeTypesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1DeadCodeTypesTest.T1DeadCodeTypesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DeadCodeTypesCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5bs1DeadCodeTypesTest);

end.
