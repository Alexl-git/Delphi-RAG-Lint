unit LibUnit;

{ COND-DOC fixture (1.67, SPEC-COND-INDEX section 4): a LIBRARY unit whose active code depends on
  PROJ_X. ProjA (PROJ_X) holds a project copy of it; ProjB reads the library build. Hover and
  get_symbol_doc on TLibThing.Foo show both builds' notes under their project labels plus the
  divergence line; `document` never writes this file. Read by DLTester DLT.T4fs1.CondDoc only. }

interface

type
  /// <summary>A library class whose member list depends on PROJ_X.</summary>
  TLibThing = class
  public
    /// <summary>Does the library work.</summary>
    procedure Foo;
{$IFDEF PROJ_X}
    /// <summary>Only in a PROJ_X build.</summary>
    procedure XOnly;
{$ENDIF}
  end;

/// <summary>Library entry point; calls Foo in every build.</summary>
procedure LibRun;

implementation

procedure TLibThing.Foo;
begin
end;

{$IFDEF PROJ_X}
procedure TLibThing.XOnly;
begin
  Foo;
end;
{$ENDIF}

procedure LibRun;
var
  T: TLibThing;
begin
  T:= TLibThing.Create;
  try
    T.Foo;
  finally
    T.Free;
  end;
end;

end.
