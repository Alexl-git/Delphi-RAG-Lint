unit uOutParam;

interface

type
  TPoint3 = record
    X, Y, Z: Integer;
  end;

  TNamed = record
    Name: string;
  end;

  IReader = interface
    procedure Read(var AValue: Integer);
  end;

  TReadEvent = procedure(var AValue: Integer) of object;

  TReader = class(TInterfacedObject, IReader)
  public
    procedure Read(var AValue: Integer);
    procedure Changed(var AValue: Integer); virtual;
    procedure Handler(var AValue: Integer);
    procedure Free1(var AValue: Integer);
    procedure Wire;
  private
    FEvent: TReadEvent;
  end;

procedure UseReaders;

implementation

procedure Whole(var AValue: Integer; // HIT
  const AText: string);
begin
  AValue:= Length(AText);
end;

procedure Branches(var APoint: TPoint3; AFull: Boolean); // HIT
begin
  if AFull then APoint:= Default(TPoint3)
  else
  begin
    APoint:= Default(TPoint3);
    APoint.X:= 1;
  end;
end;

{ one path leaves the value of the caller }
procedure Sometimes(var AValue: Integer; AFull: Boolean);
begin
  if AFull then AValue:= 1;
end;

procedure ReadFirst(var AValue: Integer);
begin
  AValue:= AValue + 1;
end;

{ only a part of the record is written }
procedure OnePart(var APoint: TPoint3);
begin
  APoint.X:= 1;
end;

{ out would clear AInto before the call: CleanText(S, S) would lose its text }
procedure CleanText(const AText: string; var AInto: string);
begin
  AInto:= AText + '.';
end;

procedure FillNamed(var ANamed: TNamed);
begin
  ANamed:= Default(TNamed);
end;

procedure TReader.Read(var AValue: Integer);
begin
  AValue:= 1;
end;

procedure TReader.Changed(var AValue: Integer);
begin
  AValue:= 2;
end;

procedure TReader.Handler(var AValue: Integer);
begin
  AValue:= 3;
end;

procedure TReader.Free1(var AValue: Integer); // HIT
begin
  AValue:= 4;
end;

procedure TReader.Wire;
begin
  FEvent:= Handler;
  if Assigned(FEvent) then Writeln('wired');
end;

procedure UseReaders;
var
  LValue: Integer;
  LPoint: TPoint3;
  LNamed: TNamed;
  LText: string;
  LReader: TReader;
begin
  LValue:= 0;
  LText:= 'a';
  Whole(LValue, LText);
  Branches(LPoint, True);
  Sometimes(LValue, True);
  ReadFirst(LValue);
  OnePart(LPoint);
  CleanText(LText, LText);
  FillNamed(LNamed);
  LReader:= TReader.Create;
  try
    LReader.Wire;
    LReader.Read(LValue);
    LReader.Changed(LValue);
    LReader.Free1(LValue);
  finally
    LReader.Free;
  end;
end;

end.
