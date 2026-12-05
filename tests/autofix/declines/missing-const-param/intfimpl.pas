unit intfimpl;

{ missing-const-param DECLINE (v167 AUTOFIX-FIX): the method implements an
  interface method. Adding const to the class's header (declaration and
  implementation) leaves the interface's `S: string` behind: E2211 "Declaration
  of 'Greet' differs from declaration in interface 'IGreeter'". The heritage
  list may span lines. }

interface

type
  IGreeter = interface
    ['{6D1B2F8E-3C4A-4B7E-9F10-2A5C7E9B1D34}']
    function Greet(S: string): string;
  end;

  TGreeter = class(TInterfacedObject, IGreeter)
  public
    function Greet(S: string): string;
  end;

  TLoudGreeter = class(TInterfacedObject,
    IGreeter)
  public
    function Greet(S: string): string;
  end;

implementation

function TGreeter.Greet(S: string): string;
begin
  Result := 'hello ' + S;
end;

function TLoudGreeter.Greet(S: string): string;
begin
  Result := 'HELLO ' + S;
end;

end.
