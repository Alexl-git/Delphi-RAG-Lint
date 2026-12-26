unit uAsmLabel;

{ unused-label: a jump of an asm block uses the label (PREC28-B). }

interface

procedure Skip;

implementation

procedure Skip;
label LDone, LNobody; // HIT
asm
  test eax, eax
  jz LDone
  inc eax
LNobody:
  inc eax
LDone:
end;

end.
