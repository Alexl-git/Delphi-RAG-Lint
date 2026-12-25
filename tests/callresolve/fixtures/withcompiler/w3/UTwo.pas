unit UTwo;

interface

uses ULib;

type
  TXTwo = class helper for TX
  public
    function Same: string;
    function Q: string;
  end;

implementation

function TXTwo.Same: string; begin Result := 'UTwo.TXTwo.Same'; end;
function TXTwo.Q: string; begin Result := 'UTwo.TXTwo.Q'; end;

end.