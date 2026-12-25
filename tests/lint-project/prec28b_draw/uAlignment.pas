unit uAlignment;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.SysUtils;

function IsAligned(P: Pointer): Boolean;
function Next(P: Pointer): Pointer;

implementation

function IsAligned(P: Pointer): Boolean;
begin
  Result := Cardinal(P) mod 16 = 0;
end;

function Next(P: Pointer): Pointer;
begin
  Result := Pointer(NativeUInt(Cardinal(P)) + 1);  // HIT
end;

end.
