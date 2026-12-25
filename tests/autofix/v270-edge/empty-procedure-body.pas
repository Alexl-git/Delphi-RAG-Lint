unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBase = class
    procedure Show; virtual;
    procedure Hook; virtual;
  end;

  TNext = class(TBase)
    procedure Show; override;
    procedure Spare;
  end;

procedure TBase.Show;
begin
  Writeln('base');
end;

procedure TBase.Hook;
begin
end;

procedure TNext.Show;
begin
end;

procedure TNext.Spare;
begin
end;

procedure Idle;
begin
end;

procedure Run;
var
  B: TBase;
begin
  Idle;
  B:= TNext.Create;
  try
    B.Show;
    B.Hook;
  finally
    B.Free;
  end;
end;

end.
