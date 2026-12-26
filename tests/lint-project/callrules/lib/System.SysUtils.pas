unit System.SysUtils;

{ A small stand-in for the unit of the RTL. }

interface

type
  TProc = reference to procedure;

  Exception = class(TObject)
  public
    constructor Create(const AMessage: string);
  end;

implementation

constructor Exception.Create(const AMessage: string);
begin
end;

end.
