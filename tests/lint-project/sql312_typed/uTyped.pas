unit uTyped;

{ Typed text between quotes of an SQL or filter text. A line that ends in // HIT must be reported, every other line must not. }

interface

uses
  Classes, Controls, Forms, StdCtrls, Dialogs, uOther;

type
  TFormTyped = class(TForm)
    edtName: TEdit;
    edtValue: TcxTextEdit;
    cmbHeat: TComboBox;
    cxFree: TcxComboBox;
    cxList: TcxLookupComboBox;
    Memo1: TMemo;
    Query1: TQuery;
    ADOQuery1: TADOQuery;
    FDQuery1: TFDQuery;
    Table1: TQuery;
    Other1: TOtherQuery;
    procedure Whole;
    procedure Pieces;
    procedure Filters;
    procedure Formats;
    procedure ThroughLocal;
    procedure FillField;
    procedure UseField;
    procedure Callers;
    procedure FindName(const pName: string);
    procedure WithStatement;
    procedure Boxes;
    procedure Overwritten;
    procedure Sides(pBoth: Boolean);
    function NameFilter: string;
    procedure UseFunction;
    procedure Handed;
  private
    FTag: string;
  end;

implementation

uses
  SysUtils;

var
  GLast: string;

procedure TFormTyped.Whole;
begin
  Query1.SQL.Text:= 'SELECT * FROM CUST WHERE NAME = ''' + edtName.Text + ''''; // HIT
  ADOQuery1.SQL.Text:= 'SELECT * FROM CUST WHERE CITY = "' + Trim(edtName.Text) + '"'; // HIT
  FDQuery1.SQL.Text:= 'SELECT * FROM CUST WHERE NAME LIKE ''%' + edtValue.Text + '%'''; // HIT
  Other1.SQL.Text:= 'DELETE FROM CUST WHERE UPPER(NAME) = ' + #39 + UpperCase(Self.edtName.Text) + #39; // HIT
  Query1.SQL.Text:= 'INSERT INTO CUST (ID, NAME) VALUES (1, ''' + cxFree.Text + ''')'; // HIT
  Query1.SQL.Text:= 'SELECT * FROM CUST ' + // HIT
    'WHERE CODE = 7 ' +
    'AND NAME = ''' + cmbHeat.Text + '''';
  Query1.SQL.Text:= 'UPDATE CUST SET NAME = ''' + edtName.Text + ''', CITY = ''' + edtValue.Text + ''' WHERE ID = 1'; // HIT
end;

procedure TFormTyped.Pieces;
begin
  Query1.SQL.Clear;
  Query1.SQL.Add('SELECT * FROM CUST');
  Query1.SQL.Add('WHERE NAME = ''' + edtName.Text + ''''); // HIT
  Query1.SQL.Add('AND CITY = ' + Chr(39) + cxList.Text + Chr(39)); // HIT
  Query1.SQL.Strings[1]:= 'WHERE NAME = ''' + edtName.Text + ''''; // HIT
  Query1.Open;
end;

procedure TFormTyped.Filters;
begin
  Table1.Filter:= '(PARTNAME = ''' + edtValue.Text + ''')'; // HIT
  Table1.Filter:= 'PARTNAME = ''' + Memo1.Text + ''''; // HIT
end;

procedure TFormTyped.Formats;
begin
  Table1.Filter:= Format('(RSLTID = %d) AND (SID = ''%s'')', [7, edtName.Text]); // HIT
  Query1.SQL.Add(Format('WHERE NAME = "%s"', [edtName.Text])); // HIT
  Query1.SQL.Add(Format('WHERE %1:s = ''%0:s''', [edtName.Text, 'NAME'])); // HIT
  Table1.Filter:= 'ID = 1 AND ' + Format('NAME = ''%s''', [edtName.Text]); // HIT
end;

procedure TFormTyped.ThroughLocal;
var
  S, N: string;
begin
  S:= 'HEAT = ''' + cmbHeat.Text + ''''; // HIT
  Table1.Filter:= S;
  N:= Trim(edtName.Text);
  Query1.SQL.Text:= 'SELECT * FROM CUST WHERE NAME = ''' + N + ''''; // HIT
  S:= 'SELECT * FROM CUST WHERE ID = 1';
  S:= S + ' AND NAME = ''' + N + ''''; // HIT
  Query1.SQL.Add(S + ' ORDER BY NAME');
end;

procedure TFormTyped.FillField;
begin
  FTag:= edtName.Text;
  GLast:= edtValue.Text;
end;

procedure TFormTyped.UseField;
begin
  Query1.SQL.Add(Format('WHERE TAG = "%s"', [FTag])); // HIT
  Table1.Filter:= 'TAG = ''' + GLast + ''''; // HIT
end;

procedure TFormTyped.Callers;
begin
  FindName(edtName.Text);
end;

procedure TFormTyped.FindName(const pName: string);
begin
  Table1.Filter:= 'NAME = ''' + pName + ''''; // HIT
end;

procedure TFormTyped.WithStatement;
begin
  with Query1 do
  begin
    SQL.Clear;
    SQL.Add('SELECT * FROM CUST WHERE NAME = ''' + edtName.Text + ''''); // HIT
    Open;
  end;
  with Table1 do
    Filter:= 'NAME = ''' + edtName.Text + ''''; // HIT
end;

procedure TFormTyped.Boxes;
var
  S: string;
begin
  Table1.Filter:= 'NAME = ''' + InputBox('Find', 'Name', '') + ''''; // HIT
  S:= '';
  if InputQuery('Find', 'Name', S) then
    Table1.Filter:= 'NAME = ''' + S + ''''; // HIT
end;

{ the second value is the typed one }
procedure TFormTyped.Overwritten;
var
  S: string;
begin
  S:= 'X';
  S:= edtName.Text;
  Table1.Filter:= 'NAME = ''' + S + ''''; // HIT
end;

procedure TFormTyped.Sides(pBoth: Boolean);
var
  S: string;
begin
  S:= edtName.Text;
  if pBoth then
    S:= 'ALL';
  Table1.Filter:= 'NAME = ''' + S + ''''; // HIT
end;

function TFormTyped.NameFilter: string;
begin
  Result:= 'NAME = ''' + edtName.Text + ''''; // HIT
end;

procedure TFormTyped.UseFunction;
begin
  Table1.Filter:= NameFilter;
end;

procedure OpenQuery(const pQuery: TQuery; const pSql: string);
begin
  pQuery.SQL.Text:= pSql;
end;

{ a routine of the program that takes the statement }
procedure TFormTyped.Handed;
begin
  OpenQuery(Query1, 'SELECT * FROM CUST WHERE NAME = ''' + edtName.Text + ''''); // HIT
end;

end.