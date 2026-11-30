program ReceiverMatchTests;
{$APPTYPE CONSOLE}
{ 1.61 EXT.2 task B: DRagLint.Core.Model.SameKnownReceiver, the receiver comparison the Charts trace walk
  uses to match an ApplyUpdates receiver to an attached event (Charts.Trace.Walk ClassifyOps) and the
  write-statement members of one receiver (the FIB$ pick). Two receivers past the parser's 4096-char cap
  are both recorded as REF_RECEIVER_TOO_LONG '(?)' and must never match each other. Built by
  tests\autotest\run_receiver_match.ps1 (dcc64, engine src folders on -U). }
uses
  System.SysUtils,
  DRagLint.Core.Model;

var
  Failed: Integer = 0;

procedure Check(const AName: string; AOk: Boolean);
begin
  if AOk then Writeln('  [PASS] ', AName)
  else
  begin
    Writeln('  [FAIL] ', AName);
    Inc(Failed);
  end;
end;

begin
  Check('M1 two too-long receivers do not match', not SameKnownReceiver(REF_RECEIVER_TOO_LONG, REF_RECEIVER_TOO_LONG));
  Check('M2 a too-long receiver does not match a short one', not SameKnownReceiver(REF_RECEIVER_TOO_LONG, 'qOrders'));
  Check('M3 a short one does not match a too-long receiver', not SameKnownReceiver('qOrders', REF_RECEIVER_TOO_LONG));
  Check('PC1 equal receivers match', SameKnownReceiver('qOrders', 'qOrders'));
  Check('PC2 receivers match ignoring case', SameKnownReceiver('DM.qOrders', 'dm.QORDERS'));
  Check('PC3 different receivers do not match', not SameKnownReceiver('qOrders', 'qLines'));
  Check('PC4 two bare names ('''') match, as plain equality had it', SameKnownReceiver('', ''));
  if Failed = 0 then Writeln('RESULT: PASS') else Writeln('RESULT: FAIL (', Failed, ')');
  ExitCode:= if Failed = 0 then 0 else 1;
end.
