unit LibStr;

{ FP170 C3 fixture, LIBRARY unit: the project defines FP170C3, so the CopyMark region makes it a conditional copy.
  Twice reads S.Size through the unit's OWN string helper -- visible here whatever the program lists. }

interface

type
  TStrHelp = record helper for string
  private
    function GetSize: Integer;
  public
    property Size: Integer read GetSize;
  end;

function Twice(const S: string): Integer;
{$IFDEF FP170C3}
const CopyMark = 1;
{$ENDIF}

implementation

function TStrHelp.GetSize: Integer;
begin
  Result:= System.Length(Self);
end;

function Twice(const S: string): Integer;
begin
  Result:= S.Size * 2;
end;

end.