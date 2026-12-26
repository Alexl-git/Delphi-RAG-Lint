unit uFirstInTry;

{ used-before-assignment: the first statements of a try part that only store a literal cannot raise (PREC28-B). }

interface

function CountDown(AValue: Integer): Integer;
function Closing(AValue: Integer): Integer;
function LaterStore(AValue: Integer): Integer;

implementation

uses
  System.SysUtils;

function Take(AValue: Integer): Integer;
begin
  if AValue > 9 then
    raise EArgumentException.Create('too much');
  Result := AValue + 1;
end;

function CountDown(AValue: Integer): Integer;
var
  I: Integer;
begin
  try
    I := 0;
    while I < AValue do
      I := I + Take(I);
    Result := I;
  except
    on E: EArgumentException do
      Result := -I;
  end;
end;

function Closing(AValue: Integer): Integer;
var
  Step, Total: Integer;
begin
  Result := 0;
  try
    Step := 1;
    Total := 0;
    Result := Take(AValue);
    Total := Result;
  finally
    Writeln(Step + Total);
  end;
end;

function LaterStore(AValue: Integer): Integer;
var
  I: Integer;
begin
  try
    Result := Take(AValue);
    I := 0;
    Result := Result + Take(I);
  except
    on E: EArgumentException do
      Result := -I; // HIT
  end;
end;

end.
