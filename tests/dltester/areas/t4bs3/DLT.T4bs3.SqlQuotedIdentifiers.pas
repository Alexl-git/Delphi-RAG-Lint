unit DLT.T4bs3.SqlQuotedIdentifiers;

/// <summary>Twin of run_sql_quoted_identifiers.ps1: quoted SQL identifiers (D19, Firebird dialect 3) are indexed with quotes stripped and case kept ("Mixed Case", Say"Hi, a quoted table), and the whole-word constraint skip keeps UNIQUE_FLAG / CONSTRAINT_NAME / CHECKED as columns while table-level CONSTRAINT / UNIQUE / CHECK clauses emit none.</summary>
/// <remarks>Same 25 checks as the runner (one test per Check line). The fixture MS_QUOTED.sql (fixtures\MS_QUOTED.sql.txt, the runner here-string verbatim) is the only file of the indexed scratch folder. A column check whose column is absent records its signature check as failed too (the runner records only the presence check). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_sql_quoted_identifiers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs3')]
  TDLT4bs3SqlQuotedIdentifiersTest = class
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
    procedure T1SqlQuotedIdentifiersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

procedure TDLT4bs3SqlQuotedIdentifiersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs3sqlqi');
  try
    Fx.Put('MS_QUOTED.sql', TT4b.Fix('MS_QUOTED.sql.txt'));
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]).ExitCode = 0);
    var Cols: TDictionary<string, string>:= TDictionary<string, string>.Create;
    var Tables: TList<string>:= TList<string>.Create;
    try
      var Q: TTwinRows:= TT3.Sql(Fx, Fx.Db, 'select c.qualified_name, coalesce(c.signature,'''') from symbols c join symbols t on t.id = c.parent_id where c.kind = ''sql_column'' and t.kind = ''sql_table''');
      for var I: Integer:= 0 to Length(Q.Rows) - 1 do
        Cols.AddOrSetValue(Q.Rows[I][0], Q.Rows[I][1]);
      var T: TTwinRows:= TT3.Sql(Fx, Fx.Db, 'select name from symbols where kind = ''sql_table''');
      for var I: Integer:= 0 to Length(T.Rows) - 1 do
        Tables.Add(T.Rows[I][0]);
      var Have: string:= string.Join(', ', Cols.Keys.ToArray);
      FRec.Add('table IPCHART present', Tables.IndexOf('IPCHART') >= 0, 'tables: ' + string.Join(', ', Tables.ToArray));
      var HasCol: TProc<string, string>:=
        procedure(pQn, pSig: string)
        begin
          var Hit: Boolean:= Cols.ContainsKey(pQn);
          FRec.Add('column ' + pQn + ' present (case exact)', Hit, 'have: ' + Have);
          FRec.Add('column ' + pQn + ' signature = ''' + pSig + '''', Hit and (Cols[pQn] = pSig), 'actual signature differs or column absent');
        end;
    HasCol('IPCHART.ID', 'INTEGER NOT NULL');
    HasCol('IPCHART.NAME', 'VARCHAR(20)');
    HasCol('IPCHART.ACTION', 'D_INTEGER');
    HasCol('IPCHART.Mixed Case', 'VARCHAR(10)');
    HasCol('IPCHART.Say"Hi', 'INTEGER');
    FRec.Add('quoted table Quoted_Tab present, quotes stripped', Tables.IndexOf('Quoted_Tab') >= 0, 'tables: ' + string.Join(', ', Tables.ToArray));
    HasCol('Quoted_Tab.TABLE', 'D_STRTAG15 NOT NULL');
    HasCol('Quoted_Tab.RECORDS', 'INTEGER');
    HasCol('IPCHART.UNIQUE_FLAG', 'D_BOOLEAN');
    HasCol('IPCHART.CONSTRAINT_NAME', 'D_FBNAME NOT NULL');
    HasCol('IPCHART.CHECKED', 'INTEGER');
      var Bad: Integer:= 0;
      for var K: string in Cols.Keys do
        if TT4b.Rx(K, '^IPCHART\.(CONSTRAINT|UNIQUE|CHECK|PK_)') and not TT4b.Rx(K, '_FLAG|_NAME|CHECKED') then
          Inc(Bad);
      FRec.Add('table-level CONSTRAINT/UNIQUE/CHECK clauses still emit no column', Bad = 0, 'have: ' + Have);
      Bad:= 0;
      for var K: string in Cols.Keys do
        if TT4b.Rx(K, '^"|\."') then
          Inc(Bad);
      FRec.Add('no stored name keeps its quotes', Bad = 0, 'have: ' + Have);
    finally
      Tables.Free;
      Cols.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs3SqlQuotedIdentifiersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs3SqlQuotedIdentifiersTest.T1SqlQuotedIdentifiersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqlQuotedIdentifiersCheck', ['index exits 0',
    'table IPCHART present',
    'column IPCHART.ID present (case exact)',
    'column IPCHART.ID signature = ''INTEGER NOT NULL''',
    'column IPCHART.NAME present (case exact)',
    'column IPCHART.NAME signature = ''VARCHAR(20)''',
    'column IPCHART.ACTION present (case exact)',
    'column IPCHART.ACTION signature = ''D_INTEGER''',
    'column IPCHART.Mixed Case present (case exact)',
    'column IPCHART.Mixed Case signature = ''VARCHAR(10)''',
    'column IPCHART.Say"Hi present (case exact)',
    'column IPCHART.Say"Hi signature = ''INTEGER''',
    'quoted table Quoted_Tab present, quotes stripped',
    'column Quoted_Tab.TABLE present (case exact)',
    'column Quoted_Tab.TABLE signature = ''D_STRTAG15 NOT NULL''',
    'column Quoted_Tab.RECORDS present (case exact)',
    'column Quoted_Tab.RECORDS signature = ''INTEGER''',
    'column IPCHART.UNIQUE_FLAG present (case exact)',
    'column IPCHART.UNIQUE_FLAG signature = ''D_BOOLEAN''',
    'column IPCHART.CONSTRAINT_NAME present (case exact)',
    'column IPCHART.CONSTRAINT_NAME signature = ''D_FBNAME NOT NULL''',
    'column IPCHART.CHECKED present (case exact)',
    'column IPCHART.CHECKED signature = ''INTEGER''',
    'table-level CONSTRAINT/UNIQUE/CHECK clauses still emit no column',
    'no stored name keeps its quotes']);
  TDUnitX.RegisterTestFixture(TDLT4bs3SqlQuotedIdentifiersTest);

end.