unit uSwallows;

{ try-except-swallowed: a routine that raises, EAbort, a text kept in a field (PREC28-B). }

interface

type
  TReader = class
  private
    FErrorMessage: string;
    FHiddenText: string;
  public
    procedure RaiseReadError(ACode: Integer);
    procedure ReadAll(AValue: Integer);
    procedure ReadSome(AValue: Integer);
    procedure ReadText(AValue: Integer);
    procedure ReadHidden(AValue: Integer);
    procedure ReadNothing(AValue: Integer);
    property ErrorMessage: string read FErrorMessage;
  end;

implementation

uses
  System.SysUtils;

procedure TReader.RaiseReadError(ACode: Integer);
begin
  raise Exception.CreateFmt('error %d', [ACode]);
end;

procedure TReader.ReadAll(AValue: Integer);
begin
  try
    Writeln(AValue);
  except
    RaiseReadError(AValue);
  end;
end;

procedure TReader.ReadSome(AValue: Integer);
begin
  try
    Writeln(AValue);
  except
    on EAbort do;
  end;
end;

procedure TReader.ReadText(AValue: Integer);
begin
  try
    Writeln(AValue);
  except
    on E: Exception do
      FErrorMessage := E.Message;
  end;
end;

{ no property reads the field: nobody outside learns of the error. property HiddenText: string read FHiddenText; }
procedure TReader.ReadHidden(AValue: Integer);
begin
  try
    Writeln(AValue);
  except // HIT
    on E: Exception do
      FHiddenText := E.Message;
  end;
end;

procedure TReader.ReadNothing(AValue: Integer);
begin
  try
    Writeln(AValue);
  except // HIT
    AValue := 0;
  end;
end;

end.
