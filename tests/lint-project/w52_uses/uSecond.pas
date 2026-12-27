unit uSecond;

interface

uses
  uGraph;

{$I types.inc}

type
{$IFDEF OLD_ONES}
  THidden = record
    A: Integer;
  end;
{$ENDIF}
  TUser = class
    FA: THidden; // OK unit-missing-from-uses
    FB: TInFile; // OK unit-missing-from-uses
    FC: TPlotClass; // OK unit-missing-from-uses
    FD: TMissing; // HIT unit-missing-from-uses
  end;

implementation

end.