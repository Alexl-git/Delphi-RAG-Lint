unit SqlTexts;

{ SQL text rules of 2.0. A line that must report carries "FIRE <rule id>" in its comment; every other line is silent. }

interface

uses
  System.Classes, FireDAC.Comp.Client;

const
  C_BAD = 'select ID from T where X = null';  // FIRE sql-null-comparison
  C_HEAD = 'select ID from CUSTOMER';
  C_TAIL = 'where ID = 1';  // FIRE sql-joined-without-space

type
  TSqlTexts = class
  private
    Q: TFDQuery;
    procedure Nulls(const AName: string);
    procedure NullsSilent(const AName: string);
    procedure Inserts(const ATable: string);
    procedure Joins(const ATable: string; AAll: Boolean);
    procedure Likes(const AName: string);
  end;

implementation

uses
  System.SysUtils;

procedure TSqlTexts.Nulls(const AName: string);
begin
  Q.SQL.Text:= 'select A from T where B <> NULL and C = 1';  // FIRE sql-null-comparison
  Q.SQL.Text:= 'select A from T where (T.B = null)';  // FIRE sql-null-comparison
  Q.SQL.Text:= 'delete from T where coalesce(B, C) != null';  // FIRE sql-null-comparison
  Q.SQL.Text:= 'select A from T where null = B';  // FIRE sql-null-comparison
  Q.SQL.Text:= 'update T set A = 1 where B = null';  // FIRE sql-null-comparison
  Q.SQL.Text:= 'update T set A = case when B = null then 0 else 1 end';  // FIRE sql-null-comparison
  Q.SQL.Text:= 'select A from T where B not in (1, 2, null)';  // FIRE sql-null-comparison
  Q.SQL.Text:= 'select A from ' + AName + ' where B = null';  // FIRE sql-null-comparison
  Q.SQL.Text:= 'select A from T join S on T.A + 1 = null';  // FIRE sql-null-comparison
  Q.SQL.Clear;
  Q.SQL.Add('select A from T');
  Q.SQL.Add('where B = :B');
  Q.SQL.Add('and C = null');  // FIRE sql-null-comparison
  if AName <> '' then
    Q.SQL.Add('and D = null');  // FIRE sql-null-comparison
  Q.SQL.Text:= '''
    select A from T
    where B = null
    ''';  // the finding stands one line higher
end;

procedure TSqlTexts.NullsSilent(const AName: string);
begin
  Q.SQL.Text:= 'select A from T where B is null and C is not null';
  Q.SQL.Text:= 'select A from T where B is not distinct from null';
  Q.SQL.Text:= 'select A from T where B is distinct from null';
  Q.SQL.Text:= 'update T set A = null, B = null, T.C = null where D is null';
  Q.SQL.Text:= 'update T set ' + AName + ' = null where D = 1';
  Q.SQL.Text:= 'merge into T using S on T.A = S.A when matched then update set B = null';
  Q.SQL.Text:= 'insert into T (A, B) values (1, null)';
  Q.SQL.Text:= 'select A from T where B in (1, null)';
  Q.SQL.Text:= 'select A from T where B not in (1, 2) and C in (3, coalesce(D, null))';
  Q.SQL.Text:= 'select A from T where B = ''X = null''';
  Q.SQL.Text:= 'select A from T where B = 1 /* and C = null */';
  Q.SQL.Text:= 'select A from T where B = NULL_FLAG';
  Q.SQL.Text:= 'execute block as declare variable X integer = null; begin X = null; if (X is null) then X = null; end';
  Q.SQL.Text:= 'create procedure P (A integer = null) as begin A = null; end';
  Q.SQL.Clear;
  Q.SQL.Add('update T set');
  Q.SQL.Add('A = null');
  Q.SQL.Add(', B = null');
  raise Exception.Create('Select a value: where B = null is not allowed here');
end;

