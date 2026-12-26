unit LibBoxes;

interface

uses
  System.Classes;

type
  TBox = class(TComponent)
  private
    FEdge: Integer;
  published
    property Edge: Integer read FEdge write FEdge;
  end;

implementation

end.
