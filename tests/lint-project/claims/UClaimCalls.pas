unit UClaimCalls;

interface

uses
  System.Generics.Collections;

type
  TCallOpen = class
    Extra: Integer; // HIT field-is-public public-field
    procedure Reset;
  end;

  TCallHelped = class
  private
    FCount: Integer; // OK field-is-public
  public
    procedure Clear;
    procedure Load; virtual;
  end;

  TCallHelper = class helper for TCallHelped
  public
    procedure Clear; // HITX redeclares-ancestor-member member-hides-ancestor-member
    procedure Load; // HITX redeclares-ancestor-member member-hides-ancestor-member
    procedure Store; // OK redeclares-ancestor-member
  end;

procedure DropDates(pStart: TDateTime);
function LineOf(pLines: TDictionary<string, Integer>; const pName: string): Integer;
function PortOf(pPorts: TDictionary<string, Integer>; const pName: string): Integer;

implementation

uses
  System.SysUtils,
  System.DateUtils;

procedure TCallOpen.Reset;
begin
  Extra := 0;
end;

procedure TCallHelped.Clear;
begin
  FCount := 0;
end;

procedure TCallHelped.Load;
begin
  Inc(FCount);
end;

procedure TCallHelper.Clear;
begin
  Writeln('clear');
end;

procedure TCallHelper.Load;
begin
  Writeln('load');
end;

procedure TCallHelper.Store;
begin
  Writeln('store');
end;

procedure DropDates(pStart: TDateTime);
begin
  IncDay(pStart, 1); // HIT function-as-procedure rtl-result-discarded
  IncMonth(pStart); // HIT function-as-procedure rtl-result-discarded
  pStart := IncDay(pStart, 1); // OK function-as-procedure
  Writeln(DateToStr(pStart));
end;

function LineOf(pLines: TDictionary<string, Integer>; const pName: string): Integer;
begin
  Result := -1;
  pLines.TryGetValue(pName, Result); // HIT start-value-lost start-value-lost-in-trygetvalue
end;

function PortOf(pPorts: TDictionary<string, Integer>; const pName: string): Integer;
begin
  if not pPorts.TryGetValue(pName, Result) then // OK start-value-lost
    Result := 80;
end;

end.