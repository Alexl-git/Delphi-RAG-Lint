unit uNullConst;

interface

const
  EXECUTE = 'execute';
  NULL    = 'null';

type
  TIds = record
  public
    const Null = '0000';
  end;
  TCodes = class
  const
    { the code of nothing }
    Null = 0;
    Last = 9;
  end;

function IsEmpty(const pValue: Variant): Boolean;

implementation

uses
  System.Variants;

function IsEmpty(const pValue: Variant): Boolean;
begin
  Result:= pValue = Null; // HIT
  if Null = pValue then Result:= True; // HIT
end;

end.