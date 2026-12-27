unit uSees;

interface

uses
  uImported;

type
  TKept = array[0..7] of Pointer;

procedure ClearKept(var AKept: TKept);

implementation

procedure ClearKept(var AKept: TKept);
begin
  FillChar(AKept, SizeOf(AKept), 0); // HIT managed-type-raw-memory
end;

end.