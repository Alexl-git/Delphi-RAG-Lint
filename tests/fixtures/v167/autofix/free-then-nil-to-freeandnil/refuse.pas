unit RcfUnit;

interface

uses
  System.SysUtils;

type
  IThing = interface
    procedure Free;
  end;

procedure RunAll;

implementation

var
  GThing: IThing;

procedure Drop;
var
  T: IThing;
begin
  T := GThing;
  T.Free;
  T := nil;
end;

procedure RunAll;
begin
  if GThing <> nil then Drop;
end;

end.