procedure TSqlTexts.Inserts(const ATable: string);
begin
  Q.SQL.Text:= 'insert into T values (1, 2)';  // FIRE sql-insert-without-columns
  Q.SQL.Text:= 'insert into T select * from S';  // FIRE sql-insert-without-columns
  Q.SQL.Text:= 'INSERT INTO "T" (select A from S)';  // FIRE sql-insert-without-columns
  Q.SQL.Text:= 'insert or replace into T values (' + ATable + ')';  // FIRE sql-insert-without-columns
  Q.SQL.Text:= 'insert into T (A, B) values (1, 2)';
  Q.SQL.Text:= 'insert into T (A, B) select A, B from S';
  Q.SQL.Text:= 'insert into T default values';
  Q.SQL.Text:= 'insert into ' + ATable + ' values (1, 2)';
  Q.SQL.Text:= 'insert into T' + ATable + ' values (1, 2)';
  Q.SQL.Text:= 'create table MINE (A integer, B integer)';
  Q.SQL.Text:= 'insert into MINE values (1, 2)';
  Q.SQL.Text:= 'update or insert into T (A) values (1)';
  Q.SQL.Text:= 'update or insert into T values (1) matching (A)';  // FIRE sql-insert-without-columns
end;

procedure TSqlTexts.Joins(const ATable: string; AAll: Boolean);
var
  S: string;
begin
  Q.SQL.Text:= 'select A from T' +
    'where B = 1';  // FIRE sql-joined-without-space
  Q.SQL.Text:= 'select A from' +
    'T where B = 1';  // FIRE sql-joined-without-space
  Q.SQL.Text:= 'select A from T where B = :B' +
    'and C = 1';  // FIRE sql-joined-without-space
  Q.SQL.Text:= C_HEAD + C_TAIL;
  if AAll then
    Q.SQL.Text:= Q.SQL.Text + ' union all select A from T' +
      'where B = 2';  // FIRE sql-joined-without-space
  S:= 'select A from T';
  S:= S + 'where B = 1';  // FIRE sql-joined-without-space
  S:= 'select A from T';
  if AAll then S:= S + ' where B = 1 ';
  S:= S + 'order by A';
  S:= 'select A from T ';
  S:= S + 'where B = 1';
  Q.SQL.Text:= 'select A from T ' + 'where B = 1';
  Q.SQL.Text:= 'select A from T' + ' where B = 1';
  Q.SQL.Text:= 'select A from T' + sLineBreak + 'where B = 1';
  Q.SQL.Text:= 'select A from T' + #13#10 + 'where B = 1';
  Q.SQL.Text:= 'select A from T' + #13#10'where B = 1';
  Q.SQL.Text:= 'select A from ' + ATable + 'where B = 1';
  Q.SQL.Text:= 'select A, VERY_LONG' + '_NAME_FROM' + '_X from T';
  Q.SQL.Text:= 'select A from T where B = ''x' + 'and y''';
  Q.SQL.Text:= 'select A from T where B = 1' + ') or' + 'der by A';
  Q.SQL.Text:= 'select A from T where C = (1)' + 'and B = 2';
  Q.SQL.Clear;
  Q.SQL.Add('select A from T');
  Q.SQL.Add('where B = 1');
  raise Exception.Create('Nothing to select' + 'from here');
end;

procedure TSqlTexts.Likes(const AName: string);
begin
  Q.SQL.Text:= 'select A from T where B like ''%x''';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%'' || :B';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= 'select A from T where B like ''%' + AName + '%''';  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= Format('select A from T where B like ''%%%s%%''', [AName]);  // FIRE sql-like-leading-wildcard
  Q.SQL.Text:= Format('select A from T where B like ''%s%%''', [AName]);
  Q.SQL.Text:= 'select A from T where B like ''x%''';
  Q.SQL.Text:= 'select A from T where B like :B';
  Q.SQL.Text:= 'select A from T where B not like ''%x''';
  Q.SQL.Text:= 'select A from T where B containing ''x''';
end;

end.
