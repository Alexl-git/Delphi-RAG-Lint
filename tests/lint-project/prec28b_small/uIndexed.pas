unit uIndexed;

{ unused-parameter: the number an index property hands to its accessors (PREC28-B). }

interface

type
  TMatch = class
  private
    FName: string;
    function GetName(AIndex: Integer): string;
    procedure SetName(AIndex: Integer; const AValue: string);
    procedure Rename(AIndex: Integer; const AValue: string);
  public
    property Trader: string index 1 read GetName write SetName;
    property Title: string read FName;
    procedure Swap;
  end;

implementation

function TMatch.GetName(AIndex: Integer): string;
begin
  Result := FName;
end;

procedure TMatch.SetName(AIndex: Integer; const AValue: string);
begin
  FName := AValue;
end;

procedure TMatch.Rename(AIndex: Integer; const AValue: string); // HIT
begin
  FName := AValue;
end;

procedure TMatch.Swap;
begin
  Rename(1, Trader + '!');
end;

end.
