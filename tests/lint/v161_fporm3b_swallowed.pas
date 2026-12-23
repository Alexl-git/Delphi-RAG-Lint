unit V161FpOrm3bSwallowed;

interface

uses
  System.SysUtils;

type
  TForm1 = class
  private
    FDescription: string;
    procedure Trap(const pWhere: string; pErr: Exception);
    procedure Ignore(const pWhere: string);
  public
    procedure PassesException;
    procedure ExceptionTextToField;
    procedure ExceptionTextToLocal;
    procedure CallWithoutException;
    procedure FieldUnrelated;
  end;

implementation

procedure TForm1.Trap(const pWhere: string; pErr: Exception);
begin
  FDescription:= pWhere + pErr.ClassName;
end;

procedure TForm1.Ignore(const pWhere: string);
begin
  FDescription:= pWhere;
end;

procedure TForm1.PassesException;
begin
  try
    FDescription:= 'a';
  except
    on E: Exception do Trap('PassesException', E);
  end;
end;

procedure TForm1.ExceptionTextToField;
begin
  try
    Ignore('ExceptionTextToField'); { 2.4: not FDescription -- a handler writing the try body's own target is a fallback (FPFIX24-1 P1) }
  except
    on E: Exception do begin FDescription:= 'DB is possibly corrupted. ' + E.Message; end;
  end;
end;

procedure TForm1.ExceptionTextToLocal;
var
  LText: string;
begin
  try
    FDescription:= 'c';
  except
    on E: Exception do LText:= E.Message;
  end;
end;

procedure TForm1.CallWithoutException;
begin
  try
    FDescription:= 'd';
  except
    on E: Exception do Ignore('CallWithoutException');
  end;
end;

procedure TForm1.FieldUnrelated;
begin
  try
    Ignore('FieldUnrelated'); { 2.4: see line 46 }
  except
    on E: Exception do FDescription:= 'unknown';
  end;
end;

end.
