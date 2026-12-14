unit fpormb_plain;

// Fixture for lane v169 FPORM-B: a plain class (no component ancestor, no .dfm) whose unlabelled
// section is PUBLIC, not published -- its Sender-shaped method is API and still needs a doc comment.
//   TPlainHolder.OnThing -- implicit section of a non-component class -> FLAGGED (control)

interface

type
  /// <summary>Plain holder of the fixture.</summary>
  TPlainHolder = class
    procedure OnThing(Sender: TObject);
  end;

implementation

procedure TPlainHolder.OnThing(Sender: TObject);
begin
  Writeln('thing');
end;

end.
