unit SharedUnit;

{ COND-DOC fixture: a COMMON unit compiled into ProjA (PROJ_X) and ProjB (no define). Both project
  indexes hold it (it is not under a library root), with different active code. Read by
  DLTester DLT.T4fs1.CondDoc only. }

interface

type
  /// <summary>Shared worker whose member list depends on PROJ_X.</summary>
  TShared = class
  public
    /// <summary>Shared work, called by both projects.</summary>
    procedure Work;
{$IFDEF PROJ_X}
    /// <summary>Only in a PROJ_X build.</summary>
    procedure XWork;
{$ENDIF}
  end;

implementation

procedure TShared.Work;
begin
end;

{$IFDEF PROJ_X}
procedure TShared.XWork;
begin
  Work;
end;
{$ENDIF}

end.
