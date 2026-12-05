unit ancestor;

{ method-could-be-static POSITIVE CONTROL (v167 AUTOFIX-FIX): no attribute on the
  method or the class (comment lines above both), one class ancestor -- the fix
  still applies. }

interface

type
  // a plain helper class
  TCalc = class(TObject)
  public
    // doubles a value
    class function Twice(N: Integer): Integer; static;
  end;

implementation

class function TCalc.Twice(N: Integer): Integer;
begin
  Result := N * 2;
end;

end.
