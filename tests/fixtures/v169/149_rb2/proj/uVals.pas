unit uVals;

interface

type
  TCmd = (cmdLoad, cmdSave);
  TBox = class
  public
    const Limit = 10;
    class var Count: Integer;
    class function Make: Integer; static;
  end;
  TRec = record
    const R_MAX = 3;
  end;

const
  MAX_N = 5;

implementation

class function TBox.Make: Integer;
begin
  Result := Limit;
end;

end.
