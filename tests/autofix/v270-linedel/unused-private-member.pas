unit Fixture;

interface

type
  TBox = class
  private
    FKeep: Integer;
    FDead: Integer;
    FDead2: Integer; FKeep2: Integer;
    procedure Dead;
    procedure Dead2; procedure Keep;
    procedure Dead3; // a note
  public
    constructor Create;
    procedure Show;
  end;

procedure Run;

implementation

constructor TBox.Create;
begin
  inherited Create;
  FKeep:= 1;
  FKeep2:= 2;
end;

procedure TBox.Dead;
begin
  Writeln('dead');
end;

procedure TBox.Dead2;
begin
  Writeln('dead 2');
end;

procedure TBox.Keep;
begin
  Writeln('keep');
end;

procedure TBox.Dead3;
begin
  Writeln('dead 3');
end; procedure Other;
begin
  Writeln('other');
end;

procedure TBox.Show;
begin
  Keep;
  Writeln(FKeep, FKeep2);
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    B.Show;
    Other;
  finally
    B.Free;
  end;
end;

end.
