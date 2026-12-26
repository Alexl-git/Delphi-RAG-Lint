unit uOwnNames;

{ PREC28-B: no routine of this unit has a C calling convention, so its names are our own. A comment is no evidence:
  procedure Foreign; cdecl; }

interface

type
  size_info = packed record  // HIT
    Width: Word;
  end;

  size_kind = (skSmall, skLarge);  // HIT

implementation

end.
