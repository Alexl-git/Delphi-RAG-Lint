unit uUse;

interface

uses uBase;

type
  TPinger = class
  public
    procedure Ping;
  end;

  TChild = class(TBase)
  public
    procedure Work;
  end;

procedure Run;
procedure Shadowed;
procedure Amb;

implementation

uses uDef, uOther, uLib;

var
  LImpl: TPinger;

procedure TPinger.Ping;
begin
end;

procedure TChild.Work;
begin
  FHelper.Run; // R4
end;

procedure Run;
var
  N: Integer;
begin
  GDef.EnsureLoaded; // R1
  N := GDef.GetTable('x'); // R2
  if N > 0 then
    LImpl.Ping; // R3
end;

procedure Shadowed;
var
  GDef: TNotIndexed;
begin
  GDef.EnsureLoaded; // N1
end;

procedure Amb;
begin
  GAmb.Ping; // N2
end;

end.
