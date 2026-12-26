unit WHid;

interface

uses WLib;

type
  THidHelper = class helper for TFar
  public
    function NotUsed: string;
  end;

implementation

function THidHelper.NotUsed: string; begin Result := 'WHid.THidHelper.NotUsed'; end;

end.