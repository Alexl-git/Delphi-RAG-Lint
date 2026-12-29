unit uCont;
interface
uses uBox;
type
  TCont = class
    function Give: TPlain;
    function Box: TBox<Integer>;
  end;
var
  Cont: TCont;
implementation
function TCont.Give: TPlain;
begin
  Result := nil;
end;
function TCont.Box: TBox<Integer>;
begin
end;
end.
