unit uColumns;

interface

type
  TField = class
  public
    AsString: string;
  end;

  TDataSet = class
  public
    Eof: Boolean;
    function FieldByName(const pName: string): TField;
    procedure Next;
  end;

procedure CopyColumns(pData: TDataSet; const pNames: TArray<string>);
procedure ShowNames(pData: TDataSet);

implementation

function TDataSet.FieldByName(const pName: string): TField;
begin
  Result := nil;
end;

procedure TDataSet.Next;
begin
  Eof := True;
end;

procedure CopyColumns(pData: TDataSet; const pNames: TArray<string>);
var
  I: Integer;
begin
  for I := 0 to High(pNames) do
    Writeln(pData.FieldByName(pNames[I]).AsString);
end;

procedure ShowNames(pData: TDataSet);
begin
  while not pData.Eof do
  begin
    Writeln(pData.FieldByName('NAME').AsString); // HIT
    pData.Next;
  end;
end;

end.
