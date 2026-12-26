unit VMain;

interface

uses System.SysUtils, System.Types, System.Classes, System.Generics.Collections, VLib;

type
  TMidHelperB = class helper for TMid
  public
    function OnlyB: string;
  end;
  TRectHelpB = record helper for TRect
    function RHlp: string;
  end;
  TPointHelp = record helper for TPoint
    function PHlp: string;
    function Distance: string;
  end;
  TList2 = class(TStringList)
  public
    function Extra: string;
  end;
  TNear = class
  private
    function NPriv: string;
  strict private
    function NSPriv: string;
  strict protected
    function NSProt: string;
  protected
    function NProt: string;
  public
    function Use: string;
    function Inst: string;
    class function Cls: string;
  end;
  TNearClass = class of TNear;
  TRec = record
    Val: string;
    function Hit: string;
    function Int: Integer;
  end;
  TNestHost = class
  public
    type TNested = record function NHit: string; end;
    var N: TNested;
  end;
  TOvl = class
  public
    function Ovl(A: Integer): string; overload;
    function Plain(A: Integer): string;
  end;
  TPair2 = record
    A, B: TRec;
    L: TStringList;
  end;
  PPair2 = ^TPair2;

  TFarKid = class(TFar)
  public
    function Prot2: string;
    procedure RunKid(pOther: TFar; pKid: TFarKid);
  end;

  THost = class
  private
    FFar: TFar;
    FNear: TNear;
    FMid: TMid;
    FMidKid: TMidKid;
    FRect: TRect;
    FPt: TPoint;
    FL2: TList2;
    FRec: TRec;
    FOvl: TOvl;
    FNest: TNestHost;
    FPair: TPair2;
    FHelped: TPlainHelped;
    FStrs: TStrings;
  public
    constructor Create;
    function Deep: string;
    function Priv: string;
    function FPv: string;
    function Prot: string;
    function Two: string;
    function HPriv: string;
    function NPriv: string;
    function NSPriv: string;
    function NSProt: string;
    function NProt: string;
    function Inst: string;
    function OnlyA: string;
    function OnlyB: string;
    function Own: string;
    function RHlp: string;
    function OnlyRA: string;
    function Count: string;
    function Clear: string;
    function Extra: string;
    function Nothing: string;
    function Hit: string;
    function Ovl(const S: string): string; overload;
    function Plain(const S: string): string;
    function PairAt(I: Integer): TPair2;
    function PairPtr: PPair2;
    function GetStrs: TStrings;
    function Near: TNear;
    procedure RunA;
    procedure RunB;
  end;

procedure P(const pTag, pText: string);

implementation

procedure P(const pTag, pText: string); begin Writeln(pTag, '|', pText); end;

function TMidHelperB.OnlyB: string; begin Result := 'VMain.TMidHelperB.OnlyB'; end;
function TRectHelpB.RHlp: string; begin Result := 'VMain.TRectHelpB.RHlp'; end;
function TPointHelp.PHlp: string; begin Result := 'VMain.TPointHelp.PHlp'; end;
function TPointHelp.Distance: string; begin Result := 'VMain.TPointHelp.Distance'; end;
function TList2.Extra: string; begin Result := 'VMain.TList2.Extra'; end;
function TNear.NPriv: string; begin Result := 'VMain.TNear.NPriv'; end;
function TNear.NSPriv: string; begin Result := 'VMain.TNear.NSPriv'; end;
function TNear.NSProt: string; begin Result := 'VMain.TNear.NSProt'; end;
function TNear.NProt: string; begin Result := 'VMain.TNear.NProt'; end;
function TNear.Use: string; begin Result := NSPriv + NSProt; end;
function TNear.Inst: string; begin Result := 'VMain.TNear.Inst'; end;
class function TNear.Cls: string; begin Result := 'VMain.TNear.Cls'; end;
function TRec.Hit: string; begin Result := 'VMain.TRec.Hit'; end;
function TRec.Int: Integer; begin Result := 3; end;
function TNestHost.TNested.NHit: string; begin Result := 'VMain.TNestHost.TNested.NHit'; end;
function TOvl.Ovl(A: Integer): string; begin Result := 'VMain.TOvl.Ovl'; end;
function TOvl.Plain(A: Integer): string; begin Result := 'VMain.TOvl.Plain'; end;
function TFarKid.Prot2: string; begin Result := 'VMain.TFarKid.Prot2'; end;

function Prot: string; begin Result := 'VMain.Prot'; end;
function Priv: string; begin Result := 'VMain.Priv'; end;

procedure TFarKid.RunKid(pOther: TFar; pKid: TFarKid);
begin
  with pKid do P('kid-prot', Prot);
  with pOther do P('kid-other-prot', Prot);
  with pKid do P('kid-priv', Priv);
  with FormatSettings do P('kid-in-rec-prot', Prot);
end;

constructor THost.Create;
begin
  FFar := TFar.Create; FNear := TNear.Create; FMid := TMid.Create; FMidKid := TMidKid.Create;
  FL2 := TList2.Create; FOvl := TOvl.Create; FNest := TNestHost.Create; FHelped := TPlainHelped.Create;
  FStrs := TStringList.Create; FPair.L := TStringList.Create;
end;

