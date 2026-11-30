unit V161FpOrm3bTrivialAccessorIntf;

interface

type
  IHasName = interface
    ['{6B1E3C59-6A0B-4C7E-9F3A-1D2B3C4D5E61}']
    function GetName: string;
    procedure SetName(const pValue: string);
    property Name: string read GetName write SetName;
  end;

  TNamed = class(TInterfacedObject, IHasName)
  private
    FName: string;
    FCity: string;
    function GetName: string;
    procedure SetName(const pValue: string);
    function GetCity: string;
  public
    property Name: string read GetName write SetName;
    property City: string read GetCity;
  end;

  TElsewhere = class(TInterfacedObject, IDeclaredInAnotherUnit)
  private
    FCode: Integer;
    function GetCode: Integer;
  public
    property Code: Integer read GetCode;
  end;

  TPlain = class(TObject)
  private
    FSize: Integer;
    function GetSize: Integer;
  public
    property Size: Integer read GetSize;
  end;

implementation

function TNamed.GetName: string;
begin
  Result:= FName;
end;

procedure TNamed.SetName(const pValue: string);
begin
  FName:= pValue;
end;

function TNamed.GetCity: string;
begin
  Result:= FCity;
end;

function TElsewhere.GetCode: Integer;
begin
  Result:= FCode;
end;

function TPlain.GetSize: Integer;
begin
  Result:= FSize;
end;

end.