unit Vendor.Doors;

interface

uses
  Vendor.Frame;

const
  DOORS_NEW = 2;

type
  TDoorItem = record
    Mask: Integer;
    pszText: PChar;
    cchText: Integer;
  end;

  TDoorName = type string;

  TDoorFrame = Vendor.Frame.TDoorFrame;

  TDoorColour = record
    Red, Blue: Byte;
  end;

function OpenDoor(AMode: Integer; var AHandle: Integer): Boolean; stdcall;
function MoveDoor(AHandle: Integer; var AOld: Integer): Boolean; stdcall;
procedure PaintDoor(const AColour: TDoorColour); stdcall;

implementation

const
  DOORS_DLL = 'doors.dll';

procedure PaintDoor; external DOORS_DLL name 'PaintDoor';
function OpenDoor; external DOORS_DLL name 'OpenDoor';
function MoveDoor; external DOORS_DLL name 'MoveDoor';

end.
