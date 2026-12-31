unit uFlag;

{ FALSE318B: boolean-flag-parameter. A line marked HIT is a true finding, every other parameter here carries data. }

interface

type
  TSwitch = class
  private
    FOn: Boolean;
    procedure SetOn(AValue: Boolean);
  public
    procedure SetState(AValue: Boolean);
    property IsOn: Boolean read FOn write SetOn;
  end;

  TNoProperty = class
    procedure SetOn(AValue: Boolean);
  end;

procedure SendOne(var AOk: Boolean; AValue: Integer);
procedure SendTwo(var AOk: Boolean; AValue: Integer);
procedure Report(var AFull: Boolean);
procedure Keep(ANew: Boolean);
procedure Compared(AWanted: Boolean);
procedure LookUp(const AName: string; AExact: Boolean);
procedure Mixed(const AName: string; AExact: Boolean);

implementation

var
  GCount: Integer;
  GKept : Boolean;
  GTable: array[Boolean] of Integer;

function WriteValue(AValue: Integer): Boolean;
begin
  GCount:= GCount + AValue;
  Result:= GCount > 0;
end;

function Found(const AName: string; AExact: Boolean): Boolean;
begin
  Result:= (AName <> '') and AExact;
end;

procedure TSwitch.SetOn(AValue: Boolean);
begin
  FOn:= AValue;
  if AValue then GCount:= 0;
end;

procedure TSwitch.SetState(AValue: Boolean); // HIT boolean-flag-parameter
begin
  if AValue then GCount:= 1 else GKept:= FOn;
end;

procedure TNoProperty.SetOn(AValue: Boolean); // HIT boolean-flag-parameter
begin
  if AValue then GCount:= 1 else GCount:= 2;
end;

procedure SendOne(var AOk: Boolean; AValue: Integer);
begin
  if AOk then AOk:= WriteValue(AValue);
end;

procedure SendTwo(var AOk: Boolean; AValue: Integer);
begin
  SendOne(AOk, AValue);
  if AOk then SendOne(AOk, AValue + 1);
end;

procedure Report(var AFull: Boolean); // HIT boolean-flag-parameter
begin
  if AFull then GCount:= 1 else GCount:= 2;
end;

procedure Keep(ANew: Boolean);
begin
  if ANew <> GKept then
  begin
    GKept:= ANew;
    GCount:= GCount + 1;
  end;
end;

procedure Compared(AWanted: Boolean); // HIT boolean-flag-parameter
begin
  if AWanted = True then GCount:= 1 else GCount:= 2;
end;

procedure LookUp(const AName: string; AExact: Boolean);
begin
  if Found(AName, AExact) or (GTable[AExact] > 0) then GCount:= GCount + 1;
end;

procedure Mixed(const AName: string; AExact: Boolean); // HIT boolean-flag-parameter
begin
  if AExact and Found(AName, AExact) then GCount:= GCount + 1;
end;

end.
