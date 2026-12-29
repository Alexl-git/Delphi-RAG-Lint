unit uBox;
interface
type
  TBox = record
  public
    class function Null: Integer; static;
  end;
  TBox<T> = record
  private
    fValue: T;
    function GetHasValue: Boolean;
  public
    function GetValueOrDefault(const ADefault: T): T;
    property HasValue: Boolean read GetHasValue;
    property Value: T read fValue;
  end;
  TPlain = class
    function Go: Boolean;
  end;
implementation
class function TBox.Null: Integer;
begin
  Result := 0;
end;
function TBox<T>.GetHasValue: Boolean;
begin
  Result := True;
end;
function TBox<T>.GetValueOrDefault(const ADefault: T): T;
begin
  Result := ADefault;
end;
function TPlain.Go: Boolean;
begin
  Result := True;
end;
end.
