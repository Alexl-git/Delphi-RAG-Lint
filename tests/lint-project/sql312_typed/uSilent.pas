unit uSilent;

{ The counter-cases: nothing here is reported, except the lines that end in // HIT, which stand beside them as a control. }

interface

uses
  Classes, Controls, Forms, StdCtrls, Dialogs, ADODB, uOther;

type
  TParts = class
    Conn: TADOConnection;
    Tree: TLabel;
  end;

  TFormSilent = class(TForm)
    edtName: TEdit;
    edtNumber: TEdit;
    edtShown: TEdit;
    edtKeys: TEdit;
    edtEnter: TEdit;
    cmbPick: TComboBox;
    cxPick: TcxComboBox;
    cxLookup: TcxLookupComboBox;
    cxImage: TcxImageComboBox;
    cxDate: TcxDateEdit;
    dbLookup: TDBLookupComboBox;
    lblName: TLabel;
    Mystery1: TMysteryEdit;
    Memo1: TMemo;
    Query1: TQuery;
    Table1: TQuery;
    procedure Quoted;
    procedure PickLists;
    procedure WholeStatement;
    procedure Names;
    procedure NoSql;
    procedure OwnValues;
    procedure ThroughObject;
    procedure MadeInCode;
    procedure NotQuoted;
    procedure Converted;
    procedure Doubled;
    procedure Keys;
    procedure edtKeysKeyPress(Sender: TObject; var Key: Char);
    procedure edtEnterKeyPress(Sender: TObject; var Key: Char);
  private
    FParts: TParts;
    FEdit: TEdit;
  end;

implementation

uses
  SysUtils;

const
  STATION = 'A1';

{ 9 }
procedure TFormSilent.Quoted;
begin
  Query1.SQL.Text:= 'SELECT * FROM CUST WHERE NAME = ''' + edtName.Text + ''''; // HIT
  Query1.SQL.Text:= 'SELECT * FROM CUST WHERE NAME = ' + QuotedStr(edtName.Text);
  Query1.SQL.Text:= 'SELECT * FROM CUST WHERE NAME = ' + AnsiQuotedStr(edtName.Text, '''');
  Query1.SQL.Text:= 'SELECT * FROM CUST WHERE NAME = ' + QuoteName(edtName.Text);
  Table1.Filter:= Format('ID = ''%d''', [StrToInt(lblName.Caption)]);
end;

{ 10 }
procedure TFormSilent.PickLists;
begin
  Table1.Filter:= 'NAME = ''' + cmbPick.Text + '''';
  Table1.Filter:= 'NAME = ''' + cxPick.Text + '''';
  Table1.Filter:= 'NAME = ''' + cxLookup.Text + '''';
  Table1.Filter:= 'NAME = ''' + cxImage.Text + '''';
  Table1.Filter:= 'DAY = ''' + cxDate.Text + '''';
  Table1.Filter:= 'NAME = ''' + dbLookup.Text + '''';
  Table1.Filter:= 'NAME = ''' + edtNumber.Text + '''';
  Table1.Filter:= 'NAME = ''' + edtShown.Text + '''';
end;

{ 11 }
procedure TFormSilent.WholeStatement;
begin
  Query1.SQL.Text:= Memo1.Text;
  Query1.SQL.Add(edtName.Text);
  Query1.SQL.Add(ParamStr(1));
  Table1.Filter:= edtName.Text;
end;

{ 12 }
procedure TFormSilent.Names;
begin
  Query1.SQL.Text:= 'SELECT * FROM ' + edtName.Text;
  Query1.SQL.Text:= 'SELECT * FROM "' + edtName.Text + '" WHERE ID = 1';
  Query1.SQL.Text:= 'SELECT * FROM CUST ORDER BY ' + edtName.Text;
end;

{ 13 }
procedure TFormSilent.NoSql;
begin
  Memo1.Lines.Add('fsd.RootPath:= ''' + edtName.Text + ''';');
  WriteLn(Format('Name = "%s"', [edtName.Text]));
  ShowMessage('Name = ''' + edtName.Text + '''');
  lblName.Caption:= 'Name = ''' + edtName.Text + '''';
end;

{ 14 }
procedure TFormSilent.OwnValues;
var
  Machine: string;
begin
  Machine:= GetEnvironmentVariable('COMPUTERNAME');
  Table1.Filter:= 'STATION = ''' + STATION + '''';
  Table1.Filter:= 'STATION = ''' + Machine + '''';
  Table1.Filter:= 'STATION = ''' + lblName.Caption + '''';
end;

{ 15 }
procedure TFormSilent.ThroughObject;
begin
  FParts.Conn.ConnectionString:= edtName.Text;
  Table1.Filter:= 'NAME = ''' + FParts.Tree.Caption + '''';
end;

{ 16 }
procedure TFormSilent.MadeInCode;
begin
  Table1.Filter:= 'NAME = ''' + FEdit.Text + '''';
  Table1.Filter:= 'NAME = ''' + Mystery1.Text + '''';
end;

procedure TFormSilent.NotQuoted;
begin
  Query1.SQL.Text:= 'SELECT * FROM CUST WHERE ID = ' + edtName.Text;
end;

{ a text that is no number does not come this far }
procedure TFormSilent.Converted;
begin
  if StrToInt(edtName.Text) > 0 then
    Table1.Filter:= 'ID = ''' + edtName.Text + '''';
end;

procedure TFormSilent.Doubled;
var
  S, T: string;
begin
  S:= StringReplace(edtName.Text, '''', '''''', [rfReplaceAll]);
  Table1.Filter:= 'NAME = ''' + S + '''';
  T:= edtName.Text;
  T:= 'fixed';
  Table1.Filter:= 'NAME = ''' + T + '''';
end;

procedure TFormSilent.Keys;
begin
  Table1.Filter:= 'NAME = ''' + edtKeys.Text + '''';
  Table1.Filter:= 'NAME = ''' + edtEnter.Text + ''''; // HIT
end;

procedure TFormSilent.edtKeysKeyPress(Sender: TObject; var Key: Char);
begin
  if not (Key in ['0'..'9', #8]) then
    Key:= #0;
end;

{ only the Enter key }
procedure TFormSilent.edtEnterKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
    Key:= #0;
end;

end.