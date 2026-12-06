unit LibCopy;

{ TYU1B fixture: the library unit ProjT holds as a COPY (it is on ProjT's search path, so the project
  index holds it; the runner writes its project_copies row by hand, the way COND-SEL would). It is
  indexed into the private library DB as well. Under SCOPEDENUMS its value TObj.TBase is reachable
  only as TObj.TBase, never as a bare TBase (System.JSON's TJSONMappers.TObj.TObject in Loader). }

{$SCOPEDENUMS ON}

interface

uses
  LibCore;

type
  TObj = (TBase, TOther);
  TCopyThing = class
  end;
  TCopyGen<T> = class
  end;
  TDup = class
  end;

var
  InCopy: TBase;

implementation

type
  TComparer = record
  end;

var
  InImpl: TComparer;

end.
