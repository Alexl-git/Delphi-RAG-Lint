unit uKeep;

{ The fixture of `drag-lint code-list`. The marks at the end of a line, parted by ;;, are what a list says: LIST <list> <name>, or
  NOT <list> <name> for a name the list must leave out. }

interface

uses
  System.SysUtils;

{$DEFINE FASTPATH} // LIST conditionals FASTPATH
{$DEFINE NEVERASKED} // LIST conditionals NEVERASKED

const
  OWN_LIMIT = 12; // LIST own-unit OWN_LIMIT
  SHARED_LIMIT = 20; // NOT own-unit SHARED_LIMIT
  SIZE_IN_TYPE = 4; // NOT own-unit SIZE_IN_TYPE
  NEVER_USED = 7; // NOT own-unit NEVER_USED
  TITLE_TEXT = 'Orders of the day'; // LIST literals Orders of the day ;; LIST own-unit TITLE_TEXT

resourcestring
  SGreeting = 'Good morning'; // LIST literals Good morning ;; LIST own-unit SGreeting

type
  TOwnState = (osIdle, osBusy); // LIST own-unit TOwnState
  TSeenState = (ssOpen, ssClosed); // NOT own-unit TSeenState
  TBuffer = array[0..SIZE_IN_TYPE] of Byte; // LIST used-outside TBuffer

  IRun = interface
    ['{5D5B5A3C-7B0B-4C39-9A0B-2D3E1E0F7A11}']
    procedure Refill(var pCount: Integer);
  end;

  TNamed = record
    Size: Integer;
    Caption: string;
  end;
  TOuter = record
    Inner: TNamed;
  end;
  TSpot = record
    X, Y: Integer;
  end;
  TParts = TArray<string>;
  TCells = array[0..1] of string;

  TRunner = class(TInterfacedObject, IRun) // NOT own-unit TRunner
  public
    procedure Refill(var pCount: Integer); // NOT var-params TRunner.Refill
    procedure Load(var pCount: Integer); virtual; // NOT var-params TRunner.Load
    procedure Store(var pCount: Integer); // LIST var-params TRunner.Store
    procedure OldName; deprecated 'use Store'; // LIST marked TRunner.OldName
  end;

  TCountEvent = procedure(var pCount: Integer) of object;

function OwnHelper(pValue: Integer): Integer; // LIST own-unit OwnHelper
function SharedHelper(pValue: Integer): Integer; // LIST used-outside SharedHelper
procedure Twice; // LIST duplicate-names Twice
procedure Plain; platform; // LIST marked Plain
procedure FillWhole(var pText: string); // LIST var-params FillWhole
procedure FillNamed(var pRow: TNamed); // LIST var-params FillNamed
procedure FillOuter(var pRow: TOuter); // LIST var-params FillOuter
procedure FillRun(var pRun: IRun); // LIST var-params FillRun
procedure FillParts(var pParts: TParts); // LIST var-params FillParts
procedure FillCells(var pCells: TCells); // LIST var-params FillCells
procedure FillAny(var pAny: Variant); // LIST var-params FillAny
procedure FillSpot(var pSpot: TSpot); // LIST var-params FillSpot
procedure FillState(var pState: TSeenState); // LIST var-params FillState
procedure FillRunner(var pRunner: TRunner); // LIST var-params FillRunner
procedure FillForeign(var pRow: TSearchRec); // LIST var-params FillForeign
procedure FillSome(var pText: string; pWhen: Boolean); // NOT var-params FillSome
procedure FillBoth(var pText: string; pWhen: Boolean); // LIST var-params FillBoth
procedure AddOne(var pCount: Integer); // NOT var-params AddOne
procedure ShowOnly(var pCount: Integer); // LIST var-params ShowOnly
procedure FillField(var pRow: TSearchRec); // NOT var-params FillField
procedure FillInside(var pText: string); // NOT var-params FillInside
function Depth(pValue: Integer): Integer; // LIST recursive Depth ;; NOT own-unit Depth
function Ping(pValue: Integer): Integer; // LIST recursive Ping ;; LIST own-unit Ping
function Pong(pValue: Integer): Integer; // LIST recursive Pong ;; LIST own-unit Pong
procedure Straight; // NOT recursive Straight

