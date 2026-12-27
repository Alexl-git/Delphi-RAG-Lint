unit uDouble;

interface

uses
  System.Classes, System.SysUtils;

procedure FreeThenWork(AFlag: Boolean);
procedure FreeLastOnly;

implementation

procedure FreeThenWork(AFlag: Boolean);
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    if AFlag then
    begin
      L.Free;
      Writeln('done');
      Exit;
    end;
    L.Free;
  except
    L.Free; // HIT double-free
    raise;
  end;
end;

procedure FreeLastOnly;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    L.Add('a');
    L.Free;
  except
    L.Free; // OK double-free
    raise;
  end;
end;

end.
