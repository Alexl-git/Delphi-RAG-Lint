unit Stranger;

interface

function BlockSize(pBlock: Pointer): TObject;

implementation

function BlockSize(pBlock: Pointer): TObject;
begin
  Result:= TObject(pBlock);
end;

end.
