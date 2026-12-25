unit Helper0;

{ the helper that has the Free; the fixture does not use this unit }

interface

type
  TBase = class
    Name: string;
  end;

  TParentHelper = class
    helper for TBase
    procedure Free;
  end;

implementation

procedure TParentHelper.Free;
begin
  Writeln('inherited helper, nil: ', Self = nil);
end;

end.