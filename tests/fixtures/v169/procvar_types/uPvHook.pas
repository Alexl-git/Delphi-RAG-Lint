unit uPvHook;

interface

uses
  System.SysUtils;

type
  TPvHost = class
  private
    FHook: TProc;
  public
    procedure RunField;
  end;

var
  GHook: TProc;

procedure RunGlobal;

implementation

procedure RunGlobal;
begin
  if Assigned(GHook) then { pv-global-assigned }
    GHook(); { pv-global-call-parens }
  GHook; { pv-global-call-bare }
end;

procedure TPvHost.RunField;
begin
  if Assigned(FHook) then { pv-field-assigned }
    FHook(); { pv-field-call-parens }
  FHook; { pv-field-call-bare }
end;

end.