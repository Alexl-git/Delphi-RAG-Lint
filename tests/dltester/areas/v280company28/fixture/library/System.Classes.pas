unit System.Classes;

interface

type
  TComponent = class(TObject)
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;

  TWinControl = class(TComponent)
  private
    FHandle: Cardinal;
  public
    property Handle: Cardinal read FHandle write FHandle;
  end;

  TFont = class(TObject)
  private
    FName: string;
    FHandle: Cardinal;
  public
    property Name: string read FName write FName;
    property Handle: Cardinal read FHandle write FHandle;
  end;

implementation

end.
