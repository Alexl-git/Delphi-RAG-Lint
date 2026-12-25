unit UOne;

interface

uses ULib;

type
  TXOne = class helper for TX
  public
    function OnlyOne: string;
    function Same: string;
  end;

implementation

function TXOne.OnlyOne: string; begin Result := 'UOne.TXOne.OnlyOne'; end;
function TXOne.Same: string; begin Result := 'UOne.TXOne.Same'; end;

end.