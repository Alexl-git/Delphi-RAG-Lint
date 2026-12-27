unit uRaw;

interface

uses
  Winapi.Windows, System.SysUtils;

type
  TStack = array[0..7] of Pointer;
  TPart = record
    Kind: Integer;
    Text: string;
  end;
  TParam = record
    Name: string;
    Value: TPart;
    Flags: Integer;
  end;
  TParams = array[0..99] of TParam;
  PParams = ^TParams;
  TColumns = record
    Handle: TObject;
    Infos: array of Integer;
    Count: Integer;
  end;
  PColumns = ^TColumns;
  TCallData = record
    Size: Integer;
    Data: Pointer;
  end;
  TTexts = array[0..99] of WideString;
  PTexts = ^TTexts;
  TReader = class
    FPlace: Pointer;
    procedure DropInfos(AColumns: PColumns);
    procedure CountInfos(AColumns: PColumns);
    procedure CloseAll(AColumns: PColumns);
    procedure CloseCounted(AColumns: PColumns);
    procedure CloseTooEarly(AColumns: PColumns);
    procedure Grow(ACount: Integer);
    procedure Shrink(ACount: Integer);
    procedure Keep(const AValue: IInterface);
    procedure KeepBare(const AValue: IInterface);
  end;

procedure ClearStack(var AStack: TStack);
procedure ReadParams;
procedure ReadParamsHalf;
procedure ReadParamsAgain;
procedure CallOut(const AName: string);
procedure CallOutFirst(const AName: string);
procedure WithNew(const AName: string);
procedure WithUsed(const AName: string);
procedure NoBytes(const AName: string);

implementation

var
  GTexts: PTexts = nil;

procedure Deliver(var AData: TCallData);
begin
  if AData.Size = 0 then PParams(AData.Data)^[0].Name:= 'x';
end;

procedure ClearStack(var AStack: TStack);
begin
  FillChar(AStack, SizeOf(AStack), 0); // OK managed-type-raw-memory
end;

procedure ReadParams;
var
  P: TParam;
  I: Integer;
begin
  for I:= 0 to 9 do
  begin
    P.Name:= '';
    P.Value.Text:= '';
    FillChar(P, SizeOf(P), 0); // OK managed-type-raw-memory
    P.Name:= IntToStr(I);
    P.Value.Text:= P.Name;
    Writeln(P.Name);
  end;
end;

procedure ReadParamsHalf;
var
  P: TParam;
  I: Integer;
begin
  for I:= 0 to 9 do
  begin
    P.Name:= '';
    FillChar(P, SizeOf(P), 0); // HIT managed-type-raw-memory
    P.Name:= IntToStr(I);
    P.Value.Text:= P.Name;
    Writeln(P.Name);
  end;
end;

procedure ReadParamsAgain;
var
  P: TParam;
  I: Integer;
begin
  for I:= 0 to 9 do
  begin
    P.Name:= '';
    P.Value.Text:= '';
    P.Name:= IntToStr(I);
    FillChar(P, SizeOf(P), 0); // HIT managed-type-raw-memory
    Writeln(P.Name);
  end;
end;

procedure CallOut(const AName: string);
var
  Call: TCallData;
  P: TParam;
begin
  Call.Data:= @P;
  Call.Size:= Length(AName);
  FillChar(P, SizeOf(P), 0); // OK managed-type-raw-memory
  P.Name:= AName;
  Deliver(Call);
end;

procedure CallOutFirst(const AName: string);
var
  Call: TCallData;
  P: TParam;
begin
  Call.Data:= @P;
  Call.Size:= 0;
  Deliver(Call);
  FillChar(P, SizeOf(P), 0); // HIT managed-type-raw-memory
  P.Name:= AName;
end;

procedure TReader.DropInfos(AColumns: PColumns);
begin
  if Length(AColumns^.Infos) > 0 then SetLength(AColumns^.Infos, 0);
end;

procedure TReader.CountInfos(AColumns: PColumns);
begin
  AColumns^.Count:= Length(AColumns^.Infos);
end;

procedure TReader.CloseAll(AColumns: PColumns);
begin
  DropInfos(AColumns);
  FreeAndNil(AColumns^.Handle);
  if AColumns^.Count > 0 then
    FreeMem(AColumns); // OK managed-type-raw-memory
end;

procedure TReader.CloseCounted(AColumns: PColumns);
begin
  CountInfos(AColumns);
  FreeMem(AColumns); // HIT managed-type-raw-memory
end;

procedure TReader.CloseTooEarly(AColumns: PColumns);
begin
  DropInfos(AColumns);
  SetLength(AColumns^.Infos, 3);
  FreeMem(AColumns); // HIT managed-type-raw-memory
end;

procedure TReader.Grow(ACount: Integer);
begin
  ReallocMem(GTexts, 2 * ACount * SizeOf(WideString)); // OK managed-type-raw-memory
  ZeroMemory(@GTexts^[ACount], ACount * SizeOf(WideString));
end;

procedure TReader.Shrink(ACount: Integer);
begin
  ReallocMem(GTexts, ACount * SizeOf(WideString)); // HIT managed-type-raw-memory
end;

procedure TReader.Keep(const AValue: IInterface);
var
  Value: IInterface;
begin
  Value:= AValue;
  Value._AddRef;
  Move(Value, FPlace, SizeOf(Value)); // OK managed-type-raw-memory
end;

procedure TReader.KeepBare(const AValue: IInterface);
var
  Value: IInterface;
begin
  Value:= AValue;
  Move(Value, FPlace, SizeOf(Value)); // HIT managed-type-raw-memory
end;

procedure WithNew(const AName: string);
var
  P: TParam;
begin
  with P do
  begin
    FillChar(P, SizeOf(P), 0); // OK managed-type-raw-memory
    Name:= AName;
  end;
  Writeln(P.Name);
end;

procedure WithUsed(const AName: string);
var
  P: TParam;
begin
  with P do
  begin
    Name:= AName;
    FillChar(P, SizeOf(P), 0); // HIT managed-type-raw-memory
  end;
  Writeln(P.Name);
end;

procedure NoBytes(const AName: string);
var
  P: TParam;
begin
  P.Name:= AName;
  FillChar(P, 0, SizeOf(P)); // HIT managed-type-raw-memory
  Writeln(P.Name);
end;

procedure NoBytesYet;
var
  P: TParam;
begin
  FillChar(P, 0, SizeOf(P)); // HIT managed-type-raw-memory
  P.Name:= 'x';
end;

procedure NoCount(const AName: string);
var
  P: TParam;
begin
  P.Name:= AName;
  FillChar(P, 0, 0); // OK managed-type-raw-memory
end;
end.
