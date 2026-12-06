unit uEnumCast;

{ 1.67 EXT168-PIN (PARSE2 REQ-1): an enum hard cast is a cast, not an unbound call. The enum-cast
  stream binds refs.symbol_id of the 'call' ref TMyEnum to the type, with no call_edges row; the
  purity stage must not score it 'calls TMyEnum (unbound)'. CallsReal is the control: a real call. }

interface

type
  TMyEnum = (meA, meB, meC);

function ToEnum(I: Integer): TMyEnum;
function CallsReal(I: Integer): TMyEnum;

implementation

function ToEnum(I: Integer): TMyEnum;
begin
  Result := TMyEnum(I);
end;

function CallsReal(I: Integer): TMyEnum;
begin
  Result := ToEnum(I + 1);
end;

end.