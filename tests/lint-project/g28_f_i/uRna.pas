unit uRna;

interface

type
  TData = class
  public
    Count: Integer;
    Total: Integer; // HIT read-never-assigned
  end;

  THolder = record
    Value: Integer;
  end;

var
  OnProgress: procedure(AStep: Integer) = nil;

procedure Work(AItem: TObject);

implementation

var
  FName: array[0..63] of Char; // HIT read-never-assigned
  FRec: THolder; // HIT read-never-assigned
  ZeroOffset: Integer; // HIT read-never-assigned
  RetryLimit: Integer; // HIT read-never-assigned
  EmptyCount: Integer; // HIT read-never-assigned

procedure Show(const AText: string);
begin
  if AText = '' then Exit;
end;

procedure Work(AItem: TObject);
var
  N: Integer;
begin
  Show(FName);
  N := 0;
  AItem := TData.Create;
  with FRec do
    N := N + Value;
  if ZeroOffset > 0 then Inc(N);
  if RetryLimit > 0 then Inc(N);
  if EmptyCount > 0 then Inc(N);
  if TData(AItem).Total > N then
    OnProgress(1);
end;

end.
