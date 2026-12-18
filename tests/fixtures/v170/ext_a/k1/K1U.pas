unit K1U;

interface

type
  TCb = procedure(pN: Integer);

  TShape = class
  public
    constructor Create; virtual;
  end;

  TSquare = class(TShape)
  public
    constructor Create; override;
  end;

  TShapeClass = class of TShape;

  TTaker = class
  public
    procedure Take(const pTag: string; pCb: TCb);
    function Make(const pTag: string; pCls: TShapeClass): TShape;
  end;

procedure Handler(pN: Integer);
procedure Go;

implementation

constructor TShape.Create;
begin
end;

constructor TSquare.Create;
begin
end;

procedure Handler(pN: Integer);
begin
end;

procedure TTaker.Take(const pTag: string; pCb: TCb);
begin
  pCb(1);
end;

function TTaker.Make(const pTag: string; pCls: TShapeClass): TShape;
begin
  Result := pCls.Create;
end;

procedure Go;
var
  T: TTaker;
begin
  T := TTaker.Create;
  T.Take('a', Handler);
  T.Make('b', TSquare);
end;

end.
