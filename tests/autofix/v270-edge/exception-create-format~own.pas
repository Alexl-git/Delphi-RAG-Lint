unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  EOwn = class(Exception)
    constructor Create(const S: string);
  end;

constructor EOwn.Create(const S: string);
begin
  inherited Create('own: ' + S);
end;

procedure Run;
begin
  try
    raise EOwn.Create(Format('bad %d', [1]));
  except
    on E: Exception do Writeln(E.Message);
  end;
end;

end.
