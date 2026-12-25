unit uAbstractUse;

interface

type
  TCustomShape = class
  public
    procedure Draw; virtual; abstract;
  end;

  TSquare = class(TCustomShape) // HIT
  public
    procedure Move;
  end;

  TPolygonBase = class(TCustomShape)
  public
    procedure Move;
  end;

  TShapeAccess = class(TCustomShape);

  TOpenShape = class(TCustomShape)
  public
    procedure Scale; virtual; abstract;
  end;

implementation

procedure TSquare.Move;
begin
  Writeln(ClassName);
end;

procedure TPolygonBase.Move;
begin
  Writeln(ClassName);
end;

end.
