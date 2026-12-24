unit PublicField;

interface

type
  TFoo = class
  private
    FName: string;
  public
    Count: Integer;
    procedure Touch;
  end;

  TDto = class
  public
    Value: Integer;
  end;

implementation

end.
