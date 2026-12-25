unit uHides;

interface

uses
  System.Classes, NewOle;

type
  TPart = class(TComponent, IStorageLike)
  public
    function Commit: Integer;
    procedure Loaded; // HIT
  end;

implementation

function TPart.Commit: Integer;
begin
  Result := 0;
end;

procedure TPart.Loaded;
begin
  Commit;
end;

end.
