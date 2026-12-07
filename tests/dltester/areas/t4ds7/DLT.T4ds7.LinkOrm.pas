unit DLT.T4ds7.LinkOrm;

/// <summary>Twin of run_v153_BUGS_link_orm.ps1: link-orm with several --db values: every --db is a source, ONE orm_links table is written in the LAST --db, fields link only to the table of their own class (colliding class ids across databases), stdout names the DB written.</summary>
/// <remarks>All 7 checks (1:1). Three tiny indexes (two Delphi, one SQL) built in a scratch folder with the hermetic engine. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_BUGS_link_orm.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7LinkOrmTest = class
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
    procedure T1LinkOrmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions;

function RowsOf(pFx: TC4Fx; const pDb, pSql: string): TArray<string>;
begin
  Result:= nil;
  var T: TTwinRows:= TT3.Sql(pFx, pDb, pSql);
  for var R: Integer:= 0 to T.Count - 1 do
  begin
    var Line: string:= '';
    for var C: Integer:= 0 to High(T.Cols) do
      Line:= Line + (if C = 0 then '' else '|') + T.Cell(R, T.Cols[C]);
    Result:= Result + [Line];
  end;
end;

function InList(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S = pItem then
      Exit(True);
end;

procedure NewIndexes(pFx: TC4Fx; const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var N: string in ['a', 'b', 'sql'] do
  begin
    var Src: string:= (if N = 'a' then 'a\uCustomers.pas' else if N = 'b' then 'b\uOrders.pas' else 'sql\schema.sql');
    TT3.Go(pFx, ['index', pFx.P('src\' + Src), '--db', pDir + '\' + N + '.sqlite'], True);
  end;
end;

procedure TDLT4ds7LinkOrmTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7linkorm');
  try
    Fx.Put('src\a\uCustomers.pas', 'unit uCustomers;'#10'interface'#10'type'#10'  TCustomers = class'#10'  private'#10'    FName: string;'#10'  end;'#10'implementation'#10'end.'#10);
    Fx.Put('src\b\uOrders.pas', 'unit uOrders;'#10'interface'#10'type'#10'  TOrders = class'#10'  private'#10'    FTotal: Integer;'#10'  end;'#10'implementation'#10'end.'#10);
    Fx.Put('src\sql\schema.sql', 'CREATE TABLE CUSTOMERS ('#10'  NAME VARCHAR(20),'#10'  TOTAL INTEGER'#10');'#10#10'CREATE TABLE ORDERS ('#10'  NAME VARCHAR(20),'#10'  TOTAL INTEGER'#10');'#10);
    var D: string:= Fx.P('db');
    NewIndexes(Fx, D);
    var Out1: string:= TT3.Go(Fx, ['link-orm', '--db', D + '\a.sqlite', '--db', D + '\b.sqlite', '--db', D + '\sql.sqlite'], True).Both;
    var Cls: string:= string.Join(';', RowsOf(Fx, D + '\sql.sqlite', 'select delphi_db_index, sql_db_index from orm_links where link_kind = ''class_to_table'' order by 1'));
    FRec.Add('L1 control: one class link per project index, db indexes = --db positions', Cls = '0|2;1|2', Cls);
    var Na: string:= string.Join(';', RowsOf(Fx, D + '\a.sqlite', 'select count(*) from orm_links'));
    var Nb: string:= string.Join(';', RowsOf(Fx, D + '\b.sqlite', 'select count(*) from orm_links'));
    FRec.Add('L2 only the LAST --db holds rows', (Na = '0') and (Nb = '0'), 'a=' + Na + ' b=' + Nb);
    var Fld: TArray<string>:= RowsOf(Fx, D + '\sql.sqlite', 'select o.delphi_db_index, t.name, c.name from orm_links o join symbols c on c.id = o.sql_symbol_id join symbols t on t.id = c.parent_id where o.link_kind = ''field_to_column'' order by 1, 2, 3');
    var Bad: Integer:= 0;
    for var S: string in Fld do
      if (S <> '0|CUSTOMERS|NAME') and (S <> '1|ORDERS|TOTAL') then
        Inc(Bad);
    FRec.Add('L3 no field of one index is linked through a class of another', Bad = 0, string.Join(';', Fld));
    FRec.Add('L4 each field is linked once', Length(Fld) = 2, IntToStr(Length(Fld)) + ' rows');
    FRec.Add('L5 stdout names the database written', TRegEx.IsMatch(Out1, 'written to .*sql\.sqlite'), Out1);
    FRec.Add('L6 control: both real field links present', InList(Fld, '0|CUSTOMERS|NAME') and InList(Fld, '1|ORDERS|TOTAL'), string.Join(';', Fld));
    var D2: string:= Fx.P('db2');
    NewIndexes(Fx, D2);
    TT3.Go(Fx, ['link-orm', '--db', D2 + '\sql.sqlite', '--db', D2 + '\a.sqlite'], True);
    var Ra: string:= string.Join(';', RowsOf(Fx, D2 + '\a.sqlite', 'select link_kind, delphi_db_index, sql_db_index from orm_links order by 1'));
    var Rs: string:= string.Join(';', RowsOf(Fx, D2 + '\sql.sqlite', 'select count(*) from orm_links'));
    FRec.Add('L7 SQL index first: the project index (last) is the output', (Ra = 'class_to_table|1|0;field_to_column|1|0') and (Rs = '0'), 'a=' + Ra + ' sql=' + Rs);
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7LinkOrmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7LinkOrmTest.T1LinkOrmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LinkOrmCheck', [
    'L1 control: one class link per project index, db indexes = --db positions',
    'L2 only the LAST --db holds rows',
    'L3 no field of one index is linked through a class of another',
    'L4 each field is linked once',
    'L5 stdout names the database written',
    'L6 control: both real field links present',
    'L7 SQL index first: the project index (last) is the output']);
  TDUnitX.RegisterTestFixture(TDLT4ds7LinkOrmTest);

end.