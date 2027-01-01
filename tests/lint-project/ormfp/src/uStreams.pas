unit uStreams;

interface

uses
  System.Classes;

type
  TMine = class(TStream)
  public
    function Total: NativeInt;
    procedure Go(pFrom: TStream; pBig: NativeInt);
  end;

implementation

function TMine.Total: NativeInt;
begin
  Result:= 1;
end;

procedure TMine.Go(pFrom: TStream; pBig: NativeInt);
var
  Buffer: array[0..15] of Byte;
  Count: Cardinal;
begin
  Count:= 8;
  if Cardinal(Read(Buffer[0], Count)) <> Count then Exit;
  if Cardinal(pFrom.Read(Buffer[0], Count)) <> Count then Exit;
  if Integer(Write(Buffer[0], 8)) <> 8 then Exit;
  if Cardinal(Read(Buffer[0], pBig)) <> Count then Exit; // HIT nativeint-truncation
  if Integer(Total) = 1 then Exit; // HIT nativeint-truncation
end;

end.
