unit JMain;

{ Two helpers of one class: which one is active for a variable. }

interface

uses
  JLib;

type
  TBefore = class
    InBefore: TA;
  end;

var
  Before: TA;

type
  TMainHelper = class helper for TA
    function Who: string;
  end;

  TAfter = class
    InAfter: TA;
    property Prop: TA read InAfter;
  end;

  TAliasA = TA;

var
  After: TA;

procedure Run(Par: TA; ParKid: TKid);

implementation

function TMainHelper.Who: string;
begin
  Result:= 'JMain.TMainHelper.Who';
end;

procedure P(const AId, AText: string);
begin
  WriteLn(AId, '|', AText);
end;

function Local: TA;
begin
  Result:= TA.Create;
end;

procedure Run(Par: TA; ParKid: TKid);
var
  Loc: TA;
  Hold: THold;
  Bef: TBefore;
  Aft: TAfter;
  Pair: TPair;
  Ali: TAliasA;
  Arr: TArray<TA>;
begin
  Loc:= TA.Create;
  Arr:= [Loc];
  Hold:= THold.Create;
  Bef:= TBefore.Create;
  Aft:= TAfter.Create;
  P('lib-early', Early.Who);
  P('lib-late', Late.Who);
  P('lib-kid', LateKid.Who);
  P('before', Before.Who);
  P('after', After.Who);
  P('par', Par.Who);
  P('par-kid', ParKid.Who);
  P('loc', Loc.Who);
  P('hold', Hold.InHold.Who);
  P('lib-prop', Hold.LProp.Who);
  with Hold.InHold do P('with-hold', Who);
  with Loc do P('with-loc', Who);
  P('give', Hold.Give.Who);
  P('bef', Bef.InBefore.Who);
  P('aft', Aft.InAfter.Who);
  P('prop', Aft.Prop.Who);
  P('pair', Pair.InPair.Who);
  P('ali', Ali.Who);
  P('make', Make.Who);
  P('local', Local.Who);
  P('cast', TA(Loc).Who);
  P('cast-late', TA(Late).Who);
  P('paren-late', (Late).Who);
  P('as-late', (Late as TA).Who);
  P('cast-kid', TKid(Late).Who);
  P('as', (Loc as TA).Who);
  P('create', TA.Create.Who);
  P('arr', Arr[0].Who);
  var Inl:= Make;
  P('inl', Inl.Who);
  var Typ: TA:= Make;
  P('typ', Typ.Who);
end;

end.