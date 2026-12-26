unit uVirtCtor;

{ virtual-method-in-constructor: a sibling constructor and a stored method are no early dispatch (PREC28-B). }

interface

type
  TNotify = procedure(ASender: TObject) of object;
  TPicture = class
  public
    OnProgress: TNotify;
    Kind: Integer;
  end;
  TShape = class
  private
    FPicture: TPicture;
  public
    constructor Create; overload; virtual;
    constructor Create(AKind: Integer); overload; virtual;
    procedure Progress(ASender: TObject); virtual;
    procedure Load; virtual;
    function DefaultKind: Integer; virtual;
  end;

implementation

constructor TShape.Create;
begin
  Create(1);
end;

constructor TShape.Create(AKind: Integer);
begin
  inherited Create;
  FPicture:= TPicture.Create;
  FPicture.OnProgress:= Progress;
  FPicture.OnProgress:= Self.Progress;
  FPicture.Kind:= DefaultKind; // HIT
  Load; // HIT
end;

procedure TShape.Progress(ASender: TObject);
begin
end;

procedure TShape.Load;
begin
end;

function TShape.DefaultKind: Integer;
begin
  Result:= 0;
end;

end.