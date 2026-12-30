unit uSlow;

{ the control: nothing in this unit knows another platform. }

interface

function SubFast(A, B: Integer): Integer;

implementation

function SubFast(A, B: Integer): Integer;
asm // HIT asm-without-win64-variant
  sub eax, edx
end;

end.