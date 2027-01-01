unit uGlobalsMany;

{ unused-global: five routines that nothing calls are one finding, which names them all. }

interface

function Doubled(pValue: Integer): Integer;

implementation

const
  { codes one after the other, one of them used }
  RUN_SET = 1;
  RUN_CLEAR = 2;
  RUN_BEGIN = 3;
  { no such list: the values do not follow }
  GAP_SMALL = 5;
  GAP_LARGE = 40; // HIT unused-global

function Halved(pValue: Integer): Integer; // HIT unused-global
begin
  Result := pValue div 2;
end;

function Tripled(pValue: Integer): Integer;
begin
  Result := pValue * 3;
end;

function Squared(pValue: Integer): Integer;
begin
  Result := pValue * pValue;
end;

function Negated(pValue: Integer): Integer;
begin
  Result := -pValue;
end;

function Followed(pValue: Integer): Integer;
begin
  Result := pValue + 1;
end;

function Doubled(pValue: Integer): Integer;
begin
  Result := pValue * RUN_CLEAR * GAP_SMALL;
end;

end.
