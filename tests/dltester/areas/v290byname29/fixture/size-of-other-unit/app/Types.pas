unit Types;

interface

uses
  System.Classes;

function LockOf(ALines: TStringList): TArray<Boolean>;

implementation

function LockOf(ALines: TStringList): TArray<Boolean>;
begin
  SetLength(Result, ALines.Count);
end;

end.
