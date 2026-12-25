unit LibStore;

{ Library half of the fetch fixture: a store whose Purge is virtual, so the index cannot tell what it does. }

interface

type
  TLibStore = class
  public
    Size: Integer;
    procedure Free; virtual;
    function Purge(const AName: string): Integer; virtual;
  end;

function OpenStore: TLibStore;

implementation

procedure TLibStore.Free;
begin
  Destroy;
end;

function TLibStore.Purge(const AName: string): Integer;
begin
  Result:= Length(AName);
end;

function OpenStore: TLibStore;
begin
  Result:= TLibStore.Create;
end;

end.
