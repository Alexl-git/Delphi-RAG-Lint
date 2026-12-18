unit LibText;

{ Stands for System.JSON: the test copies this file below an \Embarcadero\ folder, so the engine treats it as library
  source. One field (TLibText.FValue) is shared by every user of the class. }

interface

type
  TLibText = class
  private
    FValue: string;
  public
    constructor Create(const AValue: string);
    function Value: string;
  end;

implementation

constructor TLibText.Create(const AValue: string);
begin
  inherited Create;
  FValue:= AValue;
end;

function TLibText.Value: string;
begin
  Result:= FValue;
end;

end.
