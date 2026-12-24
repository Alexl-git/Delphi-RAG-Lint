unit PublicWritableFieldFp24;

interface

type
  TPlain = class
  public
    FCount: Integer;  // dl:ok public-field -- REVIEWED test: exposed on purpose
    FOther: Integer; procedure Touch;  // FPFIX25-9: a method keeps the class out of the data-holder exemption
  end;

implementation

end.