function THost.Deep: string; begin Result := 'VMain.THost.Deep'; end;
function THost.Priv: string; begin Result := 'VMain.THost.Priv'; end;
function THost.FPv: string; begin Result := 'VMain.THost.FPv'; end;
function THost.Prot: string; begin Result := 'VMain.THost.Prot'; end;
function THost.Two: string; begin Result := 'VMain.THost.Two'; end;
function THost.HPriv: string; begin Result := 'VMain.THost.HPriv'; end;
function THost.NPriv: string; begin Result := 'VMain.THost.NPriv'; end;
function THost.NSPriv: string; begin Result := 'VMain.THost.NSPriv'; end;
function THost.NSProt: string; begin Result := 'VMain.THost.NSProt'; end;
function THost.NProt: string; begin Result := 'VMain.THost.NProt'; end;
function THost.Inst: string; begin Result := 'VMain.THost.Inst'; end;
function THost.OnlyA: string; begin Result := 'VMain.THost.OnlyA'; end;
function THost.OnlyB: string; begin Result := 'VMain.THost.OnlyB'; end;
function THost.Own: string; begin Result := 'VMain.THost.Own'; end;
function THost.RHlp: string; begin Result := 'VMain.THost.RHlp'; end;
function THost.OnlyRA: string; begin Result := 'VMain.THost.OnlyRA'; end;
function THost.Count: string; begin Result := 'VMain.THost.Count'; end;
function THost.Clear: string; begin Result := 'VMain.THost.Clear'; end;
function THost.Extra: string; begin Result := 'VMain.THost.Extra'; end;
function THost.Nothing: string; begin Result := 'VMain.THost.Nothing'; end;
function THost.Hit: string; begin Result := 'VMain.THost.Hit'; end;
function THost.Ovl(const S: string): string; begin Result := 'VMain.THost.Ovl'; end;
function THost.Plain(const S: string): string; begin Result := 'VMain.THost.Plain'; end;
function THost.PairAt(I: Integer): TPair2; begin Result := FPair; end;
function THost.PairPtr: PPair2; begin Result := @FPair; end;
function THost.GetStrs: TStrings; begin Result := FStrs; end;
function THost.Near: TNear; begin Result := FNear; end;

procedure THost.RunA;
begin
  { visibility }
  with FFar do P('far-deep-priv-hides-anc', Deep);
  with FFar do P('far-prot-hides-anc', Two);
  with FFar do P('far-priv', Priv);
  with FFar do P('far-priv-field', FPv);
  with FFar do P('far-prot', Prot);
  with FFar do P('far-helper-priv', HPriv);
  with FNear do P('near-priv', NPriv);
  with FNear do P('near-strict-priv', NSPriv);
  with FNear do P('near-strict-prot', NSProt);
  with FNear do P('near-prot', NProt);
  with TNear do P('classref-cls', Cls);
  with TNearClass(TNear) do P('meta-cls', Cls);
  { helpers }
  with FFar do P('helper-beats-own', Pub);
  with FFar do P('helper-only', Hlp);
  with FMid do P('two-helpers-a', OnlyA);
  with FMid do P('two-helpers-b', OnlyB);
  with FMid do P('two-helpers-own', Own);
  with FMidKid do P('anc-helper', OnlyB);
  with FMidKid do P('anc-own', Own);
  with FHelped do P('one-helper-own', Bare);
  with FHelped do P('one-helper-extra', Extra);
  with FRect do P('rect-two-helpers', RHlp);
  with FRect do P('rect-two-only-a', OnlyRA);
  with FPt do P('point-helper', PHlp);
  with FPt do P('point-helper-hides', Distance);
  { the same without with }
  P('dot-helper-beats-own', FFar.Pub);
  P('dot-helper-only', FFar.Hlp);
  P('dot-two-helpers-b', FMid.OnlyB);
  P('dot-two-helpers-own', FMid.Own);
  P('dot-anc-helper', FMidKid.OnlyB);
  P('dot-one-helper-own', FHelped.Bare);
  P('dot-one-helper-extra', FHelped.Extra);
  P('dot-rect-helper', FRect.RHlp);
  P('dot-point-helper', FPt.PHlp);
end;

procedure THost.RunB;
var
  LP: PPair2;
  Pr: TProc;
begin
  LP := @FPair;
  { library ancestor }
  with FL2 do P('l2-extra', Extra);
  with FL2 do P('l2-count', IntToStr(Count));
  with FL2 do P('l2-nothing', Nothing);
  with FStrs do P('strs-nothing', Nothing);
  { chains }
  with FPair.A do P('chain-a', Hit);
  with FPair.L do P('chain-l-nothing', Nothing);
  with LP^.A do P('ptr-chain-a', Hit);
  with LP^.L do P('ptr-chain-l-nothing', Nothing);
  with LP.A do P('ptr-implicit-a', Hit);
  with PairAt(1).A do P('call-chain-a', Hit);
  with PairAt(1).L do P('call-chain-l', Nothing);
  with PairPtr^ do P('call-deref', Nothing);
  with PairPtr^.A do P('call-deref-a', Hit);
  with Self.PairAt(2).B do P('self-call-chain', Hit);
  with GetStrs do P('fn-strings-nothing', Nothing);
  with Near do P('fn-near-inst', Inst);
  with FNest.N do P('nested-type', NHit);
  with TStringList.Create do try P('create-lib-nothing', Nothing); finally Free; end;
  with TNear.Create do try P('create-own', Inst); finally Free; end;
  with TNear.Create do try P('create-own-nothing', Nothing); finally Free; end;
  with FPair, PairAt(1).A do P('two-call', Hit);
  with FPair, A do P('two-dep', Hit);
  with PairAt(1), L do P('two-dep-l', Nothing);
  { overloads over the with border }
  with FOvl do P('ovl-own', Ovl(1));
  { anonymous methods }
  Pr := procedure var Loc: string; begin Loc := 'VMain.THost.RunB.Loc'; P('anon-loc', Loc); end;
  Pr();
  Pr := procedure var Hit: string; begin Hit := 'VMain.THost.RunB.Hit'; P('anon-hit-local', Hit); end;
  Pr();
  Pr := procedure begin P('anon-hit-after', Hit); end;
  Pr();
  P('plain-hit-after', Hit);
end;

end.
