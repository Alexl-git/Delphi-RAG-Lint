unit LibHidden;

{ TYU1B fixture: a library-only unit whose TStore lives in its IMPLEMENTATION section -- visible to
  no other unit, so a site that uses LibCore and then LibHidden still names LibCore.TStore. }

interface

implementation

type
  TStore = class
  end;

end.
