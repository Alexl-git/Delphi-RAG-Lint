unit PublicWritableFieldFp24;

interface

type
  TPlain = class
  public
    FCount: Integer;  // dl:ok public-field -- REVIEWED test: exposed on purpose
    FOther: Integer;
  end;

implementation

end.
