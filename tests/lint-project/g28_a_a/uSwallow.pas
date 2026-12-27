unit uSwallow;

interface

uses System.SysUtils, Vcl.Forms;
type
  TFrm = class(TForm)
  private
    FRaisedCount: Integer;
    FShow: Boolean;
    FError: string;
  public
    procedure A;
    procedure B;
    procedure C;
    procedure D;
    procedure E1;
    procedure F1;
    procedure G;
  end;
  TOther = class
  private
    FError: string;
  public
    property Error: string read FError;
  end;
implementation
procedure Work; begin end;
procedure TFrm.A;
var RaisedCount: Integer;
begin
  RaisedCount := 0;
  try
    Work;
  except // HIT try-except-swallowed
    RaisedCount := RaisedCount + 1;
  end;
end;
procedure TFrm.B;
var ShowErrorCount: Integer;
begin
  try
    Work;
  except // HIT try-except-swallowed
    ShowErrorCount := 1;
  end;
end;
procedure TFrm.C;
var ShowMessages: Boolean;
begin
  try
    Work;
  except
    ShowMessages := False;
  end;
end;
procedure TFrm.D;
begin
  try
    Work;
  except // HIT try-except-swallowed
    Caption := 'Ready to go';
  end;
end;
procedure TFrm.E1;
var Error: Boolean;
begin
  Error := False;
  try
    Work;
  except // HIT try-except-swallowed
    Error := True;
  end;
end;
procedure TFrm.F1;
begin
  try
    Work;
  except // HIT try-except-swallowed
    AcquireExceptionObject;
  end;
end;
procedure TFrm.G;
begin
  try
    Work;
  except // HIT try-except-swallowed
    on E: Exception do FError := E.Message;
  end;
end;

end.
