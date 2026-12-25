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
    function GetArea: Integer;
  public
    constructor Create(Edge: Integer);
    procedure Work;
    procedure Harmless;
    property Area: Integer read GetArea;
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
begin
  Other := Edge;
  Writeln(Other);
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
