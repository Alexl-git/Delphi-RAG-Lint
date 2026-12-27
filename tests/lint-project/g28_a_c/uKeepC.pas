unit uKeepC;

{ The harmless shapes behind the exemptions: each must stay silent. }

interface

uses
  System.Classes;

type
  TPlace = record
    Mask: Integer;
  end;
  TStore = class
  private
    FActive, FDeclined, FOwnsItems: Boolean;
    FPlace: TPlace;
    FList: TStringList;
    function GetMask: Integer;
    procedure SetActive(const Value: Boolean);
    procedure SetOpen(const Value: Boolean);
    procedure SetBusy(const Value: Boolean);
  public
    procedure DoFreeNode(ANode: TObject);
    procedure NodeRelease(ANode: TObject);
    procedure RemoveRecordedNode(ANode: TObject);
    procedure DeleteChild(ANode: TObject);
    procedure Take(AItem: TComponent);
    procedure Give(AItem: TObject; AFreeIt: Boolean);
    property Mask: Integer read GetMask;
    property Active: Boolean read FActive write SetActive;
    property Open: Boolean read FActive write SetOpen;
    property Busy: Boolean read FActive write SetBusy;
  end;

implementation

function TStore.GetMask: Integer;
begin
  with FPlace do
    Result := Mask; // OK property-references-itself
end;

procedure TStore.SetActive(const Value: Boolean);
begin
  if Value and FDeclined then
    Active := False // OK property-references-itself
  else
    FActive := Value;
end;

procedure TStore.SetOpen(const Value: Boolean);
begin
  if FActive = Value then Exit;
  FActive := Value;
  if FList = nil then
    Open := False; // OK property-references-itself
end;

procedure TStore.SetBusy(const Value: Boolean);
begin
  if FDeclined then
  begin
    FDeclined := False;
    Busy := True; // OK property-references-itself
  end;
end;

procedure TStore.DoFreeNode(ANode: TObject);
begin
  ANode.Free; // OK free-of-parameter
end;

procedure TStore.NodeRelease(ANode: TObject);
begin
  ANode.Free; // OK free-of-parameter
end;

procedure TStore.RemoveRecordedNode(ANode: TObject);
begin
  ANode.Free; // OK free-of-parameter
end;

procedure TStore.DeleteChild(ANode: TObject);
begin
  ANode.Free; // OK free-of-parameter
end;

procedure TStore.Take(AItem: TComponent);
begin
  if AItem.Owner = nil then
    AItem.Free; // OK free-of-parameter
end;

procedure TStore.Give(AItem: TObject; AFreeIt: Boolean);
begin
  if AFreeIt then
    AItem.Free; // OK free-of-parameter
  if FOwnsItems then
    AItem.Free; // OK free-of-parameter
end;

end.
