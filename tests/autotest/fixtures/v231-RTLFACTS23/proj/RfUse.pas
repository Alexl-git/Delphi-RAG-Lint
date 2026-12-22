unit RfUse;

{ Project side of DLTester DLT.V231rtlfacts23.LibFacts: three fetch-shaped or flag routines,
  each calling one RfLib routine, and one short-circuit caller of each. }

interface

uses
  RfLib;

function Fetch(const AKey: string; out AValue: Integer): Boolean;
function Poke: Boolean;
function Indirect(AObj: TRfBase; out AValue: Integer): Boolean;
function CheckFetch(AFlag: Boolean; const AKey: string): Boolean;
function CheckPoke(AFlag: Boolean): Boolean;
function CheckIndirect(AFlag: Boolean; AObj: TRfBase): Boolean;

implementation

function Fetch(const AKey: string; out AValue: Integer): Boolean;
begin
  AValue := PureLen(AKey);
  Result := AValue > 0;
end;

function Poke: Boolean;
begin
  BumpRf();
  Result := True;
end;

function Indirect(AObj: TRfBase; out AValue: Integer): Boolean;
begin
  AValue := ViaVirt(AObj);
  Result := AValue > 0;
end;

function CheckFetch(AFlag: Boolean; const AKey: string): Boolean;
var
  V: Integer;
begin
  Result := AFlag and Fetch(AKey, V);
end;

function CheckPoke(AFlag: Boolean): Boolean;
begin
  Result := AFlag and Poke();
end;

function CheckIndirect(AFlag: Boolean; AObj: TRfBase): Boolean;
var
  V: Integer;
begin
  Result := AFlag and Indirect(AObj, V);
end;

end.