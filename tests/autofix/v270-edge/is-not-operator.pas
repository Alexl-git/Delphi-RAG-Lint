unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(O: TObject);
begin
  Writeln(not (O is Exception), not (O is TObject));
end;

procedure Run;
var
  O: TObject;
begin
  One(nil);
  O:= TObject.Create;
  try
    One(O);
  finally
    O.Free;
  end;
end;

end.
