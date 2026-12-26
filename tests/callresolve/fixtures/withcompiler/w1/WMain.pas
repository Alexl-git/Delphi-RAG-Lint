unit WMain;

interface

uses System.SysUtils, System.Types, System.Classes, System.Generics.Collections, Winapi.Windows, WLib;

type
  TRec = record
    Val: string;
    function Hit: string;
    class function CHit: string; static;
  end;
  PRec = ^TRec;
  TAlias = TRec;
  TDistinct = type TRec;

  TEmpty = record
    Z: Integer;
  end;
  PEmpty = ^TEmpty;

  TOld = object
    function Hit: string;
  end;
  TOldKid = object(TOld)
    function Kid: string;
  end;

  TBase = class
  public
    Val: string;
    function Hit: string; virtual;
    function BaseOnly: string;
    function Ovl(A: Integer): string; overload;
    class function CHit: string;
    procedure Priv; virtual;
  end;
  TBaseClass = class of TBase;
  TKid = class(TBase)
  public
    function Hit: string; override;
    function KidOnly: string;
    function Ovl(const A: string): string; overload;
  end;
  TBare = class
  public
    Z: Integer;
  end;

  IFoo = interface
    function Hit: string;
  end;
  TFoo = class(TInterfacedObject, IFoo)
  public
    function Hit: string;
  end;

  TOuterRecHelper = record helper for TEmpty
    function EmptyHlp: string;
  end;
  TRectHelp = record helper for TRect
    function RectHlp: string;
  end;
  TBag<T> = class
  public
    Item: T;
    function Hit: string;
    function Get: T;
  end;

  THost = class
  private
    Val: string;
    FRect: TRect;
    FTRect: System.Types.TRect;
    FRec: TRec;
    FEmpty: TEmpty;
    FAlias: TAlias;
    FDist: TDistinct;
    FAnon: record Val: string; Q: Integer; end;
    FList: TStringList;
    FBag: TBag<TRec>;
    FRecs: TList<TRec>;
    FArr: array[0..2] of TRec;
    FEArr: array[0..2] of TEmpty;
    FFar: TFar;
    FKid: TKid;
    function GetKid: TKid;
    function GetEmptyAt(I: Integer): TEmpty;
  public
    constructor Create;
    function Hit: string;
    function KidOnly: string;
    function OnlyHost: string;
    function Priv: string;
    function SPriv: string;
    function Prot: string;
    function Pub2: string;
    function NotUsed: string;
    function Own: string;
    function CHit: string;
    function Width: string;
    function Left: string;
    function Text: string;
    function Capacity: string;
    function EmptyHlp: string;
    function RectHlp: string;
    function Free: string;
    function ClassName: string;
    function Ovl(const A: TObject): string;
    function Kid: string;
    function FHid: string;
    function Delete: string;
    function MakeRec: TRec;
    function MakeEmpty(I: Integer): TEmpty;
    function MakeRect: TRect;
    function MakeList: TStringList;
    property AKid: TKid read GetKid;
    property EmptyAt[I: Integer]: TEmpty read GetEmptyAt; default;
    procedure Run(const aRec: TRec; var aEmpty: TEmpty; pBare: TBare; pTRect: TRect);
    procedure RunInline;
    procedure RunMore(const pFoo: IFoo; pOld: TOldKid; pOwned: TOwned; pObj: TObject);
  end;

procedure P(const pTag, pText: string);
function Hit: string;
function UnitOnly: string;
function MakeEmptyU: TEmpty;

var
  GRec: TRec;
  GEmpty: TEmpty;

implementation

procedure P(const pTag, pText: string); begin Writeln(pTag, '|', pText); end;
function Hit: string; begin Result := 'WMain.Hit'; end;
function UnitOnly: string; begin Result := 'WMain.UnitOnly'; end;
function MakeEmptyU: TEmpty; begin Result.Z := 1; end;

