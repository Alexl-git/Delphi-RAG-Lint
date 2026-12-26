unit uHelperFill;

{ used-before-assignment: a helper hides the method of its class, so its parameter says what the call does (PREC28-B). }

interface

type
  TReadSource = class
  public
    procedure Fill(var ABuf; ACount: Integer);
  end;

  TReadHelper = class helper for TReadSource
  public
    procedure Fill(ACode, ACount: Integer);
  end;

  TFillSource = class
  public
    procedure Fill(ACode, ACount: Integer);
  end;

  TFillHelper = class helper for TFillSource
  public
    procedure Fill(var ABuf; ACount: Integer);
  end;

procedure ByValue(ASource: TReadSource);
procedure ByReference(ASource: TFillSource);

implementation

procedure TReadSource.Fill(var ABuf; ACount: Integer);
begin
  FillChar(ABuf, ACount, 0);
end;

procedure TReadHelper.Fill(ACode, ACount: Integer);
begin
  Writeln(ACode, ACount);
end;

procedure TFillSource.Fill(ACode, ACount: Integer);
begin
  Writeln(ACode, ACount);
end;

procedure TFillHelper.Fill(var ABuf; ACount: Integer);
begin
  FillChar(ABuf, ACount, 0);
end;

procedure ByValue(ASource: TReadSource);
var
  Buf: array[0..7] of Byte;
begin
  ASource.Fill(Buf[0], 8); // HIT
end;

procedure ByReference(ASource: TFillSource);
var
  Buf: array[0..7] of Byte;
begin
  ASource.Fill(Buf[0], 8);
end;

end.
