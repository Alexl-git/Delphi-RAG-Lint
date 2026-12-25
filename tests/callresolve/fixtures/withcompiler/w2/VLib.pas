unit VLib;

interface

uses System.Classes, System.Types;

type
  TAnc = class
  public
    function Deep: string;
    function Two: string;
  end;
  TFar = class(TAnc)
  private
    FPv: string;
    function Deep: string;
    function Priv: string;
  strict private
    function SPriv: string;
  protected
    function Prot: string;
    function Two: string;
  public
    function Pub: string;
  end;
  TFarHelper = class helper for TFar
  private
    function HPriv: string;
  public
    function Hlp: string;
    function Pub: string;
  end;
  TMid = class
  public
    function Own: string;
    function Mine: string;
  end;
  TMidHelperA = class helper for TMid
  public
    function Own: string;
    function OnlyA: string;
  end;
  TRectHelpA = record helper for TRect
    function RHlp: string;
    function OnlyRA: string;
  end;
  TMidKid = class(TMid)
  public
    function Kidd: string;
  end;
  TPlainHelped = class
  public
    function Bare: string;
  end;
  TPlainHelper = class helper for TPlainHelped
  public
    function Bare: string;
    function Extra: string;
  end;

implementation

function TAnc.Deep: string; begin Result := 'VLib.TAnc.Deep'; end;
function TAnc.Two: string; begin Result := 'VLib.TAnc.Two'; end;
function TFar.Deep: string; begin Result := 'VLib.TFar.Deep'; end;
function TFar.Priv: string; begin Result := 'VLib.TFar.Priv'; end;
function TFar.SPriv: string; begin Result := 'VLib.TFar.SPriv'; end;
function TFar.Prot: string; begin Result := 'VLib.TFar.Prot'; end;
function TFar.Two: string; begin Result := 'VLib.TFar.Two'; end;
function TFar.Pub: string; begin Result := 'VLib.TFar.Pub' + Copy(Priv + SPriv + Deep + FPv, 1, 0); end;
function TFarHelper.HPriv: string; begin Result := 'VLib.TFarHelper.HPriv'; end;
function TFarHelper.Hlp: string; begin Result := 'VLib.TFarHelper.Hlp'; end;
function TFarHelper.Pub: string; begin Result := 'VLib.TFarHelper.Pub'; end;
function TMid.Own: string; begin Result := 'VLib.TMid.Own'; end;
function TMid.Mine: string; begin Result := 'VLib.TMid.Mine'; end;
function TMidHelperA.Own: string; begin Result := 'VLib.TMidHelperA.Own'; end;
function TMidHelperA.OnlyA: string; begin Result := 'VLib.TMidHelperA.OnlyA'; end;
function TRectHelpA.RHlp: string; begin Result := 'VLib.TRectHelpA.RHlp'; end;
function TRectHelpA.OnlyRA: string; begin Result := 'VLib.TRectHelpA.OnlyRA'; end;
function TMidKid.Kidd: string; begin Result := 'VLib.TMidKid.Kidd'; end;
function TPlainHelped.Bare: string; begin Result := 'VLib.TPlainHelped.Bare'; end;
function TPlainHelper.Bare: string; begin Result := 'VLib.TPlainHelper.Bare'; end;
function TPlainHelper.Extra: string; begin Result := 'VLib.TPlainHelper.Extra'; end;

end.