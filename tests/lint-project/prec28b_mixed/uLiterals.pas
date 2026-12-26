unit uLiterals;

{ unreadable-literal: the number of a named const that is spelled as in a C header is a code (PREC28-B). }

interface

const
  isc_no_meta_update = 335544351;
  FILE_LIMIT = 2147483647; // HIT
  LONG_MASK: Int64 = 123456789; // HIT
  MAX_ROWS = 2000000; // HIT

function Scale(AValue: Int64): Int64;

implementation

function Scale(AValue: Int64): Int64;
begin
  Result:= AValue * 86400123; // HIT
end;

end.