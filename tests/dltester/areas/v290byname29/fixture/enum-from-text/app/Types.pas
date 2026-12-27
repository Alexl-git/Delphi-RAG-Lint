unit Types;

interface

type
  TMode = (moOff, moOn);
  TModeHelper = record helper for TMode
    class function FromNumber(ANumber: Integer): TMode; static;
  end;

implementation

class function TModeHelper.FromNumber(ANumber: Integer): TMode;
begin
  Result:= TMode(ANumber);
end;

end.