function TRec.Hit: string; begin Result := 'WMain.TRec.Hit'; end;
class function TRec.CHit: string; begin Result := 'WMain.TRec.CHit'; end;
function TOld.Hit: string; begin Result := 'WMain.TOld.Hit'; end;
function TOldKid.Kid: string; begin Result := 'WMain.TOldKid.Kid'; end;
function TBase.Hit: string; begin Result := 'WMain.TBase.Hit'; end;
function TBase.BaseOnly: string; begin Result := 'WMain.TBase.BaseOnly'; end;
function TBase.Ovl(A: Integer): string; begin Result := 'WMain.TBase.Ovl'; end;
class function TBase.CHit: string; begin Result := 'WMain.TBase.CHit'; end;
procedure TBase.Priv; begin end;
function TKid.Hit: string; begin Result := 'WMain.TKid.Hit'; end;
function TKid.KidOnly: string; begin Result := 'WMain.TKid.KidOnly'; end;
function TKid.Ovl(const A: string): string; begin Result := 'WMain.TKid.Ovl'; end;
function TFoo.Hit: string; begin Result := 'WMain.TFoo.Hit'; end;
function TOuterRecHelper.EmptyHlp: string; begin Result := 'WMain.TOuterRecHelper.EmptyHlp'; end;
function TRectHelp.RectHlp: string; begin Result := 'WMain.TRectHelp.RectHlp'; end;
function TBag<T>.Hit: string; begin Result := 'WMain.TBag.Hit'; end;
function TBag<T>.Get: T; begin Result := Item; end;

constructor THost.Create;
begin
  Val := 'WMain.THost.Val';
  FRec.Val := 'WMain.TRec.Val';
  FAlias.Val := 'WMain.TRec.Val';
  FDist.Val := 'WMain.TRec.Val';
  FAnon.Val := 'WMain.THost.FAnon.Val';
  FList := TStringList.Create;
  FBag := TBag<TRec>.Create;
  FRecs := TList<TRec>.Create;
  FRecs.Add(FRec);
  FFar := TFar.Create;
  FKid := TKid.Create;
  FKid.Val := 'WMain.TBase.Val';
end;

function THost.GetKid: TKid; begin Result := FKid; end;
function THost.GetEmptyAt(I: Integer): TEmpty; begin Result.Z := I; end;
function THost.Hit: string; begin Result := 'WMain.THost.Hit'; end;
function THost.KidOnly: string; begin Result := 'WMain.THost.KidOnly'; end;
function THost.OnlyHost: string; begin Result := 'WMain.THost.OnlyHost'; end;
function THost.Priv: string; begin Result := 'WMain.THost.Priv'; end;
function THost.SPriv: string; begin Result := 'WMain.THost.SPriv'; end;
function THost.Prot: string; begin Result := 'WMain.THost.Prot'; end;
function THost.Pub2: string; begin Result := 'WMain.THost.Pub2'; end;
function THost.NotUsed: string; begin Result := 'WMain.THost.NotUsed'; end;
function THost.Own: string; begin Result := 'WMain.THost.Own'; end;
function THost.CHit: string; begin Result := 'WMain.THost.CHit'; end;
function THost.Width: string; begin Result := 'WMain.THost.Width'; end;
function THost.Left: string; begin Result := 'WMain.THost.Left'; end;
function THost.Text: string; begin Result := 'WMain.THost.Text'; end;
function THost.Capacity: string; begin Result := 'WMain.THost.Capacity'; end;
function THost.EmptyHlp: string; begin Result := 'WMain.THost.EmptyHlp'; end;
function THost.RectHlp: string; begin Result := 'WMain.THost.RectHlp'; end;
function THost.Free: string; begin Result := 'WMain.THost.Free'; end;
function THost.ClassName: string; begin Result := 'WMain.THost.ClassName'; end;
function THost.Ovl(const A: TObject): string; begin Result := 'WMain.THost.Ovl'; end;
function THost.Kid: string; begin Result := 'WMain.THost.Kid'; end;
function THost.FHid: string; begin Result := 'WMain.THost.FHid'; end;
function THost.Delete: string; begin Result := 'WMain.THost.Delete'; end;
function THost.MakeRec: TRec; begin Result := FRec; end;
function THost.MakeEmpty(I: Integer): TEmpty; begin Result.Z := I; end;
function THost.MakeRect: TRect; begin Result := FRect; end;
function THost.MakeList: TStringList; begin Result := FList; end;

procedure THost.Run(const aRec: TRec; var aEmpty: TEmpty; pBare: TBare; pTRect: TRect);
var
  LRec: TRec;
  LEmpty: TEmpty;
  LPRec: PRec;
  LPEmpty: PEmpty;
  LObj: TObject;
  LPt: TPoint;
  LAnon: record Hit: string; end;
