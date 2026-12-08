program McpIntfProg;

{ v167 AUTOFIX-FIX harness: builds tests\fixtures\v167\AUTOFIXFIX\cases\missing-const-param\intfimpl.pas
  and calls both implementations through the interface. Expected output: hello x / HELLO x. }

{$APPTYPE CONSOLE}

uses
  intfimpl;

var
  G: IGreeter;

begin
  G := TGreeter.Create;
  Writeln(G.Greet('x'));
  G := TLoudGreeter.Create;
  Writeln(G.Greet('x'));
end.
