unit DivZeroNeg;

{ v165 S2b negative controls for division-by-zero-flow: near misses that must
  stay silent -- a guarded divisor, a divisor reassigned before use on every
  path, loops that always redefine the divisor, a call that may write it, and
  divisors no literal 0 reaches. }

interface

function GuardedIf(const ATotal: Double; AFlag: Boolean): Double;
function GuardedExit(const ATotal: Double; AFlag: Boolean): Double;
function GuardedAnd(const ATotal: Double; AFlag: Boolean): Boolean;
function ReassignedBeforeUse(AValue: Integer): Integer;
function ReassignedAllPaths(AValue: Integer; AFlag: Boolean): Integer;
function LoopAlwaysRuns(AValue: Integer): Integer;
function WhileGuard(AValue: Integer): Integer;
function IncKills(AValue: Integer): Integer;
function OutArgKills(AValue: Integer): Integer;
function ParamDivisor(AValue, ADiv: Integer): Integer;
function NonZeroLiteral(AValue: Integer): Integer;
function OtherVarZero(AValue: Integer): Integer;

implementation

function NextValue: Integer;
begin
  Result:= 7;
end;

procedure GetValue(out AValue: Integer);
begin
  AValue:= 3;
end;

function GuardedIf(const ATotal: Double; AFlag: Boolean): Double;
var
  LCount: Integer;
begin
  LCount:= 0;
  if AFlag then LCount:= 5;
  if LCount > 0 then
    Result:= ATotal / LCount
  else
    Result:= 0.0;
end;

function GuardedExit(const ATotal: Double; AFlag: Boolean): Double;
var
  LCount: Integer;
begin
  LCount:= 0;
  if AFlag then LCount:= 5;
  if LCount = 0 then Exit(0.0);
  Result:= ATotal / LCount;
end;

function GuardedAnd(const ATotal: Double; AFlag: Boolean): Boolean;
var
  LCount: Integer;
begin
  LCount:= 0;
  if AFlag then LCount:= 5;
  Result:= AFlag and (LCount <> 0) and (ATotal / LCount > 1.0);
end;

function ReassignedBeforeUse(AValue: Integer): Integer;
var
  LDiv: Integer;
begin
  LDiv:= 0;
  LDiv:= NextValue;
  Result:= AValue div LDiv;
end;

function ReassignedAllPaths(AValue: Integer; AFlag: Boolean): Integer;
var
  LDiv: Integer;
begin
  LDiv:= 0;
  if AFlag then
    LDiv:= 2
  else
    LDiv:= 3;
  Result:= AValue div LDiv;
end;

function LoopAlwaysRuns(AValue: Integer): Integer;
var
  LDiv, I: Integer;
begin
  LDiv:= 0;
  for I:= 1 to 3 do
    LDiv:= LDiv + I;
  Result:= AValue div LDiv;
end;

function WhileGuard(AValue: Integer): Integer;
var
  LDiv: Integer;
begin
  LDiv:= 0;
  while LDiv = 0 do
    LDiv:= NextValue;
  Result:= AValue div LDiv;
end;

function IncKills(AValue: Integer): Integer;
var
  LDiv: Integer;
begin
  LDiv:= 0;
  Inc(LDiv);
  Result:= AValue div LDiv;
end;

function OutArgKills(AValue: Integer): Integer;
var
  LDiv: Integer;
begin
  LDiv:= 0;
  GetValue(LDiv);
  Result:= AValue div LDiv;
end;

function ParamDivisor(AValue, ADiv: Integer): Integer;
begin
  Result:= AValue div ADiv;
end;

function NonZeroLiteral(AValue: Integer): Integer;
var
  LDiv: Integer;
begin
  LDiv:= 10;
  Result:= AValue div LDiv;
end;

function OtherVarZero(AValue: Integer): Integer;
var
  LA, LB: Integer;
begin
  LA:= 0;
  LB:= 5;
  Result:= (AValue + LA) div LB;
end;

end.
