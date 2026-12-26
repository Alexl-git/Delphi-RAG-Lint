unit NMain;

{ The result is not set after a call that never returns: no finding. dcc64 warns (W1035) in AfterPlain too, it reads
  no body; AfterVirtual and AfterNote may return. }

interface

uses
  NLib;

function AfterDirective(AValue: Integer; ABoom: EBoom): Integer;
function AfterPlain(AValue: Integer): Integer;
function AfterVirtual(AValue: Integer; ABoom: EBoom): Integer;
function AfterNote(AValue: Integer): Integer;

implementation

function AfterDirective(AValue: Integer; ABoom: EBoom): Integer;
begin
  if AValue > 0 then Result:= AValue
  else EBoom.RaiseOuter(ABoom);
end;

function AfterPlain(AValue: Integer): Integer;
begin
  if AValue > 0 then Result:= AValue
  else EBoom.FailPlain;
end;

function AfterVirtual(AValue: Integer; ABoom: EBoom): Integer;
begin
  if AValue > 0 then Result:= AValue
  else ABoom.FailVirtual;
end;

function AfterNote(AValue: Integer): Integer;
begin
  if AValue > 0 then Result:= AValue
  else EBoom.Note;
end;

end.
