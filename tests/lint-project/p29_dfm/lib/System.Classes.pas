unit System.Classes;

interface

type
  TPersistent = class
  end;

  TComponent = class(TPersistent)
  private
    FTag: Integer;
  published
    property Tag: Integer read FTag write FTag;
  end;

implementation

end.
