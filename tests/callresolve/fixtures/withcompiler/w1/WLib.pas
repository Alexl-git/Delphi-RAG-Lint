unit WLib;

interface

uses System.Types;

type
  TFar = class
  private
    function Priv: string;
  strict private
    function SPriv: string;
  protected
    function Prot: string;
  public
    function Pub: string;
  end;

  TFarRec = record
  private
    FHid: string;
  public
    Vis: string;
  end;

  TFarHelper = class helper for TFar
  public
    function Hlp: string;
    function Pub2: string;
  end;

  TOwned = class
  public
    function Own: string;
  end;

  TOwnedHelper = class helper for TOwned
  public
    function Own: string;
  end;

function Outer: string;
function Hit: string;
function OnlyFar: string;

implementation

function TFar.Priv: string; begin Result := 'WLib.TFar.Priv'; end;
function TFar.SPriv: string; begin Result := 'WLib.TFar.SPriv'; end;
function TFar.Prot: string; begin Result := 'WLib.TFar.Prot'; end;
function TFar.Pub: string; begin Result := 'WLib.TFar.Pub' + Copy(Priv + SPriv, 1, 0); end;
function TFarHelper.Hlp: string; begin Result := 'WLib.TFarHelper.Hlp'; end;
function TFarHelper.Pub2: string; begin Result := 'WLib.TFarHelper.Pub2'; end;
function TOwned.Own: string; begin Result := 'WLib.TOwned.Own'; end;
function TOwnedHelper.Own: string; begin Result := 'WLib.TOwnedHelper.Own'; end;
function Outer: string; begin Result := 'WLib.Outer'; end;
function Hit: string; begin Result := 'WLib.Hit'; end;
function OnlyFar: string; begin Result := 'WLib.OnlyFar'; end;

end.