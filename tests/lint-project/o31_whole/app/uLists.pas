unit uLists;

interface

uses
  Classes;

type
  THolder = class
  private
    FNames: TList;
    FOther: TList;
  public
    function First: TComponent;
    function Last: TComponent;
    function Only: TComponent;
  end;

implementation

function THolder.First: TComponent;
begin
  Result := TComponent(FNames[0]); // HIT legacy-tlist :2 casts of this list stand in the unit
end;

function THolder.Last: TComponent;
begin
  Result := TComponent(FNames[1]); // OK legacy-tlist
end;

function THolder.Only: TComponent;
begin
  Result := TComponent(FOther[0]); // HIT legacy-tlist
end;

end.