unit SharedPlain;

{ COND-DOC fixture: a COMMON unit with no conditional code. ProjA and ProjB compile it alike, so a
  hover shows no divergence line and no project_notes (the control). Read by DLTester DLT.T4fs1.CondDoc only. }

interface

/// <summary>Plain shared work, identical in every build.</summary>
procedure PlainWork;

implementation

procedure PlainWork;
begin
end;

end.
