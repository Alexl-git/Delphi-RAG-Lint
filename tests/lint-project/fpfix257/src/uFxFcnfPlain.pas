unit uFxFcnfPlain;

{ field-created-not-freed: no owner argument and no Free anywhere (positive control). }

interface

type
  TFxLeaker = class(TObject)
  private
    FList: TStringList;
  public
    constructor Create;
  end;

implementation

constructor TFxLeaker.Create;
begin
  FList:= TStringList.Create;
end;

end.