begin
  LPRec := @FRec;
  LPEmpty := @FEmpty;
  LObj := FKid;
  LAnon.Hit := 'WMain.THost.Run.LAnon.Hit';
  { record target }
  with FRec do P('rec-field-has', Hit);
  with LRec do P('rec-local-has', Hit);
  with GRec do P('rec-global-has', Hit);
  with aRec do P('rec-param-has', Hit);
  with FRec do P('rec-lacks', OnlyHost);
  with FEmpty do P('empty-lacks', Hit);
  with LEmpty do P('empty-local-lacks', Hit);
  with GEmpty do P('empty-global-lacks', Hit);
  with aEmpty do P('empty-param-lacks', Hit);
  with FEmpty do P('empty-unit-routine', UnitOnly);
  with FEmpty do P('empty-used-unit-routine', OnlyFar);
  with FRec do P('rec-val', Val);
  with FEmpty do P('empty-val', Val);
  with FAnon do P('anon-val', Val);
  with FAnon do P('anon-lacks', Hit);
  with LAnon do P('local-anon-has', Hit);
  with FAlias do P('alias-has', Hit);
  with FAlias do P('alias-lacks', OnlyHost);
  with FDist do P('distinct-has', Hit);
  with FDist do P('distinct-lacks', OnlyHost);
  with FRec do P('rec-class-static', CHit);
  { pointers, elements }
  with LPRec^ do P('ptr-has', Hit);
  with LPEmpty^ do P('ptr-lacks', Hit);
  with FArr[1] do P('arr-has', Hit);
  with FEArr[1] do P('arr-lacks', Hit);
  with Self[1] do P('defprop-lacks', Hit);
  with EmptyAt[1] do P('prop-idx-lacks', Hit);
  with FRecs[0] do P('list-elem-has', Hit);
  with FRecs[0] do P('list-elem-lacks', OnlyHost);
  with FBag.Item do P('generic-item-has', Hit);
  with FBag.Get do P('generic-get-has', Hit);
  with FBag do P('generic-has', Hit);
  with FBag do P('generic-lacks', OnlyHost);
  { function results }
  with MakeRec do P('fn-rec-has', Hit);
  with MakeRec() do P('fn-rec-parens-has', Hit);
  with MakeRec do P('fn-rec-lacks', OnlyHost);
  with MakeEmpty(1) do P('fn-args-lacks', Hit);
  with MakeEmptyU do P('fn-unit-lacks', Hit);
  with Self.MakeEmpty(1) do P('fn-self-args-lacks', Hit);
  with MakeRect do P('fn-rect-lacks', Hit);
  with MakeRect do P('fn-rect-lib', Width.ToString);
  with MakeList do P('fn-list-lacks', Hit);
  with AKid do P('prop-has', Hit);
  with AKid do P('prop-lacks', OnlyHost);
  { class targets }
  with FKid do P('class-has', Hit);
  with FKid do P('class-kidonly', KidOnly);
  with FKid do P('class-inherited', BaseOnly);
  with FKid do P('class-lacks', OnlyHost);
  with FKid do P('class-val', Val);
  with FKid do P('class-ovl-int', Ovl(1));
  with FKid do P('class-ovl-str', Ovl('a'));
  with FKid do P('class-floor', ClassName);
  with pBare do P('bare-lacks', Hit);
  with pBare do P('bare-floor', ClassName);
  with FEmpty do P('rec-nofloor', ClassName);
  with FEmpty do P('rec-nofloor-free', Free);
  with TKid(LObj) do P('cast-has', Hit);
  with TKid(LObj) do P('cast-lacks', OnlyHost);
  with LObj as TKid do P('as-has', Hit);
  with LObj as TKid do P('as-lacks', OnlyHost);
  with (LObj as TKid) do P('as-paren-has', Hit);
  with TBase do P('classref-has', CHit);
  with TBaseClass(TKid) do P('metaclass-has', CHit);
  with Self do P('self', Hit);
  { library targets }
  with FRect do P('rect-lacks', Hit);
  with FRect do P('rect-lib', Width.ToString);
  with FRect do P('rect-lib-field', Left.ToString);
  with pTRect do P('rect-param-lacks', Hit);
  with FTRect do P('trect-lacks', Hit);
  with FTRect do P('rect-help', RectHlp);
  with FRect.TopLeft do P('rect-sub-lacks', Hit);
  with LPt do P('point-lacks', Hit);
  with FList do P('list-lacks', Hit);
  with FList do P('list-lib', Text + 'System.Classes.TStrings.Text');
  with FList do P('list-lib-cap', Capacity.ToString);
  with FRect do P('rect-unit-routine', UnitOnly);
