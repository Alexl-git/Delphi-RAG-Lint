unit BMain;

{ Bare names in a method: a member that is not visible here is passed over. }

interface

uses
  BLib;

type
  TLocal = class
  private
    function NearPriv: string;
  strict private
    function NearStrict: string;
  end;

  TKid = class(TBase)
    procedure Run;
  end;

  TGrandKid = class(TMiddle)
    procedure Run;
  end;

  TNear = class(TLocal)
    procedure Run;
  end;

  TBaseHelper = class helper for TBase
    procedure RunHelper;
  end;

  TLocalHelper = class helper for TLocal
    procedure RunHelper;
  end;

function Priv: string;
function Both: string;
function Strict: string;
function Prot: string;
function Publ: string;
function NearPriv: string;
function NearStrict: string;

implementation

function Priv: string;
begin
  Result:= 'BMain.Priv';
end;

function Both: string;
begin
  Result:= 'BMain.Both';
end;

function Strict: string;
begin
  Result:= 'BMain.Strict';
end;

function Prot: string;
begin
  Result:= 'BMain.Prot';
end;

function Publ: string;
begin
  Result:= 'BMain.Publ';
end;

function NearPriv: string;
begin
  Result:= 'BMain.NearPriv';
end;

function NearStrict: string;
begin
  Result:= 'BMain.NearStrict';
end;

function TLocal.NearPriv: string;
begin
  Result:= 'BMain.TLocal.NearPriv';
end;

function TLocal.NearStrict: string;
begin
  Result:= 'BMain.TLocal.NearStrict';
end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure TKid.Run;
begin
  P('kid-priv', Priv);
  P('kid-both', Both());
  P('kid-strict', Strict);
  P('kid-prot', Prot);
  P('kid-publ', Publ);
end;

procedure TGrandKid.Run;
begin
  P('grand-priv', Priv);
  P('grand-publ', Publ);
  P('grand-prot', Prot());
end;

procedure TNear.Run;
begin
  P('near-priv', NearPriv);
  P('near-strict', NearStrict);
end;

procedure TBaseHelper.RunHelper;
begin
  P('helper-priv', Priv);
  P('helper-strict', Strict);
  P('helper-prot', Prot);
  P('helper-publ', Publ);
end;

procedure TLocalHelper.RunHelper;
begin
  P('localhelper-priv', NearPriv);
  P('localhelper-strict', NearStrict);
end;

end.