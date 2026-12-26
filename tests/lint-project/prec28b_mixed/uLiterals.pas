unit uLiterals;

{ unreadable-literal: the number of a named const that is no round number is a code (PREC28-B). }

interface

const
  ERR_NO_META_UPDATE = 335544351;
  MAX_ROWS = 2000000; // HIT

function Scale(AValue: Int64): Int64;

implementation

function Scale(AValue: Int64): Int64;
begin
  Result:= AValue * 86400123; // HIT
end;

end.