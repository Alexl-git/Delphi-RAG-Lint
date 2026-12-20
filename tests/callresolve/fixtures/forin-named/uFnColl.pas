unit uFnColl;
{ DLTester DLT.CR.ForinNamedIterable: the iterable is literally named Current -- the name of the
  member the compiler reads on the enumerator. The loop's three implied refs are spanned on
  that iterable, so the text at their column IS the word Current. }
interface
type
  TFnEnum = class
    function MoveNext: Boolean;
    function GetCurrent: Integer;
    property Current: Integer read GetCurrent;
  end;
  TFnColl = class
    function GetEnumerator: TFnEnum;
  end;
  TFnHost = class
    Current: TFnColl;
    procedure Walk;
  end;
procedure RunColl;
implementation
function TFnEnum.MoveNext: Boolean; begin Result := False; end;
function TFnEnum.GetCurrent: Integer; begin Result := 0; end;
function TFnColl.GetEnumerator: TFnEnum; begin Result := nil; end;
procedure TFnHost.Walk;
var I: Integer; E: TFnEnum;
begin
  for I in Current do
    if I > 0 then Exit;
  E := Current.GetEnumerator;
  if E.MoveNext then I := E.Current;
end;
procedure RunColl;
begin
  TFnHost.Create.Walk;
end;
end.
