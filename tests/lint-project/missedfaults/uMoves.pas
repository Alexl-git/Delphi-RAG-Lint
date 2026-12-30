unit uMoves;

interface

type
  TMoves = class
  private
    FData: array of Integer;
    FCount: Integer;
    procedure DeleteOld(Index: Integer);
    procedure DeleteArray(Index: Integer);
    procedure DeleteStored(Index: Integer);
    procedure DeleteRight(Index: Integer);
    procedure DeleteLowered(Index: Integer);
    procedure InsertGap(Index: Integer);
    procedure CountStays(Index: Integer);
  end;

implementation

procedure TMoves.DeleteOld(Index: Integer);
begin
  Move(FData[Index + 1], FData[Index], (FCount - Index) * SizeOf(Integer)); // HIT
  Dec(FCount);
end;

procedure TMoves.DeleteArray(Index: Integer);
begin
  System.Move(FData[Index + 1], FData[Index], (Length(FData) - Index) * SizeOf(FData[0])); // HIT
  SetLength(FData, Length(FData) - 1);
end;

procedure TMoves.DeleteStored(Index: Integer);
var
  Rest: Integer;
begin
  Rest := FCount - Index;
  Move(FData[Index + 1], FData[Index], SizeOf(Integer) * Rest); // HIT
  FCount := FCount - 1;
end;

{ one less }
procedure TMoves.DeleteRight(Index: Integer);
begin
  Move(FData[Index + 1], FData[Index], (FCount - Index - 1) * SizeOf(Integer));
  Dec(FCount);
end;

{ the count is the new one already }
procedure TMoves.DeleteLowered(Index: Integer);
begin
  Dec(FCount);
  Move(FData[Index + 1], FData[Index], (FCount - Index) * SizeOf(Integer));
end;

{ makes room: the other direction }
procedure TMoves.InsertGap(Index: Integer);
begin
  SetLength(FData, FCount + 1);
  Move(FData[Index], FData[Index + 1], (FCount - Index) * SizeOf(Integer));
  Inc(FCount);
end;

{ nobody says that FCount is the count before the deletion }
procedure TMoves.CountStays(Index: Integer);
begin
  Move(FData[Index + 1], FData[Index], (FCount - Index) * SizeOf(Integer));
end;

end.