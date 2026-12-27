unit Types;

interface

const
  Size = 6;

type
  TBase = class
    procedure Show(ACount: Integer = 5); virtual;
  end;

implementation

procedure TBase.Show(ACount: Integer);
begin
  Writeln('base', ACount);
end;

end.
