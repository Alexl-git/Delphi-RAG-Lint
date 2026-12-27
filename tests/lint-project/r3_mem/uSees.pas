unit uSees;

interface

uses
  uImported;

type
  TKept = array[0..7] of Pointer;

procedure ClearKept(var AKept: TKept);

implementation

// OK managed-type-raw-memory @Loader.dpr:22
// HIT managed-type-raw-memory @Loader.dpr:23

procedure ClearKept(var AKept: TKept);
begin
  FillChar(AKept, SizeOf(AKept), 0); // HIT managed-type-raw-memory
end;

end.