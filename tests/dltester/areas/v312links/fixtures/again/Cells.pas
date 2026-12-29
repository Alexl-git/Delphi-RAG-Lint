unit Cells;

interface

uses
  Winapi.Windows;

type
  TCell = type DWORD;
  TRoom = Cardinal;
  TPlan = class
    FCells: array[0..3] of TCell;
    FMore : TArray<TCell>;
    FRooms: array[0..3] of TRoom;
    procedure Fill;
  end;

implementation

procedure TPlan.Fill;
begin
  FCells[0]:= 1;
  FMore[0]:= 2;
  FRooms[0]:= 3;
end;

end.
