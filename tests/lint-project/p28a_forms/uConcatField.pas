unit uConcatField;

interface

type
  TTally = class
  private
    FTotal, FCount: Integer;
    FText: string;
    FOther: TOutside;
  public
    procedure AddAll(const pValues: TArray<Integer>; const pNames: TArray<string>);
    procedure Shadow(const pNames: TArray<string>);
  end;

  TNames = class
  private
    FCount: string;
  public
    procedure AddAll(const pNames: TArray<string>);
  end;

implementation

procedure TTally.AddAll(const pValues: TArray<Integer>; const pNames: TArray<string>);
var
  Value: Integer;
  Name: string;
begin
  for Value in pValues do
  begin
    FTotal := FTotal + Value;
    FCount := FCount + Value;
  end;
  for Name in pNames do
    FText := FText + Name; // HIT
end;

procedure TTally.Shadow(const pNames: TArray<string>);
var
  Name, FTotal: string;
begin
  for Name in pNames do
    FTotal := FTotal + Name; // HIT
  Writeln(FTotal);
end;

procedure TNames.AddAll(const pNames: TArray<string>);
var
  Name: string;
begin
  for Name in pNames do
    FCount := FCount + Name; // HIT
end;

end.
