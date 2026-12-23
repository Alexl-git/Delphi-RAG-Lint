unit uFxFcnfApp;

{ field-created-not-freed: TStringList.Create(Application) hands the object to Application as its owner. }

interface

type
  TFxAppOwned = class(TObject)
  private
    FList: TStringList;
  public
    constructor Create;
  end;

implementation

constructor TFxAppOwned.Create;
begin
  FList:= TStringList.Create(Application);
end;

end.
