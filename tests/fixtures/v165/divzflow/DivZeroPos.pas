unit DivZeroPos;

{ v165 S2b positive controls for division-by-zero-flow: a literal 0 assigned to a
  local reaches the divisor on at least one path. Every reporting line carries
  a FIRE marker; nothing else in this unit may report the rule. }

interface

function AvgOf(const ATotal: Double; AFlag: Boolean): Double;
function SplitDiv(AValue: Integer; AFlag: Boolean): Integer;
function InlineZero(AValue: Integer): Integer;
function LoopZeroTrip(const AValues: array of Integer): Double;
function ModZero(AValue: Integer): Integer;
function ParenDivisor(AValue: Double; AFlag: Boolean): Double;
function OncePerDivisor(AValue: Double; AFlag: Boolean): Double;

implementation

function AvgOf(const ATotal: Double; AFlag: Boolean): Double;
var
  LCount: Integer;
begin
  LCount:= 0;
  if AFlag then LCount:= 5;
  Result:= ATotal / LCount; // FIRE division-by-zero-flow
end;

function SplitDiv(AValue: Integer; AFlag: Boolean): Integer;
var
  LDiv: Integer;
begin
  if AFlag then
    LDiv:= 2
  else
    LDiv:= 0;
  Result:= AValue div LDiv; // FIRE division-by-zero-flow
end;

function InlineZero(AValue: Integer): Integer;
begin
  var LZero:= 0;
  Result:= AValue div LZero; // FIRE division-by-zero-flow
end;

function LoopZeroTrip(const AValues: array of Integer): Double;
var
  LCount, I: Integer;
  LSum: Double;
begin
  LCount:= 0;
  LSum:= 0.0;
  for I:= Low(AValues) to High(AValues) do
  begin
    LSum:= LSum + AValues[I];
    LCount:= LCount + 1;
  end;
  Result:= LSum / LCount; // FIRE division-by-zero-flow
end;

function ModZero(AValue: Integer): Integer;
var
  LM: Integer;
begin
  LM:= 0;
  Result:= AValue mod LM; // FIRE division-by-zero-flow
end;

function ParenDivisor(AValue: Double; AFlag: Boolean): Double;
var
  LScale: Double;
begin
  LScale:= 0.0;
  if AFlag then LScale:= 2.5;
  Result:= AValue / (LScale); // FIRE division-by-zero-flow
end;

{ One zero definition, two divisions: only the FIRST division in source order reports (one root cause). }
function OncePerDivisor(AValue: Double; AFlag: Boolean): Double;
var
  LWidth: Double;
begin
  LWidth:= 0.0;
  if AFlag then LWidth:= 4.0;
  Result:= AValue / LWidth; // FIRE division-by-zero-flow
  Result:= Result + (1.0 / LWidth);
end;

end.
