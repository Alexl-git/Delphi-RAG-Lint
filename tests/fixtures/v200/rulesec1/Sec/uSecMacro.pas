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
  Q.MacroByName('W').AsIdentifier := Edit1.Text; { macro-identifier-near }
  Q.MacroByName('W').AsInteger := StrToInt(Edit1.Text); { macro-asinteger-near }
  Q.ParamByName('P').AsString := Edit1.Text; { param-asstring-near }
  Q.ParamByName('P').Value := Edit1.Text; { param-value-near }
  Q.FieldByName('F').AsString := Edit1.Text; { field-near }
  FGauge.Value := Edit1.Text; { other-value-near }
end;

end.