end;

procedure THost.RunMore(const pFoo: IFoo; pOld: TOldKid; pOwned: TOwned; pObj: TObject);

  function Hit: string;
  begin
    Result := 'WMain.THost.RunMore.Hit';
  end;

  function Inner(pHit: string): string;
  begin
    with FRec do P('nested-has', Hit);
    with FEmpty do P('nested-lacks', Hit);
    with FEmpty do P('nested-self', OnlyHost);
  end;

var
  Val: string;
  KidOnly: string;
begin
  Val := 'WMain.THost.RunMore.Val';
  KidOnly := 'WMain.THost.RunMore.KidOnly';
  Inner('');
  with FRec do P('localfn-has', Hit);
  with FEmpty do P('localfn-lacks', Hit);
  with FRect do P('localfn-rect-lacks', Hit);
  with FRec do P('localvar-has', Val);
  with FEmpty do P('localvar-lacks', Val);
  with FRect do P('localvar-rect-lacks', Val);
  with FKid do P('localvar-kid', KidOnly);
  with pFoo do P('intf-has', Hit);
  with pFoo do P('intf-lacks', OnlyHost);
  with pOld do P('object-inherits', Hit);
  with pOld do P('object-has', Kid);
  with pOld do P('object-lacks', OnlyHost);
  { nested with }
  with FRec, FEmpty do P('two-first', Hit);
  with FRec, FKid do P('two-last', Hit);
  with FKid, FRec do P('two-last-rec', Hit);
  with FKid do with FRec do P('nest-inner', Hit);
  with FKid do with FEmpty do P('nest-outer', Hit);
  with FKid do with FRect do P('nest-outer-rect', Hit);
  with FEmpty, FRect do P('two-none', OnlyHost);
  with FBag, Item do P('two-dep', Val);
  { helpers, visibility }
  with FFar do P('far-pub', Pub);
  with FFar do P('far-helper', Hlp);
  with FFar do P('far-helper2', Pub2);
  with FFar do P('far-private', Priv);
  with FFar do P('far-strict-private', SPriv);
  with FFar do P('far-protected', Prot);
  with FFar do P('far-helper-not-used', NotUsed);
  with pOwned do P('helper-hides-own', Own);
  with FEmpty do P('rec-helper', EmptyHlp);
  with FEmpty do P('qualified-unit', WLib.Hit);
  with FEmpty do P('qualified-self', Self.Hit);
end;

procedure THost.RunInline;
var
  PrS: TProc<string>;
  Pr: TProc;
begin
  with FRec do begin var Hit: string := 'WMain.THost.RunInline.inline'; P('inline-in-body', Hit); end;
  with FRec do begin P('inline-before', Hit); end;
  with FRec do for var Val: string in TArray<string>.Create('WMain.THost.RunInline.loopvar') do P('inline-loop', Val);
  begin var Hit: string := 'WMain.THost.RunInline.inlineout'; with FRec do P('inline-outside-has', Hit); end;
  begin var Hit: string := 'WMain.THost.RunInline.inlineout2'; with FEmpty do P('inline-outside-lacks', Hit); end;
  with FKid do begin PrS := procedure(Hit: string) begin P('anon-param', Hit); end; end;
  PrS('WMain.THost.RunInline.anonparam');
  with FKid do begin Pr := procedure begin P('anon-body', Hit); end; end;
  Pr();
  with FKid do begin Pr := procedure var Hit: string; begin P('anon-var', Hit); end; end;
  Pr();
  with FKid do begin Pr := procedure begin with FEmpty do P('anon-nested', Hit); end; end;
  Pr();
  Pr := procedure begin with FEmpty do P('anon-with-lacks', Hit); end;
  Pr();
  Pr := procedure function Hit: string; begin Result := 'WMain.THost.RunInline.anonfn'; end; begin with FEmpty do P('anon-fn-lacks', Hit); end;
  Pr();
end;

end.
