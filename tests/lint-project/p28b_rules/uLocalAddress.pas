unit uLocalAddress;

interface

function CopyOf(pSize: Integer): string;
function Lost(pSize: Integer): PChar;

implementation

function CopyOf(pSize: Integer): string;
var
  Buffer: string;
begin
  SetLength(Buffer, pSize);
  Result := PChar(Buffer);
end;

function Lost(pSize: Integer): PChar;
var
  Buffer: string;
begin
  SetLength(Buffer, pSize);
  Result := PChar(Buffer); // HIT
end;

end.
