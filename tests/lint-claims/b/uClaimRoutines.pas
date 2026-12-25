unit uClaimRoutines;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

type
  TMode = (mdRead, mdWrite, mdBoth);
  TPlanId = type Integer;
  TStoreId = Integer; //~G:type-alias
  TTitle = string; //~G:type-alias
  TOwnId = type Integer; //~N:type-alias
  TSubId = TStoreId; //~V:type-alias
  TOldStyle = object //~T:object-type
    Size: Integer;
  end;
  TOldChild = object(TOldStyle) //~V:object-type
    procedure Grow;
  end;
  TNewStyle = record //~N:object-type
    Size: Integer;
  end;

function OneWay(pCount: Integer): Integer;
function ByCase(pMode: TMode): Integer;
function Never(pCount: Integer): Integer;
function OnlyInTry(const pText: string): Integer;
function AlwaysSet(pCount: Integer): Integer;
procedure OutSome(pCount: Integer; out pTotal: Integer);
procedure OutNever(out pText: string);
procedure OutAlways(out pTotal: Integer);
function OldName(pCount: Integer): Integer;
function OldTwice(pCount: Integer): Integer;
function NewName(pCount: Integer): Integer;
procedure Defaults(pA: Integer; pB: Integer = 1; pC: Integer = 2; pD: Integer = 3; pE: Integer = 4); //~T:many-defaults
procedure NoDefaults(pA, pB: Integer); //~N:many-defaults
procedure ManyParams(pA, pB, pC: Integer; const pD, pE: string; pF, pG, pH: Boolean);
function ManyVars(var pA, pB, pC, pD: Integer; out pE, pF, pG, pH, pI: Integer): Boolean;
procedure SevenParams(pA, pB, pC, pD, pE, pF, pG: Integer);
procedure Fatal(const pText: string); noreturn;
procedure MayReturn(pCount: Integer); noreturn;
procedure AfterFatal;
procedure NotDeclared(const pText: string);
procedure Unused(pCount: Integer);
procedure Outer;
procedure ManyNested;

implementation

uses
  System.SysUtils;

procedure TOldChild.Grow;
begin
  Inc(Size);
end;

function OneWay(pCount: Integer): Integer; //~T:result-not-set
begin
  if pCount > 0 then
    Result:= pCount * 2;
end;

function ByCase(pMode: TMode): Integer; //~V:result-not-set
begin
  case pMode of
    mdRead: Result:= 1;
    mdWrite: Result:= 2;
  end;
end;

function ByCaseInt(pMode: Integer): Integer; //~V:result-not-set
begin
  case pMode of
    1: Result:= 5;
    2: Result:= 6;
  end;
end;

function Never(pCount: Integer): Integer; //~V:result-not-set
begin
  if pCount > 3 then
    OutNever(PString(nil)^);
end;

function OnlyInTry(const pText: string): Integer; //~V:result-not-set
begin
  try
    Result:= StrToInt(pText);
  except
    on E: EConvertError do
      Unused(1);
  end;
end;

function AlwaysSet(pCount: Integer): Integer; //~N:result-not-set
begin
  if pCount > 1 then
    Exit(4);
  if pCount < 0 then
    raise EArgumentException.Create('negative');
  Result:= 3;
end;

procedure OutSome(pCount: Integer; out pTotal: Integer); //~T:out-not-set
begin
  if pCount > 1 then
    pTotal:= pCount;
end;

procedure OutNever(out pText: string);
begin
  Unused(1);
end;

procedure OutFlag(pCount: Integer; out pFound: Boolean); //~V:out-not-set
begin
  if pCount = 0 then
    Exit;
  pFound:= True;
end;

function OutTry(pCount: Integer; out pTotal: Integer): Boolean; //~G:out-not-set
begin
  Result:= pCount > 0;
  if not Result then
    Exit(False);
  pTotal:= 1;
end;

procedure OutAlways(out pTotal: Integer); //~N:out-not-set
begin
  pTotal:= 0;
  Unused(1);
end;

function OldName(pCount: Integer): Integer;
begin
  OldName:= pCount + 1; //~T:old-result
end;

function OldTwice(pCount: Integer): Integer;
begin
  if pCount > 1 then
    OldTwice:= 1 //~V:old-result
  else
    OLDTWICE:= 2; //~V:old-result
end;

function NewName(pCount: Integer): Integer;
begin
  Result:= pCount + 1; //~N:old-result
end;

procedure Defaults(pA: Integer; pB: Integer; pC: Integer; pD: Integer; pE: Integer);
begin
  Unused(pA + pB + pC + pD + pE);
end;

procedure NoDefaults(pA, pB: Integer);
begin
  Unused(pA + pB);
end;

procedure ManyParams(pA, pB, pC: Integer; const pD, pE: string; pF, pG, pH: Boolean); //~T:many-params
begin
  if pF and pG and pH then
    Unused(pA + pB + pC + Length(pD) + Length(pE));
end;

function ManyVars(var pA, pB, pC, pD: Integer; out pE, pF, pG, pH, pI: Integer): Boolean; //~V:many-params
begin
  pE:= pA; pF:= pB; pG:= pC; pH:= pD; pI:= 0;
  Result:= True;
end;

procedure SevenParams(pA, pB, pC, pD, pE, pF, pG: Integer); //~N:many-params
begin
  Unused(pA + pB + pC + pD + pE + pF + pG);
end;

procedure Fatal(const pText: string); //~N:noreturn
begin
  raise EArgumentException.Create(pText);
end;

procedure MayReturn(pCount: Integer); //~T*:noreturn
begin
  if pCount > 1 then
    raise EArgumentException.Create('many');
end;

procedure AfterFatal;
begin
  Fatal('x');
  Unused(3); //~V*:noreturn
end;

procedure NotDeclared(const pText: string); //~V#:noreturn
begin
  raise EArgumentException.Create(pText);
end;

procedure Unused(pCount: Integer);
var
  Spare: Integer; //~T:unused-local
  First, Second: string; //~V:unused-local
  Used: Integer; //~N:unused-local
begin
  var Inline1: Integer; //~G:unused-local
  First:= 'x';
  Used:= pCount;
  if Used > Length(First) then
    Outer;
end;

procedure Outer; //~N:nesting-depth

  procedure One;

    procedure Two;

      procedure Three; //~T:nesting-depth
      begin
        Unused(3);
      end;

    begin
      Three;
    end;

  begin
    Two;
  end;

begin
  One;
end;

procedure ManyNested; //~T:many-nested

  procedure N1; begin Unused(1); end;
  procedure N2; begin Unused(2); end;
  procedure N3; begin Unused(3); end;
  procedure N4; begin Unused(4); end;
  procedure N5; begin Unused(5); end;
  procedure N6; begin Unused(6); end;
  function N7: Integer; begin Result:= 7; end;

begin
  N1; N2; N3; N4; N5; N6;
  Unused(N7);
end;

procedure FewNested; //~N:many-nested

  procedure N1; begin Unused(1); end;

begin
  N1;
end;

end.
