unit uSite;

interface

uses uChain;

type
  TSite = class
  private
    FB: TBase;
    FM: TMid;
    FL: TLeaf;
    FT: TTie;
    FD: IDerI;
    FU: TUnk;
    FX: Integer;
    function Unknowable: TObject;
  public
    procedure CtlBase;
    procedure OvrMid;
    procedure OvrLeaf;
    procedure ReInt;
    procedure OvInt;
    procedure OvStr;
    procedure RenInt;
    procedure HidTwo;
    procedure SibStr;
    procedure SibInt;
    procedure TieCall;
    procedure IfaceChain;
    procedure IfaceSiblings;
    procedure Parenless;
  end;

implementation

function TSite.Unknowable: TObject; begin Result:= nil; end;
procedure TSite.CtlBase; begin FB.M; end;
procedure TSite.OvrMid; begin FM.M; end;
procedure TSite.OvrLeaf; begin FL.M; end;
procedure TSite.ReInt; begin FM.R(1); end;
procedure TSite.OvInt; begin FL.Ov(1); end;
procedure TSite.OvStr; begin FL.Ov('x'); end;
procedure TSite.RenInt; begin FL.Ren(1); end;
procedure TSite.HidTwo; begin FM.Hid(1, 2); end;
procedure TSite.SibStr; begin FM.Sib('x'); end;
procedure TSite.SibInt; begin FM.Sib(1); end;
procedure TSite.TieCall; begin FT.Tie(NotDeclaredHere); end;
procedure TSite.IfaceChain; begin FD.Q; end;
procedure TSite.IfaceSiblings; begin FU.Z; end;
procedure TSite.Parenless; begin FX:= FM.FnP; end;

end.
