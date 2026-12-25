unit uHidden;

{ local-shadows-field for properties: a line with the mark HIT is reported, every other line is not. }

interface

type
  THiddenBase = class
  private
    FEdge: Integer;
  public
    property Edge: Integer read FEdge write FEdge;
  end;

  THiddenChild = class(THiddenBase)
  private
    FOwn: Integer;
    class var FShared: Integer;
  private
    function GetArea: Integer;
  public
    constructor Create(Edge: Integer);
    procedure Work;
    procedure Harmless;
    class procedure OfTheClass;
    property Area: Integer read GetArea;
    property Size: Integer read GetArea;
    class property Shared: Integer read FShared;
  end;

implementation

function THiddenChild.GetArea: Integer;
begin
  Result := Edge * Edge;
end;

constructor THiddenChild.Create(Edge: Integer);
begin
  inherited Create;
  Self.Edge := Edge;
end;

procedure THiddenChild.Work;
var
  Edge: Integer; // HIT
begin
  Edge := 3;
  var Area: Integer := Edge; // HIT
  Writeln(Area);
end;

procedure THiddenChild.Harmless;
var
  Other: Integer;
  GetArea: Integer;
begin
  Other := Edge;
  GetArea := Other + FOwn;
  Writeln(GetArea);
end;

class procedure THiddenChild.OfTheClass;
var
  Edge, Area, FOwn: Integer;
  Shared: Integer; // HIT
  FShared: Integer; // HIT
begin
  Edge := 1;
  Area := Edge;
  FOwn := Area;
  Shared := FOwn;
  FShared := Shared;
  Writeln(FShared);
end;

procedure Free1;
var
  Edge: Integer;
begin
  Edge := 1;
  Writeln(Edge);
end;

initialization
  Free1;

end.
