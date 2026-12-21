unit uP22Tree;

{ PERF22A fixture: a root class and one descendant. Every method's cheap fact
  group asks about its parent class: ancestors, siblings, descendant classes. }

interface

type
  TP22Root = class
  public
    procedure Run; virtual;
    procedure Stop; virtual;
  end;

  TP22Leaf = class(TP22Root)
  public
    procedure Run; override;
    procedure Stop; override;
  end;

implementation

procedure TP22Root.Run;
begin
end;

procedure TP22Root.Stop;
begin
end;

procedure TP22Leaf.Run;
begin
  inherited Run;
end;

procedure TP22Leaf.Stop;
begin
  inherited Stop;
end;

end.