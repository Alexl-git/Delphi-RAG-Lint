unit TryExceptSwallowed;

interface

implementation

uses System.SysUtils;

procedure Bad;
begin
  try
    Writeln('x');
  except

  end;
end;

procedure GoodReraise;
begin
  try
    Writeln('x');
  except
    raise;
  end;
end;

procedure GoodLog;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      LogError(E.Message);
  end;
end;

// Task 9c: assigning Result IS handling -- the standard Delphi TryXxx shape.
function GoodResultAssign: Boolean;
begin
  Result := True;
  try
    Writeln('x');
  except
    Result := False;
  end;
end;

// Task 9c: assigning an out parameter IS handling.
procedure GoodOutParamAssign(out AOK: Boolean);
begin
  try
    Writeln('x');
  except
    AOK := False;
  end;
end;

// Task 9c: assigning only a LOCAL is NOT handling -- nothing outside the
// routine can observe it, so this is still the swallow the rule exists to
// catch.
procedure LocalOnly;
var
  Dummy: Boolean;
begin
  try
    Writeln('x');
  except
    Dummy := False;
  end;
end;

// OWNER RULING 2026-08-13: a DOCUMENTED deliberate swallow is ACCEPTED -- an
// except body that runs no code and says in writing why dropping the exception
// is the lesser evil. Appended at the END of this fixture on purpose: every
// expectation above is anchored to a line number, so a case inserted anywhere
// else would silently renumber all of them.
// Note what this does NOT accept: a handler that RUNS something and merely
// carries a comment, and a body whose only comment is a dl:ok marker. The full
// matrix lives in DLTester DLT.T2h1.SwallowDocumented.
procedure DocumentedSwallow;
begin
  try
    Writeln('x');
  except
    // Deliberately swallowed: this runs during finalization, where letting an
    // exception escape is worse than the work being skipped.
  end;
end;

// v(2026-08-13b): a CALL carrying the exception's own text is reporting, even
// when the sink's name matches none of the known substrings. DoIniStatus is
// YADF's status-line sink -- no 'log', no 'report', no 'message' in the NAME.
// Appended at the END for the reason stated above: the expectations are
// line-anchored.
procedure GoodUnknownSinkReports;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      DoIniStatus('  (save failed: ' + E.Message + ')');
  end;
end;

// The other half of the same rule, and the reason the test above is restricted
// to a CALL: handing E.Message to a plain LOCAL is still a swallow. Nothing
// outside the routine can observe it. This is Task 9c's LocalOnly case with the
// exception actually touched, which is the shape a naive ".Message means it was
// reported" check would wrongly clear.
procedure LocalOnlyFromException;
var
  Dummy: string;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      Dummy := E.Message;
  end;
end;

// v(2026-08-13b): writing the exception THROUGH another object is reporting --
// this is a VCL memo, so the text lands on screen. Same observability test as
// Task 9c, applied to a member access instead of a call.
procedure GoodFieldReports;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      FResult.Text := '[Format error] ' + E.ClassName + ': ' + E.Message;
  end;
end;

// ...and the guard that keeps the rule's teeth: a field write that does NOT
// carry the exception is still a swallow. Without this, "any exprDot LHS counts
// as handling" would pass the test above while silently gutting the rule.
procedure FieldWriteWithoutException;
begin
  try
    Writeln('x');
  except
    FResultStat.Caption := 'error';
  end;
end;

// v(2026-08-13c): `exit(X)` is "assign Result, then return" -- the same TryXxx
// conversion Task 9c accepts as `Result := False`, in the spelling Delphi code
// actually uses. Measured on DataCopy: 3 of 5 surviving findings were this.
function GoodExitWithValue: Boolean;
begin
  try
    Writeln('x');
  except
    exit(False);
  end;
  Result := True;
end;

// The control: a BARE `exit;` returns without saying anything, so it is still
// the swallow this rule exists to catch. Without this case, matching on the
// word "exit" alone would pass the test above and quietly widen the rule.
procedure BareExitIsStillASwallow;
begin
  try
    Writeln('x');
  except
    exit;
  end;
end;

// 1.20.6 Task 4, OWNER RULING: a handler that captures the exception into a
// plain LOCAL which the SAME routine reads after the try ends is HANDLING it --
// the routine acts on the capture (a test's Check, an `if`, an Assert). This is
// the ConvRulesModelTests shape: `Raised := E.ClassName + ': ' + E.Message`,
// then `Check(..., Raised = '', Raised)` after the try. Appended at the END,
// as above, because every expectation is line-anchored.
procedure CaptureThenCheck;
var
  Raised: string;
begin
  Raised := '';
  try
    Writeln('x');
  except
    on E: Exception do
      Raised := E.ClassName + ': ' + E.Message;
  end;
  if Raised = '' then Writeln('ok');
end;

procedure CaptureThenAssert;
var
  Raised: string;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      Raised := E.ClassName + ': ' + E.Message;
  end;
  Assert(Raised <> '');
end;

// The real shape: the capturing try sits inside a try..finally, and the read
// is after the OUTER try's end -- still after the capturing try ends.
procedure CaptureInsideTryFinally;
var
  Raised: string;
