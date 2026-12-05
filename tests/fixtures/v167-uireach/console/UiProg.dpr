program UiProg;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, Vcl.Dialogs, UReach, UStart;

var
  I: IGreeter;
  B: TBase;
  O: TOther;
  Dv: TDerived;
  D: TDeep;
  F: TFoo;
  V: Integer;

procedure LocalRun;
begin
  F.Run;
end;

begin
  I:= TGreeter.Create;
  I.Greet;  // REACH ui-call-reachable-in-console-or-service
  B:= TDerived.Create;
  B.Run;  // REACH ui-call-reachable-in-console-or-service
  O:= TOther.Create;
  O.Run;
  Dv:= TDerived.Create;
  Dv.Run;  // HOST ui-call-in-console-or-service
  D:= TDeep.Create;
  D.D1;  // REACH ui-call-reachable-in-console-or-service
  F:= TFoo.Create;
  V:= F.Value;  // HOST ui-call-in-console-or-service
  F.Run;  // HOST ui-call-in-console-or-service
  F.Quiet;
  F.Talk;  // HOSTTEXT ui-call-in-console-or-service (a dialog name only in comment / string text: neither rule reports it)
  LocalRun;  // HOST ui-call-in-console-or-service
  ShowDone;  // HOST ui-call-in-console-or-service
  ShowMessage('direct');  // DIRECT ui-call-in-console-or-service
  Writeln(V);
end.
