unit LibUnit;

{ COND-EXT fixture (1.67, SPEC-COND-INDEX section 5): a library-like unit whose active code depends
  on project defines. Read by run_cond_ext / _select / _read / _oracle / _doc -- change it only with
  every runner that names a line or a symbol of it. }

interface

{$I libcfg.inc}

{$UNDEF PROJ_Q}
{$DEFINE LOCAL}

type
  TLibThing = class
  public
    procedure Foo;
{$IFDEF PROJ_X}
    procedure XOnly;
{$ENDIF}
{$IFDEF LIB_HAS_Y}
    procedure YOnly;
{$ENDIF}
{$IFDEF MSWINDOWS}
    procedure WinOnly;
{$ENDIF}
{$IF Defined(PROJ_Z) and (CompilerVersion >= 37)}
    procedure ZOnly;
{$IFEND}
{$IFDEF LOCAL}
    procedure LocalOnly;
{$ENDIF}
{$IFDEF PROJ_Q}
    procedure QOnly;
{$ENDIF}
  end;

{$IFDEF PROJ_W}
{$I libextra.inc}
{$IF Declared(TLibMarker)}
const
  CMarker = 1;
{$IFEND}
{$ENDIF}

implementation

procedure TLibThing.Foo;
begin
end;

{$IFDEF PROJ_X}
procedure TLibThing.XOnly;
begin
end;
{$ENDIF}

{$IFDEF LIB_HAS_Y}
procedure TLibThing.YOnly;
begin
end;
{$ENDIF}

{$IFDEF MSWINDOWS}
procedure TLibThing.WinOnly;
begin
end;
{$ENDIF}

{$IF Defined(PROJ_Z) and (CompilerVersion >= 37)}
procedure TLibThing.ZOnly;
begin
end;
{$IFEND}

{$IFDEF LOCAL}
procedure TLibThing.LocalOnly;
begin
end;
{$ENDIF}

{$IFDEF PROJ_Q}
procedure TLibThing.QOnly;
begin
end;
{$ENDIF}

end.
