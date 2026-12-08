unit TyuScoped;

{ TYU1B fixture: a PROJECT enum under SCOPEDENUMS whose value spells the library class LibCore.TPlain.
  The value is reachable only as TPMode.TPlain: it hides no bare TPlain. }

{$SCOPEDENUMS ON}

interface

type
  TPMode = (TPlain, pmOther);

implementation

end.
