unit uAnon;

interface

type
  TNamed = record
    NI: Integer;
  end;

var
  GVar: record
    case Integer of
      0: (GI: Integer);
      1: (GS: Single);
  end;
  GNamed: TNamed;

procedure Touch;

implementation

procedure Touch;
begin
  GVar.GI := 1;
  GNamed.NI := 2;
end;

end.
