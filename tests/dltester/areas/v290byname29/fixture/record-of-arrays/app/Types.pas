unit Types;

interface

type
  TBag = record
    Items: TArray<Integer>;
  end;

procedure Print(ABag: TBag);

implementation

procedure Print(ABag: TBag);
begin
  Writeln(Length(ABag.Items));
end;

end.
