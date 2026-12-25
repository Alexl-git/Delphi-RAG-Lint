unit Fixture;

interface

procedure Run;

implementation

type
  TA = class;
  TA = class
    N: Integer;
  end;

type
  TB = class; TC = class;
  TB = class
    N: Integer;
  end;
  TC = class
    N: Integer;
  end;

type
  TD = class; // a note
  TD = class
    N: Integer;
  end;

procedure Run;
begin
  Writeln(TA.ClassName, TB.ClassName, TC.ClassName, TD.ClassName);
end;

end.
