unit ULib;

interface

uses System.Types, System.Classes;

type
  TA = class
  public
    function InA: string;
    function Both: string;
  end;
  TB = class(TA)
  public
    function InB: string;
    function Both: string;
  end;
  TC = class(TA)
  public
    function InC: string;
    function Both: string;
  end;
  TAHelper = class helper for TA
  public
    function InB: string;
    function InA: string;
    function OnlyAH: string;
    function Both: string;
    function GetPr: string;
    property Pr: string read GetPr;
  end;
  TBHelper = class helper for TB
  public
    function OnlyBH: string;
  end;
  TX = class
  public
    function Q: string;
  end;
  TXHelperBase = class helper for TX
  public
    function FromBase: string;
  end;
  TXHelper = class helper (TXHelperBase) for TX
  public
    function FromTop: string;
  end;
  TY = class
  private
    function YPriv: string;
  protected
    function YProt: string;
  end;

implementation

function TA.InA: string; begin Result := 'ULib.TA.InA'; end;
function TA.Both: string; begin Result := 'ULib.TA.Both'; end;
function TB.InB: string; begin Result := 'ULib.TB.InB'; end;
function TB.Both: string; begin Result := 'ULib.TB.Both'; end;
function TC.InC: string; begin Result := 'ULib.TC.InC'; end;
function TC.Both: string; begin Result := 'ULib.TC.Both'; end;
function TAHelper.InB: string; begin Result := 'ULib.TAHelper.InB'; end;
function TAHelper.InA: string; begin Result := 'ULib.TAHelper.InA'; end;
function TAHelper.OnlyAH: string; begin Result := 'ULib.TAHelper.OnlyAH'; end;
function TAHelper.Both: string; begin Result := 'ULib.TAHelper.Both'; end;
function TAHelper.GetPr: string; begin Result := 'ULib.TAHelper.Pr'; end;
function TBHelper.OnlyBH: string; begin Result := 'ULib.TBHelper.OnlyBH'; end;
function TX.Q: string; begin Result := 'ULib.TX.Q'; end;
function TXHelperBase.FromBase: string; begin Result := 'ULib.TXHelperBase.FromBase'; end;
function TXHelper.FromTop: string; begin Result := 'ULib.TXHelper.FromTop'; end;
function TY.YPriv: string; begin Result := 'ULib.TY.YPriv'; end;
function TY.YProt: string; begin Result := 'ULib.TY.YProt' + Copy(YPriv, 1, 0); end;

end.