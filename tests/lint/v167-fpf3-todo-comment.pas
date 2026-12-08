unit V167FpF3TodoComment;

{ FP-F3 (1.67): todo-comment ignores the markers tools write (TODO -oYADF from the formatter, TODO -cMM from the IDE's
  class completion), a marker quoted after other text inside a comment, and the word TODO that only continues a
  sentence wrapped from the comment line above (MEASURE-ON: 5 FP + 14 NOISE). }

interface

type
  TFoo = class
    procedure SetX(const Value: Integer);
  end;

implementation

procedure TFoo.SetX(const Value: Integer);
begin
  // TODO -cMM: TFoo.SetX default body inserted
end;

//   // TODO -oYADF : '<keyword>' on line N has no matching 'end'

// Leaves the inline declaration in place, flagged: a loop var gets a
// TODO line above its `for`, a statement var a trailing TODO naming it
// name hoisted with a DIFFERENT type converts it to a leave-in-place
// TODO (we will not silently shadow/retype).

// TODO: SoftwareEXEVersionString is not ported yet

// TODO fix the empty case
// Checks the input first.
// TODO -oABZ -cFIX : edtYL.RangeLo
{ TODO 5 -oABZ -cURGENT : FIX LoadInspNamArray }
// TODO[security]: hardcoded default credentials

end.
// TODO -oYADF : 'record' on line 9 has no matching 'end'
// TODO -oYADF marker. Best-effort, unverified on a real Tokyo toolchain.
