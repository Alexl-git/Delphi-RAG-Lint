unit uTwoProcessors;

interface

function AddBoth(A, B: Integer): Integer;
function AddOld(A, B: Integer): Integer;

implementation

function AddBoth(A, B: Integer): Integer;
asm
  {$IFDEF TARGET_X86}
  add eax, edx
  {$ELSE}
  lea eax, [ecx + edx]
  {$ENDIF}
end;

function AddOld(A, B: Integer): Integer;
asm // HIT
  add eax, edx
end;

end.