begin
  try
    try
      Writeln('x');
    except
      on E: Exception do
        Raised := E.ClassName + ': ' + E.Message;
    end;
  finally
    Writeln('cleanup');
  end;
  Check(Raised = '', Raised);
end;

// The guards. Each of these still FIRES. The local is read only inside ANOTHER
// handler -- that runs only if a second exception happens, so the first one is
// still dropped on the normal path.
procedure ReadOnlyInAnotherHandler;
var
  Raised: string;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      Raised := E.Message;
  end;
  try
    Writeln('y');
  except
    Writeln(Raised);
  end;
end;

// Read only in a NESTED routine: not the same routine, and nothing says the
// nested routine is ever called after the try.
procedure ReadOnlyInNestedRoutine;
var
  Raised: string;
  procedure Show;
  begin
    Writeln(Raised);
  end;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      Raised := E.Message;
  end;
end;

// Read only in an anonymous method after the try: CLEAN since 1.68 (ORM3S-16).
procedure ReadOnlyInAnonymousMethod;
var
  Raised: string;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      Raised := E.Message;
  end;
  Later := procedure begin Writeln(Raised); end;
end;

// Read only BEFORE the try: that read cannot see what the handler wrote.
procedure ReadOnlyBeforeTry;
var
  Raised: string;
begin
  Writeln(Raised);
  try
    Writeln('x');
  except
    on E: Exception do
      Raised := E.Message;
  end;
end;

// After the try the local is only WRITTEN again, and the same name appears only
// as a MEMBER of another object. Neither is a read of the local.
procedure OnlyOverwrittenAfterTry;
var
  Raised: string;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      Raised := E.Message;
  end;
  Raised := '';
  Writeln(Rec.Raised);
end;
// Fix round 1 (ruling R22): "plain LOCAL" is enforced -- the captured name must
// be declared by the routine itself. A FIELD written in the handler (FLastError
// is not declared here, so it is TFixHolder's field) is CLEAN since 2.8: the text
// is kept in the object for its caller, the LastError idiom. (R22 had it firing:
// the failure lives in object state, not in a local the routine acts on.)
procedure TFixHolder.FieldCapture;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      FLastError := E.Message;
  end;
  if FLastError <> '' then Writeln('failed');
end;

// ...and the same with a unit-level GLOBAL: still fires.
var
  GLastError: string;

procedure GlobalCapture;
begin
  try
    Writeln('x');
  except
    on E: Exception do
      GLastError := E.Message;
  end;
  if GLastError <> '' then Writeln('failed');
end;

// Positive controls for the two arms above: the same shape with a declared
// local (here an inline var) and with a VALUE parameter does NOT fire.
procedure InlineLocalCapture;
begin
  var LastError: string := '';
  try
    Writeln('x');
  except
    on E: Exception do
      LastError := E.Message;
  end;
  if LastError <> '' then Writeln('failed');
end;

procedure ValueParamCapture(AError: string);
begin
  try
    Writeln('x');
  except
    on E: Exception do
      AError := E.Message;
  end;
  if AError <> '' then Writeln('failed');
end;

// FPFIX24-1 P1: a handler that assigns the SAME target the try body assigns is the
// fallback-value idiom (`try D := StrToDate(S) except D := Now end`), not a swallow.
procedure FallbackSameTarget(const S: string);
begin
  try
    FShiftDate := StrToDate(S);
  except
    FShiftDate := Now;
  end;
end;

// FPFIX24-1 P1: a handler that only runs teardown calls cleans up after the failure.
procedure CleanupCallInHandler;
begin
  try
    Writeln('x');
  except
    FConn.Close;
  end;
end;

// FPFIX24-1 P1 CONTROL: the handler assigns something the try never assigned -- still a swallow.
procedure FallbackOtherTarget(const S: string);
begin
  try
    FShiftDate := StrToDate(S);
  except
    FOtherDate := Now;
  end;
end;

// FPFIX24-1 P1 CONTROL: an `on E: X do ;` handler with no comment -- still a swallow.
procedure EmptyOnHandlerNoDoc;
begin
  try
    Writeln('x');
  except
    on E: Exception do ;
  end;
end;

// FPFIX24-1 P1 (controller ruling): a rollback / release call alone in the handler is cleanup, not a swallow.
procedure CancelAfterPost;
begin
  try
    Table2.Post;
  except
    Cancel;
  end;
end;

procedure ReleaseHandleInHandler;
begin
  try
    Writeln('x');
  except
    FHintWindow.ReleaseHandle;
  end;
end;

// FPFIX24-1 P1 CONTROL: Cancel followed by real swallowing statements -- still a swallow.
procedure CancelMixedHandler;
begin
  try
    Table2.Post;
  except
    Cancel;
    FFlag := 1;
    FOther := 2;
  end;
end;

// FPFIX24-1 P1 CONTROL: a plain empty handler -- still a swallow.
procedure EmptyHandlerControl;
begin
  try
    Writeln('x');
  except
  end;
end;

end.