unit basic;

interface

type
  TWithPrivate = class
  private
    FOther: Integer;
  public
    Name: string;
    Size: Integer;
    procedure Touch; virtual; abstract;
  end;

  TNoPrivate = class
  public
    Tag: Integer;
    procedure Touch; virtual; abstract;
  end;

implementation

end.
