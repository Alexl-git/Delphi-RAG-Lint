unit uApiText;

{ used-before-assignment: a character array handed over as its address (PREC28-B). }

interface

uses
  Winapi.Windows,
  Vendor.Doors;

function NameOf(ADoor: THandle): string;
function Joined: string;
function Picked(ADoor: THandle): string;
function Sized(ASource: PWideChar): string;
procedure Paint(AIndex: Integer);
procedure PaintOne;
function TitleOf(ACount: Integer): string;

implementation

function NameOf(ADoor: THandle): string;
var
  Item: TDoorItem;
  Buffer: array[0..255] of Char;
begin
  Item.Mask := 1;
  Item.pszText := Buffer;
  Item.cchText := Length(Buffer);
  SendMessage(ADoor, 4, 0, LPARAM(@Item));
  Result := Buffer;
end;

function Joined: string;
var
  Buffer: array[0..255] of Char;
begin
  Result := Buffer; // HIT
end;

{ the address went to the API with the record, the call fills the array }
function Picked(ADoor: THandle): string;
var
  Item: TDoorItem;
  Buffer: array[0..255] of Char;
begin
  Item.Mask := 1;
  Item.pszText := Buffer;
  if AskTheDoor(ADoor, Item) then
    Result := Buffer;
end;

function TextFrom(ADest: PWideChar; ASize: Integer; ASource: PWideChar): Integer; stdcall; external 'texts.dll';

{ High is answered by the compiler }
function Sized(ASource: PWideChar): string;
var
  Buffer: array[0..255] of Char;
begin
  TextFrom(Buffer, High(Buffer), ASource);
  Result := Buffer;
end;

procedure Paint(AIndex: Integer);
var
  Colours: array[0..15] of TDoorColour;
begin
  with Colours[AIndex] do
  begin
    Red := 1;
    Blue := 2;
  end;
  PaintDoor(Colours[AIndex]);
end;

procedure PaintOne;
var
  Colour: TDoorColour;
begin
  with Colour do
  begin
    FillChar(Colour, SizeOf(Colour), 0);
    Blue := 2;
  end;
  PaintDoor(Colour);
end;

{ the type is a string, the class of that name is in a unit nobody uses here }
function TitleOf(ACount: Integer): string;
var
  Title: TDoorName;
begin
  if ACount > 0 then
    Title := 'open';
  Result := Title;
end;

end.
