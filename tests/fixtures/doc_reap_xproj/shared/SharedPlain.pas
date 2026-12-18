unit SharedPlain;

{ DOC-REAP-FIX fixture: a COMMON unit with no conditional code, compiled alike by ProjA and ProjB.
  PlainHelper carries a hand-written block naming a caller that no longer exists (OldCaller) and
  one only another project can see (Other.dpr). Read by DLTester DLT.Doc2.ReapCrossProject only. }

interface

/// <summary>Plain shared work, called from both projects' main blocks.</summary>
procedure PlainWork;

/// <summary>Plain helper, called by PlainWork.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: SharedPlain.OldCaller (SharedPlain.pas), main block (Other.dpr)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PlainHelper;

implementation

procedure PlainWork;
begin
  PlainHelper;
end;

procedure PlainHelper;
begin
end;

end.
