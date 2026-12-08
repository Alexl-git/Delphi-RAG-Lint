unit LibCopy2;

{ TYU1B fixture: a SECOND library unit ProjT holds as a copy. It and LibCopy both declare TDup: a site that
  uses both is ambiguous for the project type stream, and the library stream must not answer it from a copy. }

interface

type
  TDup = class
  end;

implementation

end.
