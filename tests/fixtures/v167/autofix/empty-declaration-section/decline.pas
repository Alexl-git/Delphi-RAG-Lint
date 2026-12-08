unit RcfUnit;

{ empty-declaration-section autofix DECLINES every finding here (each still fires):
  - the empty section's keyword shares its line with the class header;
  - strict and private stand on two lines;
  - an empty class var section (report-only, no fix). }

interface

procedure RunAll;

implementation

type
  TBox = class private
  public
    V: Integer;
  end;

  TBox2 = class
  strict
    private
  public
    W: Integer;
  end;

  TVars = class
  public
    class var
  end;

procedure RunAll;
begin
  Writeln('none');
end;

end.