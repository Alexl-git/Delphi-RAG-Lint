unit Legacy;

{ The legacy enum with a hand-written helper (stands for MSCTYPES.PAS TTktVerd): the generator must skip it. }

interface

type
  TTktVerd = (TktVerd_Undefined, TktVerd_Ok, TktVerd_Bad);

  TTktVerdHelper = record helper for TTktVerd
    class function FromByte(const AST: Byte): TTktVerd; static;
    function ToByte: Byte;
  end;

implementation

class function TTktVerdHelper.FromByte(const AST: Byte): TTktVerd;
begin
  if AST <= Ord(High(TTktVerd)) then Result:= TTktVerd(AST) else Result:= TktVerd_Undefined;
end;

function TTktVerdHelper.ToByte: Byte;
begin
  Result:= Byte(Ord(Self));
end;

end.
