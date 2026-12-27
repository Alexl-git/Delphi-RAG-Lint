unit uProps;

interface

uses System.Classes;
type
  TSw = class
  private
    FList: TStringList;
    function GetCount: Integer;
    procedure SetActive(const Value: Boolean);
    procedure SetBusy(const Value: Boolean);
  public
    property Count: Integer read GetCount;
    property Active: Boolean read FList.Sorted write SetActive;
    property Busy: Boolean write SetBusy;
  end;
implementation
function TSw.GetCount: Integer;
begin
  with FList do
    Result := Self.Count + 1; // HIT property-references-itself
end;
procedure TSw.SetActive(const Value: Boolean);
begin
  if Value then
    Active := True; // HIT property-references-itself
end;
procedure TSw.SetBusy(const Value: Boolean);
begin
  if FList <> nil then
    Busy := False; // HIT property-references-itself
end;

end.
