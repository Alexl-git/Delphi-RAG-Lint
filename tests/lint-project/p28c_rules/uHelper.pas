unit uHelper;

interface

type
  TShape = class abstract
  public
    procedure Draw; virtual; abstract;
  end;

  TShapeHelper = class helper for TShape
  public
    procedure DrawTwice;
  end;

  TCircle = class(TShape) // HIT
  public
    procedure Fill;
  end;

implementation

procedure TShapeHelper.DrawTwice;
begin
  Draw;
  Draw;
end;

procedure TCircle.Fill;
begin
  Draw;
end;

end.
