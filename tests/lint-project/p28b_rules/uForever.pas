unit uForever;

interface

uses
  System.SysUtils;

type
  TGate = class
  public
    procedure Exit;
    procedure Spin(pStop: TFunc<Boolean>);
    procedure Hang;
  end;

implementation

procedure TGate.Exit;
begin
  Writeln(ClassName);
end;

procedure TGate.Spin(pStop: TFunc<Boolean>);
begin
  while True do
    if pStop() then
      System.Exit;
end;

procedure TGate.Hang;
begin
  while True do // HIT
    Writeln(ClassName);
end;

end.
