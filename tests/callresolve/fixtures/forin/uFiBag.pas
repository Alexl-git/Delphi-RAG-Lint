unit uFiBag;
{ DLTester DLT.CR.ForinEnumeratorRefs: a custom enumerable whose enumerator members are used ONLY by for-in. }
interface
type
  TFiBagEnum = class
  private
    FI: Integer;
  public
    function MoveNext: Boolean;
    function GetCurrent: Integer;
    property Current: Integer read GetCurrent;
  end;
  TFiBag = class
  public
    function GetEnumerator: TFiBagEnum;
  end;
implementation
function TFiBagEnum.MoveNext: Boolean; begin Inc(FI); Result:= FI < 3; end;
function TFiBagEnum.GetCurrent: Integer; begin Result:= FI; end;
function TFiBag.GetEnumerator: TFiBagEnum; begin Result:= TFiBagEnum.Create; end;
end.
