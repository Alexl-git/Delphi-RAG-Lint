unit Helper1;

interface

uses
  Helper0;

type
  TThing = class(TBase)
  end;

  TThingHelper = class helper(TParentHelper) for TBase
    procedure Show;
  end;

implementation

procedure TThingHelper.Show;
begin
  Writeln(Name);
end;

end.