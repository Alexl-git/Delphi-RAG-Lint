unit uOwned;

interface

uses
  System.Classes;

type
  TBase = class
  private
    FNames: TStringList;
    FTitles: TStringList;
    FNotes: TStringList;
    FShared: TStringList;
    FMaybe: TStringList;
    FLater: TStringList;
    FReadOnly: TStringList;
    FKept: TStringList;
    FMarks: TStringList;
    FOwnsMaybe: Boolean;
    procedure SetTitles(AValue: TStringList);
    procedure SetNotes(AValue: TStringList);
    procedure SetKept(AValue: TStringList);
    procedure SetMarks(AValue: TStringList);
  public
    constructor Create(AShared: TStringList);
    destructor Destroy; override;
    property Names: TStringList read FNames write FNames; // HIT
    property Titles: TStringList read FTitles write SetTitles;
    { the setter copies }
    property Notes: TStringList read FNotes write SetNotes;
    { somebody else creates it }
    property SharedList: TStringList read FShared write FShared;
    { a flag tells who frees it }
    property Maybe: TStringList read FMaybe write FMaybe;
    { nobody creates it here }
    property Later: TStringList read FLater write FLater;
    property OnlyRead: TStringList read FReadOnly;
    { the setter frees the old one }
    property Kept: TStringList read FKept write SetKept;
    { field-object-overwritten reports the setter }
    property Marks: TStringList read FMarks write SetMarks;
  end;

procedure UseNames(ABase: TBase; AList: TStringList);

implementation

constructor TBase.Create(AShared: TStringList);
begin
  inherited Create;
  FNames := TStringList.Create;
  FTitles := TStringList.Create;
  FNotes := TStringList.Create;
  FReadOnly := TStringList.Create;
  FKept := TStringList.Create;
  FMarks := TStringList.Create;
  FShared := AShared;
  FOwnsMaybe := AShared = nil;
  if FOwnsMaybe then
    FMaybe := TStringList.Create;
end;

destructor TBase.Destroy;
begin
  FNames.Free;
  if Assigned(FTitles) then
    FreeAndNil(FTitles);
  FNotes.Free;
  FReadOnly.Free;
  FKept.Free;
  FMarks.Free;
  FLater.Free;
  if FOwnsMaybe then
    FMaybe.Free;
  inherited Destroy;
end;

procedure TBase.SetTitles(AValue: TStringList);
begin
  if AValue <> FTitles then
    FTitles := AValue; // HIT
end;

procedure TBase.SetNotes(AValue: TStringList);
begin
  FNotes.Assign(AValue);
end;

procedure TBase.SetKept(AValue: TStringList);
begin
  FKept.Free;
  FKept := AValue;
end;

procedure TBase.SetMarks(AValue: TStringList);
begin
  FMarks := AValue; // OLDER
end;

procedure UseNames(ABase: TBase; AList: TStringList);
begin
  ABase.Names := AList;
end;

end.
