unit uGlobalsLost;

{ unused-global: the object file is not there, so nobody knows what it calls; a constant with a value is no name for the linker. The types are a
  header kept whole: one finding. }

interface

type
  TLostWord = Word; // HIT unused-global
  TLostByte = Byte;
  TLostChar = Char;
  TLostReal = Double;
  TLostFlag = Boolean;

implementation

{$LINK 'gone.obj'}

const
  LostLimit = 3; // HIT unused-global

procedure lost_free(pBlock: Pointer); cdecl;
begin
  FreeMem(pBlock);
end;

end.
