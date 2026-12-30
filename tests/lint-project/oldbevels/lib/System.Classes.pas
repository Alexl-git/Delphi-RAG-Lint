unit System.Classes;

interface

type
  TPersistent = class(TObject)
  end;

  TComponent = class(TPersistent)
  public
    constructor Create(AOwner: TComponent); virtual;
  end;

implementation

constructor TComponent.Create(AOwner: TComponent);
begin
end;

end.
