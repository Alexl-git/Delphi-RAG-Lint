unit uFast;

{ asm-without-win64-variant: the project names its platform symbol itself. }

interface

{$I core.inc}

function AddFast(A, B: Integer): Integer;
function AddPlain(A, B: Integer): Integer;

implementation

{$IFDEF CORE_X86}
function AddFast(A, B: Integer): Integer;
asm // OK asm-without-win64-variant
  add eax, edx
end;
{$ENDIF}

{$IFDEF CORE_X64}
function AddFast(A, B: Integer): Integer;
begin
  Result:= A + B;
end;
{$ENDIF}

function AddPlain(A, B: Integer): Integer;
begin
  Result:= A + B;
end;

end.