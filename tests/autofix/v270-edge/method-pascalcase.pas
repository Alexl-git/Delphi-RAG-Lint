unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class
    procedure show(I: Integer);
  end;

procedure TBox.show(I: Integer);
begin
  Writeln('object ', I);
end;

procedure printAll;
begin
  Writeln('all');
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    B.show(Low(Integer));
  finally
    B.Free;
  end;
  printAll;
end;

end.
