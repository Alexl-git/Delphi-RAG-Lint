unit uParams;

{ unused-parameter: a parameter that only an asm block uses, a parameter called Dummy (PREC28-B). }

interface

function Low7(AValue: Integer): Integer;
function Half(AValue: Integer; ADummyForCpp: Boolean = False): Integer;
function Twice(AValue, AFactor: Integer): Integer;

implementation

function Low7(AValue: Integer): Integer;
begin
  asm
    MOV EAX, AValue
    AND EAX, 127
    MOV Result, EAX
  end;
end;

function Half(AValue: Integer; ADummyForCpp: Boolean = False): Integer;
begin
  Result := AValue div 2;
end;

function Twice(AValue, AFactor: Integer): Integer; // HIT
begin
  Result := AValue * 2;
end;

end.
