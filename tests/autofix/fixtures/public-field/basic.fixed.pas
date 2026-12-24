unit basic;

interface

type
  TWithPrivate = class
  private
    FName: string;
    FSize: Integer;
    FOther: Integer;
  public
    property Name: string read FName write FName;
    property Size: Integer read FSize write FSize;
    procedure Touch; virtual; abstract;
  end;

  TNoPrivate = class
  private
    FTag: Integer;
  public
    property Tag: Integer read FTag write FTag;
    procedure Touch; virtual; abstract;
  end;

implementation

end.
