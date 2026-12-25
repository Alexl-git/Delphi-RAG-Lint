unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(I: Integer);
begin
  try
    if I = 1 then Exit;
    if I = 2 then Abort;
    Writeln('body ', I);
  finally
  end;
  Writeln('after ', I);
end;

procedure Run;
begin
  for var I: Integer:= 1 to 3 do
  try
    One(I);
  except
    on E: EAbort do Writeln('abort');
  end;
end;

end.
