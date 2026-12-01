unit RcLibUse;

// FIX = removed; REFUSE <kind> = named refusal. Needs the library index lib.sqlite (the guard builds it).
// TLibCls and TLibTwin come from the library, never from this project.

interface

uses
  LibTypes, LibOther;

procedure RunLib;
procedure VarArg(var pA: TLibCls);

implementation

function OwnArg(pValue: Integer): string;
begin
  Result:= '';
end;

function Own: string;
begin
  Result:= '';
end;

// v162 CASTLIB: OperatorList.pas:380's shape, a var parameter of the very library type behind an `is` guard.
procedure VarArg(var pA: TLibCls);
begin
  if pA is TLibCls then TLibCls(pA).ReadOnly:= True; // FIX
end;

procedure RunLib;
var
  LC: TLibCls;
  LT: TLibTwin;
  S: string;
  N: Integer;
  P: PChar;
  U: UInt64;
  LE: TLibEnum;
  LA: TLibAlias;
  LP: TLibProc;
  B8: Byte;
begin
  LC:= TLibCls(LC); // FIX
  LT:= TLibTwin(LT); // REFUSE type-not-indexed
  S:= string(Own); // FIX
  S:= string(OwnArg(N)); // FIX
  S:= string(N); // NONE
  N:= Integer(N); // FIX
  P:= PChar(P); // FIX
  U:= UInt64(U); // FIX
  LE:= TLibEnum(LE); // FIX
  LA:= TLibAlias(LA); // FIX
  LP:= TLibProc(LP); // REFUSE procedural-type
  B8:= Byte(B8); // REFUSE type-not-indexed
end;

end.