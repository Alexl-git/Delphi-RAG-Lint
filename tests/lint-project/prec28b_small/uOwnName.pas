unit uOwnName;

{ property-references-itself: a record field of the same name inside a with, a setter that refuses once (PREC28-B). }

interface

type
  TResource = record
    Handle: Integer;
  end;

  TPen = class
  private
    FResource: TResource;
    FActive: Boolean;
    FWidth: Integer;
    function GetHandle: Integer;
    procedure SetActive(AValue: Boolean);
    procedure SetWidth(AValue: Integer);
  public
    property Handle: Integer read GetHandle;
    property Active: Boolean read FActive write SetActive;
    property Width: Integer read FWidth write SetWidth;
  end;

implementation

function TPen.GetHandle: Integer;
begin
  with FResource do
  begin
    if Handle = 0 then
      Handle := 1;
    Result := Handle;
  end;
end;

procedure TPen.SetActive(AValue: Boolean);
begin
  FActive := AValue;
  if AValue and (FWidth = 0) then
    Active := False;
end;

procedure TPen.SetWidth(AValue: Integer);
begin
  if AValue > 0 then
    Width := AValue; // HIT
end;

end.
