unit FMBusy;

interface

procedure Busy(pA: Integer);

implementation

uses
  System.SysUtils;

procedure Busy(pA: Integer);
var
  Unused1: Integer;
  Unused2: string;
begin
  try
    if pA > 0 then
      Writeln('x');
  except
  end;
  try
    Writeln('y');
  except
  end;
end;

end.
