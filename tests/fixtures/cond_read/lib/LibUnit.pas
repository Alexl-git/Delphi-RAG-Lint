unit LibUnit;

{ COND-READ fixture (1.67, SPEC-COND-INDEX section 3): a library unit whose active code depends on
  PROJ_X. ProjA (PROJ_X) gets a project copy of it; ProjB does not. LibRun calls Foo in BOTH builds,
  so a merging reader that ignores the copy lists that call twice. Read by DLTester DLT.T4fs1.CondRead only. }

interface

type
  TLibThing = class
  public
    procedure Foo;
{$IFDEF PROJ_X}
    procedure XOnly;
{$ENDIF}
  end;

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
