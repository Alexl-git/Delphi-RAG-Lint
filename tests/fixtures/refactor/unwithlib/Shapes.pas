unit Shapes;

interface

uses
  System.SysUtils;

type
  TShapeKind = (skCircle, skSquare, skTriangle);

  TFigure = class(TInterfacedObject)
  public
    function Area: Double; virtual; abstract;
    function Perimeter: Double; virtual; abstract;
    function Caption: string;
  end;

  TDisc = class(TFigure)
  private
    FRadius: Double;
  public
    Name: string;
    constructor Create(pRadius: Double);
    function Area: Double; override;
    function Perimeter: Double; override;
    function Describe: string;
  end;

  TTile = class(TFigure)
  private
    FSide: Double;
  public
    Name: string;
    constructor Create(pSide: Double);
    function Area: Double; override;
    function Perimeter: Double; override;
    function Describe: string;
  end;

function FormatArea(pValue: Double; pDigits: Integer): string;
function KindName(pKind: TShapeKind): string;
function UnusedHelper: Integer;

implementation

function TFigure.Caption: string;
begin
  Result:= 'figure';
end;

constructor TDisc.Create(pRadius: Double);
begin
  inherited Create;
  FRadius:= pRadius;
end;

function TDisc.Area: Double;
begin
  Result:= 3.14159 * FRadius * FRadius;
end;

function TDisc.Perimeter: Double;
begin
  Result:= 2 * 3.14159 * FRadius;
end;

function TDisc.Describe: string;
begin
  Result:= Name + ': ' + FormatArea(Area, 2);
end;

constructor TTile.Create(pSide: Double);
begin
  inherited Create;
  FSide:= pSide;
end;

function TTile.Area: Double;
begin
  Result:= FSide * FSide;
end;

function TTile.Perimeter: Double;
begin
  Result:= 4 * FSide;
end;

function TTile.Describe: string;
begin
  Result:= Name + ': ' + FormatArea(Area, 2);
end;

function FormatArea(pValue: Double; pDigits: Integer): string;
begin
  Result:= FloatToStrF(pValue, ffFixed, 18, pDigits);
end;

function KindName(pKind: TShapeKind): string;
begin
  case pKind of
    skCircle: Result:= 'circle';
    skSquare: Result:= 'square';
  else
    Result:= 'triangle';
  end;
end;

function UnusedHelper: Integer;
begin
  Result:= 42;
end;

end.
