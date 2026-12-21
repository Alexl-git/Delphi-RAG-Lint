unit Ei2Shapes;

interface

uses
  Ei2Geo;

type
  TShapeKind = (skRound, skSquare);

  /// <summary>A circle.</summary>
  TCircle = class(TInterfacedObject)
  private
    FSize: Integer;
    function GetSize: Integer;
    procedure SetSize(pValue: Integer);
    procedure Hidden;
  public
    function Area: Double;
    function Name: string;
    function Origin: TPoint2;
    function Kind: TShapeKind;
    procedure Scale(pBy: Double);
    function Radius: Integer;
    class function Make: TCircle;
    property Size: Integer read GetSize write SetSize;
  end;

  /// <summary>A square.</summary>
  TSquare = class(TInterfacedObject)
  private
    FSize: Integer;
    function GetSize: Integer;
    procedure SetSize(pValue: Integer);
    procedure Hidden;
  public
    function Area: Double;
    function  Name: string;
    function Origin: TPoint2;
    function Kind: TShapeKind;
    procedure Scale(pBy: Integer);
    class function Make: TSquare;
    property Size: Integer read GetSize write SetSize;
  end;

  /// <summary>Nothing in common with the others.</summary>
  TLonely = class(TInterfacedObject)
  public
    procedure Alone;
  end;

  /// <summary>Generic: refused.</summary>
  TBox<T> = class(TInterfacedObject)
  public
    function Area: Double;
  end;

implementation

function TCircle.GetSize: Integer;
begin
  Result:= FSize;
end;

procedure TCircle.SetSize(pValue: Integer);
begin
  FSize:= pValue;
end;

procedure TCircle.Hidden;
begin
end;

function TCircle.Area: Double;
begin
  Result:= 3 * FSize * FSize;
end;

function TCircle.Name: string;
begin
  Result:= 'circle';
end;

function TCircle.Origin: TPoint2;
begin
  Result:= Pt(FSize, 0);
end;

function TCircle.Kind: TShapeKind;
begin
  Result:= skRound;
end;

procedure TCircle.Scale(pBy: Double);
begin
  FSize:= Round(FSize * pBy);
end;

function TCircle.Radius: Integer;
begin
  Result:= FSize;
end;

class function TCircle.Make: TCircle;
begin
  Result:= TCircle.Create;
end;

function TSquare.GetSize: Integer;
begin
  Result:= FSize;
end;

procedure TSquare.SetSize(pValue: Integer);
begin
  FSize:= pValue;
end;

procedure TSquare.Hidden;
begin
end;

function TSquare.Area: Double;
begin
  Result:= FSize * FSize;
end;

function TSquare.Name: string;
begin
  Result:= 'square';
end;

function TSquare.Origin: TPoint2;
begin
  Result:= Pt(0, FSize);
end;

function TSquare.Kind: TShapeKind;
begin
  Result:= skSquare;
end;

procedure TSquare.Scale(pBy: Integer);
begin
  FSize:= FSize * pBy;
end;

class function TSquare.Make: TSquare;
begin
  Result:= TSquare.Create;
end;

procedure TLonely.Alone;
begin
end;

function TBox<T>.Area: Double;
begin
  Result:= 0;
end;

end.
