unit DLT.T5bs2.QueryOracle;

/// <summary>Twin of run_query_oracle.ps1 (PARTIAL): the type oracle of the .scm rules -- with ref_types (lint-all and lint &lt;file&gt; --db: ALWAYS + ORACLE-ONLY) and with no index (ALWAYS + SILENCED), for the five oracle rules.</summary>
/// <remarks>Not twinned: the control-DB check and the "ref_types dropped" / "type_ancestors emptied" arms -- they need a writable sqlite handle (the runner's DlSqlite DROP TABLE / DELETE; the engine sql verb is read-only). One test per twinned Check. The engine is SPAWNED (TT3.Go). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_oracle.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2QueryOracleTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the twinned arms once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1QueryOracleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

const
  CRules: array[0..4] of string = ('stream-read-result-ignored', 'constructor-call-on-instance', 'ifthen-both-branches', 'sleep-in-vcl', 'exception-text-in-response');
  CTags: array[0..4] of string = ('STREAM', 'CTOR', 'IFTHEN', 'SLEEP', 'RESP');

function Marked(const pFile, pKind, pTag: string): TArray<Integer>;
begin
  Result:= TT5.RegexLines(pFile, '// (' + pKind + ')-' + pTag + '\b');
end;

procedure TDLT5bs2QueryOracleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2qoracle');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\query-oracle', 'src');
    var Use: string:= Fx.P('src\uQoUse.pas');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Rows: TTwinRows:= TT3.Sql(Fx, Fx.Db, 'SELECT count(*) AS n FROM ref_types');
    var N: string:= (if Rows.Count = 1 then Rows.Cell(0, 'n') else '');
    FRec.Add('the fixture DB has ref_types rows', (N <> '') and (N <> '0'), N);
    var WithFacts: TArray<TTwinFind>:= TT5.Json(Fx, ['lint-all', '--db', Fx.Db]);
    var NoIndex: TArray<TTwinFind>:= TT5.Json(Fx, ['lint', Use]);
    var OneFile: TArray<TTwinFind>:= TT5.Json(Fx, ['lint', Use, '--db', Fx.Db]);
    for var I: Integer:= Low(CRules) to High(CRules) do
    begin
      var R: string:= CRules[I];
      var Always: TArray<Integer>:= Marked(Use, 'ALWAYS', CTags[I]);
      var Control: TArray<Integer>:= Marked(Use, 'CONTROL', CTags[I]);
      var WantOn: TArray<Integer>:= TT5.Sorted(Always + Marked(Use, 'ORACLE-ONLY', CTags[I]));
      var WantOff: TArray<Integer>:= TT5.Sorted(Always + Marked(Use, 'SILENCED', CTags[I]));
      FRec.Add(R + ' fixture has an ALWAYS line and a CONTROL line', (Length(Always) > 0) and (Length(Control) > 0));
      var Got: TArray<Integer>:= TT5.RuleLines(WithFacts, R, '*uQoUse*');
      FRec.Add(R + ' lint-all with ref_types: ALWAYS + ORACLE-ONLY', TT5.Show(Got) = TT5.Show(WantOn), 'got [' + TT5.Show(Got) + '] want [' + TT5.Show(WantOn) + ']');
      Got:= TT5.RuleLines(OneFile, R, '*uQoUse*');
      FRec.Add(R + ' lint <file> --db with ref_types: ALWAYS + ORACLE-ONLY', TT5.Show(Got) = TT5.Show(WantOn), 'got [' + TT5.Show(Got) + '] want [' + TT5.Show(WantOn) + ']');
      Got:= TT5.RuleLines(NoIndex, R, '*uQoUse*');
      FRec.Add(R + ' lint <file>, no index: as before (ALWAYS + SILENCED)', TT5.Show(Got) = TT5.Show(WantOff), 'got [' + TT5.Show(Got) + '] want [' + TT5.Show(WantOff) + ']');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2QueryOracleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2QueryOracleTest.T1QueryOracleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['the fixture DB has ref_types rows'];
  for var R: string in CRules do
    Result:= Result + [R + ' fixture has an ALWAYS line and a CONTROL line', R + ' lint-all with ref_types: ALWAYS + ORACLE-ONLY',
      R + ' lint <file> --db with ref_types: ALWAYS + ORACLE-ONLY', R + ' lint <file>, no index: as before (ALWAYS + SILENCED)'];
end;

initialization
  TC4Registry.Add('T1QueryOracleCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT5bs2QueryOracleTest);

end.
