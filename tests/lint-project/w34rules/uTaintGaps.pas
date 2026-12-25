unit uTaintGaps;

{ taint-resource-injection (RES), taint-sql-injection at FireDAC macros (SQL) and taint-path-traversal at the target folder of
  an archive entry (PATH). A line marked HIT must carry a finding of the named rule; every other line must not. }

interface

uses
  System.SysUtils, System.Classes, System.Zip, Data.DB, Data.Win.ADODB, FireDAC.Comp.Client, FireDAC.Stan.Param, Vcl.StdCtrls,
  Web.HTTPApp;

type
  TOwnSettings = class
    ConnectionString: string;
  end;

  TFmGaps = class
    Edit1: TEdit;
    Conn: TFDConnection;
    Ado: TADOConnection;
    Own: TOwnSettings;
    Q: TFDQuery;
    procedure Tainted;
    procedure Fixed;
    procedure RawAndIdentifier;
    procedure Quoted;
    procedure TypedText;
    procedure TypedRaw;
    procedure TypedNumber;
    procedure TypedLater(AType: TFDMacroDataType);
    procedure ReadsType;
    procedure Unpack(AZip: TZipFile; ARequest: TWebRequest);
    procedure UnpackByUser(AZip: TZipFile);
  end;

implementation

function DoubleQuotes(const S: string): string;
begin
  Result := StringReplace(S, '''', '''''', [rfReplaceAll]);
end;

procedure TFmGaps.Tainted;
begin
  Conn.ConnectionString := Edit1.Text; // HIT RES
  Conn.Params.Database := Edit1.Text; // HIT RES
  Ado.ConnectionString := 'Provider=X;Data Source=' + Edit1.Text; // HIT RES
  Own.ConnectionString := Edit1.Text;
end;

procedure TFmGaps.Fixed;
begin
  Conn.ConnectionString := 'DriverID=FB;Database=x';
  Conn.Params.Database := 'x';
  Q.MacroByName('W').AsRaw := 'x = 1';
  Q.MacroByName('W').AsIdentifier := 'T1';
end;

procedure TFmGaps.RawAndIdentifier;
begin
  Q.MacroByName('W').AsRaw := Edit1.Text; // HIT SQL
  Q.Macros[0].AsRaw := Edit1.Text; // HIT SQL
  Q.MacroByName('W').AsIdentifier := Edit1.Text; // HIT SQL
end;

procedure TFmGaps.Quoted;
begin
  Q.MacroByName('W').AsRaw := QuotedStr(Edit1.Text);
  Q.MacroByName('W').AsRaw := DoubleQuotes(Edit1.Text);
  Q.MacroByName('A').AsString := QuotedStr(Edit1.Text); // HIT SQL
  Q.MacroByName('B').AsIdentifier := AnsiQuotedStr(Edit1.Text, '"'); // HIT SQL
  Q.MacroByName('C').AsString := DoubleQuotes(Edit1.Text); // HIT SQL
  Q.MacroByName('D').AsString := IntToStr(StrToInt(Edit1.Text));
  Q.MacroByName('E').AsString := QuotedStr('fixed');
end;

procedure TFmGaps.TypedText;
var
  M: TFDMacro;
begin
  M := Q.MacroByName('W');
  M.DataType := mdIdentifier;
  M.Value := Edit1.Text; // HIT SQL
end;

procedure TFmGaps.TypedRaw;
begin
  Q.MacroByName('W').DataType := TFDMacroDataType.mdString;
  Q.MacroByName('W').Value := Edit1.Text; // HIT SQL
end;

procedure TFmGaps.TypedNumber;
begin
  Q.MacroByName('W').DataType := mdInteger; { VarAsType makes a number of it or raises; mdString is only named here }
  Q.MacroByName('W').Value := Edit1.Text;
end;

procedure TFmGaps.TypedLater(AType: TFDMacroDataType);
begin
  Q.MacroByName('W').DataType := AType;
  Q.MacroByName('W').Value := Edit1.Text;
end;

procedure TFmGaps.ReadsType;
begin
  if Q.MacroByName('W').DataType <> mdFloat then Exit;
  Q.MacroByName('W').Value := Edit1.Text;
end;

procedure TFmGaps.Unpack(AZip: TZipFile; ARequest: TWebRequest);
begin
  AZip.Extract(0, ARequest.QueryFields.Values['dir']); // HIT PATH
  AZip.Extract(0, 'C:\Fixed');
end;

procedure TFmGaps.UnpackByUser(AZip: TZipFile);
begin
  AZip.Extract(0, Edit1.Text);
end;

end.
