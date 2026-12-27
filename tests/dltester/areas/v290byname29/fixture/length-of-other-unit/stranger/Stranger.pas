unit Stranger;

interface

function Captions: TArray<string>;

implementation

function Captions: TArray<string>;
begin
  SetLength(Result, Random(9));
end;

end.
