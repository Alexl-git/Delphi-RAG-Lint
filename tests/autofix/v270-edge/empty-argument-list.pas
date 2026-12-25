unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class
    constructor Create;
    procedure Show; virtual;
  end;

  TNext = class(TBox)
    procedure Show; override;
  end;

constructor TBox.Create;
begin
  inherited Create();
  Writeln('create');
end;

procedure TBox.Show;
begin
  Writeln('base');
end;

procedure TNext.Show;
begin
  inherited Show();
  Writeln('next');
end;

procedure Run;
var
  B: TBox;
begin
  B:= TNext.Create();
  try
    B.Show();
  finally
    B.Free();
  end;
end;

end.
