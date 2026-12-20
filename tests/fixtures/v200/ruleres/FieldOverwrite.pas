unit FieldOverwrite;

interface

type
  TStore = class
  private
    FCount: Integer;
  public
    procedure Load;
    property Count: Integer read FCount;
  end;

  IThing = interface
    procedure Go;
  end;

  TThing = class(TInterfacedObject, IThing)
    procedure Go;
  end;

  TBox = class
  private
    FOwned: TStore;
    FTwice: TStore;
    FLoop: TStore;
    FReload: TStore;
    FBranch: TStore;
    FFreed: TStore;
    FNiled: TStore;
    FTested: TStore;
    FPaired: TStore;
    FOnce: TStore;
    FThing: IThing;
    FHanded: TStore;
    FList: array of TStore;
    FLazy: TStore;
    FPathFreed: TStore;
    FSwapped: TStore;
    FAliased: TStore;
    FRetry: TStore;
    FNotes: TStore;
    FCleared: TStore;
    procedure Reload;
    procedure Take(AStore: TStore);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Reset;
    procedure Twice;
    procedure InLoop;
    procedure Refresh;
    procedure Branch(AFlag: Boolean);
    procedure Freed;
    procedure Niled;
    procedure Tested;
    procedure Start;
    procedure Stop;
    procedure Once;
    procedure Things;
    procedure Handed;
    procedure Lazy;
    procedure PathFreed(AFlag: Boolean);
    procedure Swapped;
    procedure Retry;
    property Aliased: TStore read FAliased;
    procedure UseAlias;
    function MakeStore: TStore;
    procedure ShowNotes;
    procedure SetNotes(AValue: TStore);
    procedure Clear;
    procedure SetCleared(AValue: TStore);
  end;

implementation

uses
  System.SysUtils;

procedure TStore.Load;
begin
  Inc(FCount);
end;

procedure TThing.Go;
begin
end;

constructor TBox.Create;
begin
  inherited Create;
  FOwned := TStore.Create;
  FFreed := TStore.Create;
  FNiled := TStore.Create;
  FTested := TStore.Create;
  FPaired := TStore.Create;
  FPathFreed := TStore.Create;
  FSwapped := TStore.Create;
  FThing := TThing.Create;
  FAliased := TStore.Create;
  FNotes := TStore.Create;
  FCleared := TStore.Create;
  Reload;
end;

destructor TBox.Destroy;
begin
  FOwned.Free;
  FTwice.Free;
  FLoop.Free;
  FReload.Free;
  FBranch.Free;
  FFreed.Free;
  FNiled.Free;
  FTested.Free;
  FPaired.Free;
  FOnce.Free;
  FLazy.Free;
  FPathFreed.Free;
  FSwapped.Free;
  FAliased.Free;
  FRetry.Free;
  FNotes.Free;
  FCleared.Free;
  inherited Destroy;
end;

procedure TBox.Reload;
begin
  FReload := TStore.Create; // FIRE field-object-overwritten
  FReload.Load;
end;

procedure TBox.Take(AStore: TStore);
begin
  AStore.Load;
end;

procedure TBox.Refresh;
begin
  Reload;
end;

procedure TBox.Reset;
begin
  FOwned.Load;
  FOwned := TStore.Create; // FIRE field-object-overwritten
end;

procedure TBox.Twice;
begin
  FTwice.Free;
  FTwice := TStore.Create; // NEAR-MISS freed first
  FTwice.Load;
  Self.FTwice := MakeStore; // FIRE field-object-overwritten
end;

procedure TBox.InLoop;
var
  I: Integer;
begin
  FreeAndNil(FLoop);
  for I := 1 to 3 do
  begin
    FLoop := TStore.Create; // FIRE field-object-overwritten
    FLoop.Load;
  end;
end;

procedure TBox.Branch(AFlag: Boolean);
begin
  FreeAndNil(FBranch);
  if AFlag then FBranch := TStore.Create; // NEAR-MISS provably nil here
  FBranch := TStore.Create; // FIRE field-object-overwritten
end;

procedure TBox.Freed;
begin
  FreeAndNil(FFreed);
  FFreed := TStore.Create; // NEAR-MISS freed on every path
end;

procedure TBox.Niled;
var
  LOld: TStore;
begin
  LOld := FNiled;
  FNiled := TStore.Create; // NEAR-MISS the old object was saved
  LOld.Free;
end;

procedure TBox.Tested;
begin
  if not Assigned(FTested) then
    FTested := TStore.Create; // NEAR-MISS tested for nil
end;

procedure TBox.Stop;
begin
  FPaired.Free;
end;

procedure TBox.Start;
begin
  FPaired := TStore.Create; // NEAR-MISS another method frees it
end;

procedure TBox.Once;
begin
  FOnce := TStore.Create; // NEAR-MISS nothing proves an earlier object
end;

procedure TBox.Things;
begin
  FThing := TThing.Create; // NEAR-MISS an interface field
  FThing := TThing.Create; // NEAR-MISS an interface field
end;

procedure TBox.Handed;
begin
  FHanded := TStore.Create;
  SetLength(FList, Length(FList) + 1);
  FList[High(FList)] := FHanded;
  FHanded := TStore.Create; // NEAR-MISS the list holds the first one
end;

procedure TBox.Lazy;
begin
  if FLazy <> nil then Exit;
  FLazy := TStore.Create; // NEAR-MISS lazy creation
end;

procedure TBox.PathFreed(AFlag: Boolean);
begin
  if AFlag then FPathFreed.Free;
  FPathFreed := TStore.Create; // NEAR-MISS released on one path, undecidable
end;

procedure TBox.Swapped;
begin
  Take(FSwapped);
  FSwapped := TStore.Create; // NEAR-MISS handed to a call before
end;

procedure TBox.Retry;
var
  LDone: Boolean;
begin
  FreeAndNil(FRetry);
  LDone := False;
  while not LDone do
    try
      FRetry := TStore.Create; // NEAR-MISS the retry only follows a failed constructor
      LDone := True;
    except
      on E: Exception do LDone := False;
    end;
end;

procedure TBox.UseAlias;
begin
  Aliased.Load;
  Take(Aliased);
  FAliased := TStore.Create; // NEAR-MISS the property handed it on
end;

function TBox.MakeStore: TStore;
begin
  Result := TStore.Create;
end;

procedure TBox.ShowNotes;
begin
  Take(FNotes);
end;

procedure TBox.SetNotes(AValue: TStore);
begin
  FNotes := AValue; // FIRE field-object-overwritten
end;

procedure TBox.Clear;
begin
  FreeAndNil(FCleared);
end;

procedure TBox.SetCleared(AValue: TStore);
begin
  FCleared := AValue; // NEAR-MISS another method frees it
end;

end.
