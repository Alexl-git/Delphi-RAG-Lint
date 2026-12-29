unit Pieces;

interface

uses
  Helpers;

procedure Take(const AParts: TArray<string>); overload;
procedure Take(AParts: Helpers.TArray); overload;
function PartsOf(const AText: string): TArray<string>;
procedure Run(const AText: string);

implementation

procedure Take(const AParts: TArray<string>);
begin
end;

procedure Take(AParts: Helpers.TArray);
begin
end;

function PartsOf(const AText: string): TArray<string>;
begin
  Result:= [AText];
end;

procedure Run(const AText: string);
var
  Written: TArray<string>;
  Own: Helpers.TArray;
begin
  var Parts:= PartsOf(AText);
  Take(Parts);
  Take(Written);
  Take(Own);
end;

end.
