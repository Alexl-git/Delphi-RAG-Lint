unit MissingConstParamIntf;

interface

type
  IShape = interface
    function Rename(AName: string): Integer;
  end;

  IColoured = interface(IShape)
    function Paint(AColour: string): Integer;
  end;

  TSquare = class(TInterfacedObject, IShape)
  public
    function Rename(AName: string): Integer;
    function Describe(AText: string): Integer;
  end;

  TBuilder = class(TInterfacedObject, IPipeSessionBuilder)
  public
    function BuildSession(AName: string): Integer;
  end;

  TPainter = class(TInterfacedObject, IColoured)
  public
    function Rename(AName: string): Integer;
    function Paint(AColour: string): Integer;
    function Extra(AText: string): Integer;
  end;

implementation

function TSquare.Rename(AName: string): Integer;
begin
  Result := Length(AName);
end;

function TSquare.Describe(AText: string): Integer;
begin
  Result := Length(AText);
end;

function TBuilder.BuildSession(AName: string): Integer;
begin
  Result := Length(AName);
end;

function TPainter.Rename(AName: string): Integer;
begin
  Result := Length(AName);
end;

function TPainter.Paint(AColour: string): Integer;
begin
  Result := Length(AColour);
end;

function TPainter.Extra(AText: string): Integer;
begin
  Result := Length(AText);
end;

end.