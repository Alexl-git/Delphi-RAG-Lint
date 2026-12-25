unit uShadow;

interface

type
  TGrant = class
  private
    Name: string;
  public
    class function Make(const pText: string): TGrant;
    procedure Fill(const pText: string);
  end;

implementation

class function TGrant.Make(const pText: string): TGrant;
var
  Name: string;
begin
  Name := pText;
  Result := TGrant.Create;
  Result.Name := Name;
end;

procedure TGrant.Fill(const pText: string);
var
  Name: string; // HIT
begin
  Name := pText;
  Self.Name := Name;
end;

end.
