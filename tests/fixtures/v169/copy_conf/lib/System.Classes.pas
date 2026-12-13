unit System.Classes;

{ EXT169 COPY-CONF fixture (1.69 block, RES): a library-like unit named like the RTL one that declares
  TComponent with its one-argument constructor. The COnly member (PROJ_C only) makes the project build differ
  from the library build, so COND-SEL copies this unit into ProjC's index (settings.conditionalCopies auto).
  Read by tests\autotest\run_v169_EXT_COPY_CONF.ps1. }

interface

type
  TComponent = class
  public
    constructor Create(AOwner: TComponent); virtual;
{$IFDEF PROJ_C}
    procedure COnly;
{$ENDIF}
  end;

implementation

constructor TComponent.Create(AOwner: TComponent);
begin
end;

{$IFDEF PROJ_C}
procedure TComponent.COnly;
begin
end;
{$ENDIF}

end.