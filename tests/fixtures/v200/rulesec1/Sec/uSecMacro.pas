unit uSecMacro;

{ SEC-015: FireDAC macro text and raw SQL lines taken from input. Marker = expected verdict of the line. }

interface

uses
  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param, Vcl.StdCtrls, Vcl.Forms;

type
  TGauge = class
  private
    FValue: string;
  public
    property Value: string read FValue write FValue;
  end;

  TFmMacro = class(TForm)
    Edit1: TEdit;
    Q: TFDQuery;
    Cmd: TFDCommand;
    FGauge: TGauge;
    procedure Macros;
    procedure TypedMacro;
    procedure EscapedMacro;
    procedure ListedName;
    procedure RawText;
    procedure Clean;
  end;

implementation

procedure TFmMacro.Macros;
var
  M: TFDMacro;
  S: string;
begin
  Q.MacroByName('W').AsRaw := Edit1.Text; { macro-raw-bad }
  Q.MacroByName('W').Value := Edit1.Text; { macro-value-bad }
  Q.Macros.MacroByName('W').AsRaw := Edit1.Text; { macros-raw-bad }
  Q.Macros[0].AsRaw := Edit1.Text; { macro-index-bad }
  Q.MacroByName( 'W' ).AsRaw := Edit1.Text; { macro-spaced-bad }
  S := 'NAME = ''' + Edit1.Text + '''';
  Q.MacroByName('W').AsRaw := S; { macro-local-bad }
  M := Q.MacroByName('W');
  M.AsRaw := Edit1.Text; { macro-var-raw-bad }
  M.Value := Edit1.Text; { macro-var-value-bad }
end;

procedure TFmMacro.TypedMacro;
begin
  Q.MacroByName('T').DataType := mdIdentifier;
  Q.MacroByName('T').Value := Edit1.Text; { macro-typed-near }
end;

// FireDAC writes AsString and AsIdentifier as an escape in curly braces and parses that text again: a closing brace
// in the value ends the escape and the rest is SQL (seen on SQLite: every row comes back).
procedure TFmMacro.EscapedMacro;
var
  M: TFDMacro;
begin
  Q.MacroByName('W').AsString := Edit1.Text; { macro-string-bad }
  Q.Macros[0].AsString := Edit1.Text; { macro-string-index-bad }
  Q.MacroByName('W').AsIdentifier := Edit1.Text; { macro-identifier-bad }
  Q.Macros[0].AsIdentifier := Edit1.Text; { macro-identifier-index-bad }
  M := Q.MacroByName('W');
  M.AsString := Edit1.Text; { macro-var-string-bad }
  M.AsIdentifier := Edit1.Text; { macro-var-identifier-bad }
end;

procedure TFmMacro.ListedName;
const
  TABLES: array [0 .. 1] of string = ('CUSTOMER', 'ORDERS');
begin
  Q.MacroByName('T').AsIdentifier := TABLES[StrToInt(Edit1.Text)]; { macro-identifier-listed-near }
  Q.MacroByName('T').AsIdentifier := 'CUSTOMER'; { macro-identifier-const-near }
  Q.MacroByName('T').AsString := 'CUSTOMER'; { macro-string-const-near }
  Q.MacroByName('T').AsString := IntToStr(StrToInt(Edit1.Text)); { macro-string-int-near }
end;

procedure TFmMacro.RawText;
begin
  Q.SQL[0] := Edit1.Text; { sql-line-bad }
  Q.SQL.Strings[1] := Edit1.Text; { sql-strings-bad }
  Q.SQL.SetText(PChar(Edit1.Text)); { sql-settext-bad }
  Cmd.Execute(Edit1.Text); { cmd-execute-bad }
end;

procedure TFmMacro.Clean;
begin
  Q.MacroByName('W').AsRaw := 'ID = 1'; { macro-const-near }
  Q.MacroByName('W').AsRaw := IntToStr(StrToInt(Edit1.Text)); { macro-int-near }
  Q.MacroByName('W').AsRaw := QuotedStr(Edit1.Text); { macro-quoted-near }
  Q.MacroByName('W').AsInteger := StrToInt(Edit1.Text); { macro-asinteger-near }
  Q.ParamByName('P').AsString := Edit1.Text; { param-asstring-near }
  Q.ParamByName('P').Value := Edit1.Text; { param-value-near }
  Q.FieldByName('F').AsString := Edit1.Text; { field-near }
  FGauge.Value := Edit1.Text; { other-value-near }
end;

end.
