unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TLoud = class
    Name: string;
    procedure Free;
    destructor Destroy; override;
  end;

  TQuiet = class
    destructor Destroy; override;
  end;

procedure TLoud.Free;
begin
  if Self = nil then Writeln('free of nil') else inherited Free;
end;

destructor TLoud.Destroy;
begin
  Writeln('loud');
  inherited;
end;

destructor TQuiet.Destroy;
begin
  Writeln('quiet');
  inherited;
end;

procedure One(L: TLoud; Q: TQuiet; R: TQuiet);
begin
  if Assigned(L) then L.Free;
  if Assigned(Q) then Q.Free;
  if R <> nil then FreeAndNil(R);
end;

procedure Run;
begin
  One(nil, nil, nil);
  One(TLoud.Create, TQuiet.Create, TQuiet.Create);
end;

end.
