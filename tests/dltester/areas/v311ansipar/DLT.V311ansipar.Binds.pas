unit DLT.V311ansipar.Binds;

/// <summary>2.11 ANSIPAR311: DRagLint.Sql.WideBind keeps every letter.</summary>
/// <remarks>Category v311ansipar.</remarks>

interface

uses
  FireDAC.Comp.Client,
  DUnitX.TestFramework;

type
  /// <summary>A database in memory.</summary>
  [TestFixture]
  [Category('v311ansipar')]
  TDLV311BindsTest = class
  strict private
    FConn: TFDConnection;
  public
    /// <summary>Opens the database.</summary>
    [Setup] procedure Setup;
    /// <summary>Closes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Each routine stores and finds a text of five alphabets, and one of 100,000 characters.</summary>
    [Test] procedure Texts_Survive;
    /// <summary>What the helper is there for: FireDAC's own overload loses the text. When this fails, the helper is no longer needed.</summary>
    [Test] procedure FireDacAlone_LosesThem;
    /// <summary>A prepared statement stays valid: the declared type is kept, a number and NULL pass.</summary>
    [Test] procedure Types_AreKept;
  end;

implementation

uses
  System.SysUtils,
  System.Variants,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DRagLint.Sql.WideBind;

const
  LETTERS = #$D6#$DF' '#$41D#$441' '#$3A9#$3BC' '#$4E2D' '#$D83D#$DE00;  { German, Cyrillic, Greek, Chinese, an emoji }
  LONG_TEXT = 100000;
  SQL_PUT = 'INSERT INTO t(id, x) VALUES (:i, :x)';
  SQL_GET = 'SELECT x FROM t WHERE x = :x';

procedure TDLV311BindsTest.Setup;
begin
  FConn:= TFDConnection.Create(nil);
  FConn.DriverName:= 'SQLite';
  FConn.Params.Values['Database']:= ':memory:';
  FConn.LoginPrompt:= False;
  FConn.Open;
  FConn.ExecSQL('CREATE TABLE t(id INTEGER, x TEXT)');  // dl:ok sql-table-without-primary-key@a230 -- scratch table in memory
end;

procedure TDLV311BindsTest.TearDown;
begin
  FreeAndNil(FConn);
end;

procedure TDLV311BindsTest.Texts_Survive;
begin
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    Query.Connection:= FConn;
    for var Text: string in [LETTERS, StringOfChar(#$416, LONG_TEXT), ''] do
    begin
      FConn.ExecSQL('DELETE FROM t');  // dl:ok sql-update-delete-without-where@3916 -- empties the scratch table
      Assert.AreEqual(1, ExecWide(FConn, SQL_PUT, [1, Text]));
      Assert.AreEqual(1, ExecWide(Query, SQL_PUT, [2, Text]));
      Query.SQL.Text:= SQL_PUT;
      BindParam(Query.ParamByName('i'), 3);
      BindText(Query.ParamByName('x'), Text);
      Query.ExecSQL;
      BindParam(Query.ParamByName('i'), 4);
      BindParam(Query.ParamByName('x'), Text);
      Query.ExecSQL;
      Assert.AreEqual(Text, VarToStr(ScalarWide(FConn, SQL_GET, [Text])));
      OpenWide(Query, 'SELECT COUNT(*) FROM t WHERE x = :x AND id > :i', [Text, 0]);
      Assert.AreEqual(4, Query.Fields[0].AsInteger);
      Query.Close;
    end;
  finally
    Query.Free;
  end;
end;

procedure TDLV311BindsTest.FireDacAlone_LosesThem;
begin
  FConn.ExecSQL(SQL_PUT, [1, LETTERS]);
  Assert.AreNotEqual(LETTERS, VarToStr(FConn.ExecSQLScalar('SELECT x FROM t')));
end;

procedure TDLV311BindsTest.Types_AreKept;
begin
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    Query.Connection:= FConn;
    Query.SQL.Text:= SQL_PUT;
    Query.ParamByName('i').DataType:= ftLargeint;
    Query.ParamByName('x').DataType:= ftWideMemo;
    Query.Prepare;
    BindParam(Query.ParamByName('i'), 1);
    BindText(Query.ParamByName('x'), LETTERS);
    Query.ExecSQL;
    Query.ParamByName('i').AsLargeInt:= 2;
    BindParam(Query.ParamByName('x'), Null);
    Query.ExecSQL;
    Assert.IsTrue(Query.ParamByName('x').DataType = ftWideMemo);
    Assert.AreEqual(1, Integer(ScalarWide(FConn, 'SELECT COUNT(*) FROM t WHERE x = :x AND id = :i', [LETTERS, 1])));
    Assert.AreEqual(1, Integer(ScalarWide(FConn, 'SELECT COUNT(*) FROM t WHERE x IS NULL AND id = :i', [2])));
  finally
    Query.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311BindsTest);

end.
