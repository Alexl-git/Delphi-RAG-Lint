unit Vendor.Doors;

interface

const
  DOORS_NEW = 2;

function OpenDoor(AMode: Integer; var AHandle: Integer): Boolean; stdcall;
function MoveDoor(AHandle: Integer; var AOld: Integer): Boolean; stdcall;

implementation

const
  DOORS_DLL = 'doors.dll';

function OpenDoor; external DOORS_DLL name 'OpenDoor';
function MoveDoor; external DOORS_DLL name 'MoveDoor';

end.
