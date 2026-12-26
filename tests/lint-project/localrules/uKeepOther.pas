unit uKeepOther;

{ Does not use uKeep: its SameNameElsewhere is another name. }

interface

const
  LocalOnly = 5; // HERE

procedure UseOther;

implementation

function SameNameElsewhere: Integer;
begin
  Result:= LocalOnly;
end;

procedure UseOther;
begin
  Writeln(SameNameElsewhere);
end;

end.
