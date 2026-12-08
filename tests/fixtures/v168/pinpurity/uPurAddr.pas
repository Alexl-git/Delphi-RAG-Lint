unit uPurAddr;

{ 1.67 EXT168-PIN (READ168 REQ-1..3): taking a routine's ADDRESS runs nothing. The 'address' call_edges rows
  (GitHub #24) must not pull GlobalBump's / TBox.Bump's global write into the routine that takes the address.
  CallsIt is the control: a real call keeps the effect. }

interface

uses
  uPurLib;

function TakeProc: Integer;
function TakeAddr: Pointer;
function TakeMethod(pB: TBox): Integer;
function CallsIt: Integer;

implementation

function TakeProc: Integer;
var
  P: TProc0;
begin
  P := GlobalBump;
  Result := 0;
end;

function TakeAddr: Pointer;
begin
  Result := @GlobalBump;
end;

function TakeMethod(pB: TBox): Integer;
var
  M: TNotify;
begin
  M := pB.Bump;
  Result := 0;
end;

function CallsIt: Integer;
begin
  GlobalBump;
  Result := 1;
end;

end.