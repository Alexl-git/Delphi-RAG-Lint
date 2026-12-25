unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(const S: string);
begin
  try
    raise EArgumentException.Create(Format('bad %s', [S]));
  except
    on E: Exception do Writeln(E.ClassName, ' ', E.Message);
  end;
end;

procedure Run;
begin
  One('');
  One('%d');
end;

end.
