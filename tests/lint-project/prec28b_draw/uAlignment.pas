unit uAlignment;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.SysUtils;

function IsAligned(P: Pointer): Boolean;
function Next(P: Pointer): Pointer;
function CountOf(P: Pointer): Integer;

implementation

function IsAligned(P: Pointer): Boolean;
begin
  Result := Cardinal(P) mod 16 = 0;
end;

function Next(P: Pointer): Pointer;
begin
  Result := Pointer(NativeUInt(Cardinal(P)) + 1);  // HIT
end;

function CountOf(P: Pointer): Integer;
begin
  if not Assigned(P) then Exit(Integer(P));
  if Assigned(P) then Exit(Integer(P));  // HIT
  Result := 0;
end;

end.
