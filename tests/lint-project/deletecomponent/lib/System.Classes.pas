unit System.Classes;

interface

type
  TPersistent = class(TObject)
  end;

  TComponent = class(TPersistent)
  public
    function FindComponent(const AName: string): TComponent;
  end;

  TDataModule = class(TComponent)
  end;

implementation

end.
