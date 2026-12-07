unit DLT.T4gs1.SqlQuotedIdentifier;

/// <summary>Twin of run_sql_quoted_identifier.ps1: symbol_facts.sql_reads / sql_writes record a double-quoted Firebird identifier VERBATIM (quotes stripped, "" unescaped, case kept), and the controls (plain, $ identifier, single-quoted literal holding a double quote) stay unchanged.</summary>
/// <remarks>Same 22 checks as the runner (one test per Check line). Not the plural run_sql_quoted_identifiers.ps1 (DLT.T4bs3.SqlQuotedIdentifiers: the SQL-script extractor, sql_column symbols): this one reads Delphi routines' SQL text facts. The unit under test is fixtures\uSqlQuoted.pas.txt (the runner here-string verbatim). The engine is SPAWNED (DLT.T3s1.Common). Category t4gs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_sql_quoted_identifier.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs1')]
  TDLT4gs1SqlQuotedIdentifierTest = class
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
    procedure T1SqlQuotedIdentifierCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.T3s1.Common,
  DLT.T4gs1.Common;

procedure TDLT4gs1SqlQuotedIdentifierTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs1sqlq');
  try
    Fx.Put('uSqlQuoted.pas', TT4g.Fix('uSqlQuoted.pas.txt'));
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]).ExitCode = 0);
    var Facts: TDictionary<string, TFactPair>:= TT4g.RoutineFacts(Fx, Fx.Db);
    try
      FRec.Add('facts were read for the fixture routines', Facts.ContainsKey('PlainControl'), 'rows=' + IntToStr(Facts.Count));
      TT4g.ExpectFact(FRec, Facts, 'PlainControl', 'PLAINTAB', '', True);
      TT4g.ExpectFact(FRec, Facts, 'DollarControl', '', 'FIB$FIELDS_INFO', True);
      TT4g.ExpectFact(FRec, Facts, 'LiteralWithQuote', 'LITQ', '', True);
      TT4g.ExpectFact(FRec, Facts, 'SelectMixed', 'Mixed Case', '', True);
      TT4g.ExpectFact(FRec, Facts, 'InsertQuoted', '', 'T', True);
      TT4g.ExpectFact(FRec, Facts, 'UpdateQuoted', '', 'UpdT', True);
      TT4g.ExpectFact(FRec, Facts, 'DeleteQuoted', '', 'delT', True);
      TT4g.ExpectFact(FRec, Facts, 'UpsertQuotedDollar', '', 'FIB$X', True);
      TT4g.ExpectFact(FRec, Facts, 'MultiAddQuoted', 'Order Lines', '', True);
      TT4g.ExpectFact(FRec, Facts, 'EscapedQuote', 'He said "hi"', '', True);
    finally
      Facts.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs1SqlQuotedIdentifierTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs1SqlQuotedIdentifierTest.T1SqlQuotedIdentifierCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqlQuotedIdentifierCheck', ['index exits 0',
    'facts were read for the fixture routines',
    'PlainControl sql_reads = ''PLAINTAB''',
    'PlainControl sql_writes = ''''',
    'DollarControl sql_reads = ''''',
    'DollarControl sql_writes = ''FIB$FIELDS_INFO''',
    'LiteralWithQuote sql_reads = ''LITQ''',
    'LiteralWithQuote sql_writes = ''''',
    'SelectMixed sql_reads = ''Mixed Case''',
    'SelectMixed sql_writes = ''''',
    'InsertQuoted sql_reads = ''''',
    'InsertQuoted sql_writes = ''T''',
    'UpdateQuoted sql_reads = ''''',
    'UpdateQuoted sql_writes = ''UpdT''',
    'DeleteQuoted sql_reads = ''''',
    'DeleteQuoted sql_writes = ''delT''',
    'UpsertQuotedDollar sql_reads = ''''',
    'UpsertQuotedDollar sql_writes = ''FIB$X''',
    'MultiAddQuoted sql_reads = ''Order Lines''',
    'MultiAddQuoted sql_writes = ''''',
    'EscapedQuote sql_reads = ''He said "hi"''',
    'EscapedQuote sql_writes = ''''']);
  TDUnitX.RegisterTestFixture(TDLT4gs1SqlQuotedIdentifierTest);

end.
