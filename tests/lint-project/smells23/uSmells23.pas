unit uSmells23;

// Fixture for tests\dltester v230smells23. A line marked HIT <rule> must carry that rule; no other line may.

interface

type
  TLintBox = record
    Rule: string;
    Line: Integer;
    Col: Integer;
  end;

  THandFlags = class  // HIT too-many-bool-fields
  private
    FA, FB, FC, FD: Boolean;
    FE, FF, FG, FH: Boolean;
  end;

implementation

function BoolToStr23(const B: Boolean): string;
begin
  if B then Result:= 'TRUE' else Result:= 'FALSE';
end;

procedure Render23(const pText: string; pVerbose, pQuiet: Boolean);  // HIT boolean-flag-parameter
begin
  if pVerbose then Writeln(pText);
end;

procedure Mode23(const pText: string; pCount: Integer; pMode: Boolean);  // HIT boolean-flag-parameter
begin
  if pMode then Writeln(pText);
end;

function DoEncodeDate(Year, Month, Day: Word; var Date: TDateTime): Boolean;
begin
  Date:= Year + Month + Day;
  Result:= True;
end;

function Box23(const pRule: string; pLine, pCol, pEnd: Integer): TLintBox;
begin
  Result:= Default(TLintBox);
  Result.Rule:= pRule;
  Result.Line:= pLine;
  Result.Col:= pCol + pEnd;
end;

function Loose23(const pName: string; pA, pB, pC: Integer): Integer;  // HIT primitive-obsession
begin
  Result:= Length(pName) + pA + pB + pC;
  Writeln(Result);
end;

end.
