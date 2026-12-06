unit OvLoc;

interface

type
  TStrm = class
  public
    function Read(var Buf; Count: Integer): Integer; overload;
    function Read(const Buf: array of Byte; Off, Count: Integer): Integer; overload;
    function Peek(Count: Integer): Integer;
  end;

implementation

function TStrm.Read(var Buf; Count: Integer): Integer;
type
  TWordBytes = packed record
    case Integer of
      0: (W: Word);
      1: (B: array[0..1] of Byte);
  end;
var
  t: TWordBytes;
begin
  t.W := Count;
  Result := t.B[0];
end;

function TStrm.Read(const Buf: array of Byte; Off, Count: Integer): Integer;
type
  TWordBytes = packed record
    case Integer of
      0: (W: Word);
      1: (B: array[0..1] of Byte);
  end;
var
  t: TWordBytes;
begin
  t.W := Off;
  Result := t.B[1];
end;

function TStrm.Peek(Count: Integer): Integer;
type
  TPair = packed record
    Lo: Byte;
    Hi: Byte;
  end;
var
  p: TPair;
begin
  p.Lo := Count;
  Result := p.Hi;
end;

end.
