unit uMade;

{ 2.18, unsafe-typecast-without-is: the object comes from a function whose result type says what it is. }

interface

type
  TPart = class
    Id: Integer;
  end;

  TWheel = class(TPart)
    Width: Integer;
  end;

  TStock = class
    function NewWheel: TWheel;
    function NewPart: TPart;
  end;

function Width(APart: TPart; AStock: TStock): Integer;
function WidthOfAny(APart: TPart; AStock: TStock): Integer;
function Sometimes(APart: TPart; AStock: TStock): Integer;

implementation

function TStock.NewWheel: TWheel;
begin
  Result:= TWheel.Create;
end;

function TStock.NewPart: TPart;
begin
  Result:= TWheel.Create;
end;

function Width(APart: TPart; AStock: TStock): Integer;
var
  Part: TPart;
begin
  Part:= APart;
  if not (Part is TWheel) then
  begin
    Part:= AStock.NewWheel;
    Exit(TWheel(Part).Width);
  end;
  Result:= TWheel(Part).Width;
end;

function WidthOfAny(APart: TPart; AStock: TStock): Integer;
begin
  APart:= AStock.NewPart;
  Result:= TWheel(APart).Width; // HIT unsafe-typecast-without-is
end;

function Sometimes(APart: TPart; AStock: TStock): Integer;
begin
  if APart.Id > 1 then APart:= AStock.NewWheel;
  Result:= TWheel(APart).Width; // HIT unsafe-typecast-without-is
end;

end.