unit DLT.T4gs1.SqlDollarIdentifier;

/// <summary>Twin of run_sql_dollar_identifier.ps1: symbol_facts.sql_reads / sql_writes keep a '$' inside an unquoted Firebird identifier (FIB$ENUMVALUES, RDB$RELATIONS, MON$ATTACHMENTS) over single- and multi-line SQL, and a keyword glued to '$' (X$FROM) is not a keyword.</summary>
/// <remarks>Same 18 checks as the runner (one test per Check line); the compares are case-INSENSITIVE like the runner's -eq. The unit under test is fixtures\uSqlDollar.pas.txt (the runner here-string verbatim). The engine is SPAWNED (DLT.T3s1.Common). Category t4gs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_sql_dollar_identifier.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs1')]
  TDLT4gs1SqlDollarIdentifierTest = class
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
    procedure T1SqlDollarIdentifierCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.T3s1.Common,
  DLT.T4gs1.Common;

procedure TDLT4gs1SqlDollarIdentifierTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs1sqld');
  try
    Fx.Put('uSqlDollar.pas', TT4g.Fix('uSqlDollar.pas.txt'));
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]).ExitCode = 0);
    var Facts: TDictionary<string, TFactPair>:= TT4g.RoutineFacts(Fx, Fx.Db);
    try
      FRec.Add('facts were read for the fixture routines', Facts.ContainsKey('PlainControl'), 'rows=' + IntToStr(Facts.Count));
      TT4g.ExpectFact(FRec, Facts, 'PlainControl', 'PLAINTAB', '', False);
      TT4g.ExpectFact(FRec, Facts, 'PrepareSaveQuery', '', 'FIB$ENUMVALUES', False);
      TT4g.ExpectFact(FRec, Facts, 'PrepareLoadQuery', 'FIB$ENUMVALUES', '', False);
      TT4g.ExpectFact(FRec, Facts, 'SingleLineDollar', 'RDB$RELATIONS', '', False);
      TT4g.ExpectFact(FRec, Facts, 'DeleteDollar', '', 'FIB$FIELDS_INFO', False);
      TT4g.ExpectFact(FRec, Facts, 'UpdateDollar', '', 'FIB$DATASETS_INFO', False);
      TT4g.ExpectFact(FRec, Facts, 'JoinDollar', 'MON$ATTACHMENTS, ORDERS', '', False);
      TT4g.ExpectFact(FRec, Facts, 'GluedKeyword', 'GLUETAB', '', False);
    finally
      Facts.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs1SqlDollarIdentifierTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs1SqlDollarIdentifierTest.T1SqlDollarIdentifierCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqlDollarIdentifierCheck', ['index exits 0',
    'facts were read for the fixture routines',
    'PlainControl sql_reads = ''PLAINTAB''',
    'PlainControl sql_writes = ''''',
    'PrepareSaveQuery sql_reads = ''''',
    'PrepareSaveQuery sql_writes = ''FIB$ENUMVALUES''',
    'PrepareLoadQuery sql_reads = ''FIB$ENUMVALUES''',
    'PrepareLoadQuery sql_writes = ''''',
    'SingleLineDollar sql_reads = ''RDB$RELATIONS''',
    'SingleLineDollar sql_writes = ''''',
    'DeleteDollar sql_reads = ''''',
    'DeleteDollar sql_writes = ''FIB$FIELDS_INFO''',
    'UpdateDollar sql_reads = ''''',
    'UpdateDollar sql_writes = ''FIB$DATASETS_INFO''',
    'JoinDollar sql_reads = ''MON$ATTACHMENTS, ORDERS''',
    'JoinDollar sql_writes = ''''',
    'GluedKeyword sql_reads = ''GLUETAB''',
    'GluedKeyword sql_writes = ''''']);
  TDUnitX.RegisterTestFixture(TDLT4gs1SqlDollarIdentifierTest);

end.