implementation

procedure Note(const pText: string); // NOT called-once Note
begin
  Writeln(pText);
end;

procedure Lonely; // LIST called-once Lonely
begin
  Note('lonely');
end;

procedure TRunner.Refill(var pCount: Integer);
begin
  pCount := 1;
end;

procedure TRunner.Load(var pCount: Integer);
begin
  pCount := 2;
end;

procedure TRunner.Store(var pCount: Integer);
begin
  pCount := 3;
end;

procedure TRunner.OldName;
begin
  Note('old');
end;

function OwnHelper(pValue: Integer): Integer;
begin
  Result := pValue + OWN_LIMIT;
end;

function SharedHelper(pValue: Integer): Integer;
var
  State: TOwnState;
begin
  State := osIdle;
  if pValue > OWN_LIMIT then State := osBusy;
  Result := OwnHelper(pValue) + Ord(State);
end;

procedure Twice;
begin
  Note('Twice here');
end;

procedure Plain;
begin
  Note(TITLE_TEXT);
end;

procedure FillWhole(var pText: string);
begin
  pText := SGreeting;
  if Length(pText) > OWN_LIMIT then pText := '';
end;

procedure FillNamed(var pRow: TNamed);
begin
  pRow := Default(TNamed);
end;

procedure FillOuter(var pRow: TOuter);
begin
  pRow := Default(TOuter);
end;

procedure FillRun(var pRun: IRun);
begin
  pRun := nil;
end;

procedure FillParts(var pParts: TParts);
begin
  pParts := nil;
end;

procedure FillCells(var pCells: TCells);
begin
  pCells := Default(TCells);
end;

procedure FillAny(var pAny: Variant);
begin
  pAny := 1;
end;

procedure FillSpot(var pSpot: TSpot);
begin
  pSpot := Default(TSpot);
end;

procedure FillState(var pState: TSeenState);
begin
  pState := ssOpen;
end;

procedure FillRunner(var pRunner: TRunner);
begin
  pRunner := nil;
end;

procedure FillForeign(var pRow: TSearchRec);
begin
  pRow := Default(TSearchRec);
end;

procedure FillSome(var pText: string; pWhen: Boolean);
begin
  if pWhen then pText := 'some';
end;

procedure FillBoth(var pText: string; pWhen: Boolean);
begin
  if pWhen then
    pText := 'yes'
  else
    pText := 'no';
end;

procedure AddOne(var pCount: Integer);
begin
  pCount := pCount + 1;
end;

procedure ShowOnly(var pCount: Integer);
begin
  Writeln(pCount);
end;

procedure FillField(var pRow: TSearchRec);
begin
  pRow.Size := 1;
end;

procedure FillInside(var pText: string);

  procedure Inner;
  begin
    pText := pText + 'x';
  end;

begin
  Inner;
  pText := 'done';
end;

function Depth(pValue: Integer): Integer;
begin
  if pValue < 1 then
    Result := 0
  else
    Result := Depth(pValue - 1) + 1;
end;

function Ping(pValue: Integer): Integer;
begin
  if pValue < 1 then
    Result := 0
  else
    Result := Pong(pValue - 1);
end;

function Pong(pValue: Integer): Integer;
begin
  Result := Ping(pValue div 2);
end;

procedure Straight;
begin
  Lonely;
  {$IFDEF FASTPATH}
  Note('fast');
  {$ENDIF}
  {$IFDEF MISSPELT} // LIST conditionals MISSPELT
  Note('never');
  {$ENDIF}
end;

end.