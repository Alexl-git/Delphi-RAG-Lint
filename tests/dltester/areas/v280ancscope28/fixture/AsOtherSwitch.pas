unit AsOtherSwitch;

interface

uses
  { AsStrange is only a word here }
  {$IFDEF NOT_DEFINED_HERE}Classes{$ELSE}System.Classes{$ENDIF};

type
  TOtherChild = class(TNear)
  end;

implementation

end.