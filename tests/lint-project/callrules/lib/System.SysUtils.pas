unit System.SysUtils;

{ A small stand-in for the unit of the RTL. }

interface

type
  TProc = reference to procedure;

  Exception = class(TObject)
  public
    constructor Create(const AMessage: string);
  end;

function StrPLCopy: Integer;

implementation

function StrPLCopy: Integer;
begin
  Result := 0;
end;

constructor Exception.Create(const AMessage: string);
begin
end;

end.
