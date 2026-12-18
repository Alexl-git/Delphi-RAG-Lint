unit SharedUnit;

{ DOC-REAP-FIX fixture: a COMMON unit compiled into ProjA (PROJ_X) and ProjB (no define), with code
  each build compiles out: XWork exists only in ProjA, YWork only in ProjB, and Mid calls Work only
  in ProjA. Gone carries a hand-written block naming a caller that exists in NO build (OldGone)
  and one only another project can see (Other.dpr). Read by DLTester DLT.Doc2.ReapCrossProject only. }

interface

type
  /// <summary>Shared worker whose member list depends on PROJ_X.</summary>
  TShared = class
  public
    /// <summary>Shared work, called by both projects.</summary>
    procedure Work;
    /// <summary>Calls Work only in a PROJ_X build.</summary>
    procedure Mid;
    /// <summary>Positive control: its stored caller OldGone was deleted.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: SharedUnit.TShared.OldGone (SharedUnit.pas), main block (Other.dpr)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Gone;
{$IFDEF PROJ_X}
    /// <summary>Only in a PROJ_X build.</summary>
    procedure XWork;
{$ENDIF}
{$IFNDEF PROJ_X}
    /// <summary>Only in a build without PROJ_X.</summary>
    procedure YWork;
{$ENDIF}
  end;

implementation

procedure TShared.Work;
begin
end;

procedure TShared.Mid;
begin
{$IFDEF PROJ_X}
  Work;
{$ENDIF}
end;

procedure TShared.Gone;
begin
end;

{$IFDEF PROJ_X}
procedure TShared.XWork;
begin
  Work;
end;
{$ENDIF}

{$IFNDEF PROJ_X}
procedure TShared.YWork;
begin
  Work;
end;
{$ENDIF}

end.
