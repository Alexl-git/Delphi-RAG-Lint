unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(I: Integer);
begin
  try
    if I = 1 then raise EConvertError.Create('convert');
    if I = 2 then raise Exception.Create('plain');
  except
    on E: EConvertError do Writeln('one ', E.Message);
    on E: EConvertError do Writeln('one ', E.Message);
    on E: Exception do Writeln('two ', E.Message);
  end;
end;

procedure Run;
begin
  One(1);
  One(2);
  One(3);
end;

end.
