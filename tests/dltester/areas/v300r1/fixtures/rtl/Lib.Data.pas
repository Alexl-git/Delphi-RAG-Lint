unit Lib.Data;
interface
type
  TLibKind = (lkFirst, lkSecond);
  TLibField = class
  private
    FName: string;
    FValue: Integer;
  public
    property FieldName: string read FName write FName;
    property AsInteger: Integer read FValue write FValue;
  end;
  TLibIntField = class(TLibField)
  end;
  TLibGauge = class
  private
    FValue: Integer;
  public
    property Value: Integer read FValue write FValue;
  end;
  TLibBag = class
  private
    FCount: Integer;
  public
    constructor Create;
  end;
const
  Blank = 0;
implementation
constructor TLibBag.Create;
begin
  FCount:= FCount + 1;
end;
end.
