unit uForeignNames;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.Classes;

type
  { written [IgnoreLeaks] }
  IgnoreLeaks = class(TCustomAttribute)
  end;

  { the spelling of the C header }
  jpeg_source_mgr = record
    Next: Pointer;
  end;

  SunRec = record  // HIT
    Lo: Double;
  end;

implementation


end.
