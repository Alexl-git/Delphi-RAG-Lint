unit uForward;

interface

type
  TPane = class;

  TRow = class
    FPane: TPane;
  end;

  TPane = class
    procedure Changed; virtual;
    procedure Forgotten;
  end;

implementation

procedure TPane.Changed;
begin
end;

procedure TPane.Forgotten; // HIT
begin
end;

end.
