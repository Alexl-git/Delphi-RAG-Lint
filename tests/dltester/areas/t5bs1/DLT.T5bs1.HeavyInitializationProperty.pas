unit DLT.T5bs1.HeavyInitializationProperty;

/// <summary>Twin of tests\lint-project\heavy-initialization-property\run_heavy_initialization_property.ps1: heavy-initialization follows a library property setter: the index binds the three Name accesses to the library property, a routine called from the section and the section itself fire at their assignment (naming the registry setter path), reads, quiet setters and a class's own Reset stay silent, and with the library slot empty nothing fires.</summary>
/// <remarks>8 Checks -> 8 tests. Fixtures and the fixture-built one-unit library are copied to scratch folders (src, lib); the library DB is built there, never the platform library. Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_heavy_initialization_property.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1HeavyInitializationPropertyTest = class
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
    procedure T1HeavyInitializationPropertyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'heavy-initialization';
  SETTER = 'registry \(HpLibUnit\.HpLibSaveSettings\)';
  IDS: array[0..7] of string = ('RUN 0 the index binds Name to the library property (write, section write, read)',
    'RUN 1 a routine the section calls assigns the property: fires at the call, naming the setter path', 'RUN 1 the section assigns the property: fires at that line',
    'RUN 1 a read runs the quiet getter: silent', 'RUN 1 a quiet setter and field accessors: silent', 'RUN 1 a setter calling its own class''s Reset is not file I/O: silent',
    'RUN 1 two findings in all', 'RUN 2 control: with the library slot empty nothing fires');

/// <summary>Number of findings in a leaf file, optionally at a line (0 = any) and matching a message pattern ('' = any).</summary>
function CountIn(const pSet: TArray<TTwinFind>; const pLeaf: string; pLine: Integer; const pRx: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pSet do
    if SameText(F.FileName, pLeaf) and ((pLine = 0) or (F.Line = pLine)) and ((pRx = '') or C4Rx(F.Msg, pRx)) then
      Inc(Result);
end;

procedure TDLT5bs1HeavyInitializationPropertyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1hip');
  try
    TT5.Stage(Fx, 'tests\lint-project\heavy-initialization-property', 'src');
    TT5.Stage(Fx, 'tests\lint-project\heavy-initialization-property\lib', 'lib');
    var LibDb: string:= Fx.P('lib.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    var Db: string:= Fx.P('x.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--library-db', LibDb]);
    var Q: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT COUNT(*) AS n FROM refs WHERE kind = ''member-access'' AND external_target = ''HpLibProps.THpSettings.Name''');
    FRec.Add(IDS[0], Q.Cell(0, 'n') = '3', Q.Cell(0, 'n') + ' ref(s)');
    var Hits: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE, '--library-db', LibDb]), RULE);
    var Write: Integer:= TT5.OneLine(Fx.Text('src\uHpWrite.pas'), '// TRIGGER-WRITE');
    var Section: Integer:= TT5.OneLine(Fx.Text('src\uHpSection.pas'), '// TRIGGER-SECTION');
    FRec.Add(IDS[1], CountIn(Hits, 'uHpWrite.pas', Write, SETTER) = 1, IntToStr(Length(Hits)) + ' total');
    FRec.Add(IDS[2], CountIn(Hits, 'uHpSection.pas', Section, SETTER) = 1);
    FRec.Add(IDS[3], CountIn(Hits, 'uHpRead.pas', 0, '') = 0);
    FRec.Add(IDS[4], CountIn(Hits, 'uHpQuiet.pas', 0, '') = 0);
    FRec.Add(IDS[5], CountIn(Hits, 'uHpShadow.pas', 0, '') = 0);
    FRec.Add(IDS[6], Length(Hits) = 2, IntToStr(Length(Hits)) + ' finding(s)');
    var None: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE, '--library-db', 'none']), RULE);
    FRec.Add(IDS[7], Length(None) = 0, IntToStr(Length(None)) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1HeavyInitializationPropertyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1HeavyInitializationPropertyTest.T1HeavyInitializationPropertyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HeavyInitializationPropertyCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1HeavyInitializationPropertyTest);

end.
