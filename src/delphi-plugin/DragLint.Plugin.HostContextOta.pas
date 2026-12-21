unit DragLint.Plugin.HostContextOta;

{ R18 (2.1): the IDE's IDLHostContext. The option frames ask the host for the
  active project and the rule catalog (DragLint.Plugin.HostContext); inside the
  IDE this unit answers from ToolsAPI and the drag-lint dock. Registered at
  package load (initialization) and withdrawn at unload (finalization), so it
  is in place before any Options page or dock tab can be created. }

interface

implementation

uses
  System.SysUtils
  , ToolsAPI
  , DragLint.Plugin.HostContext
  , DragLint.Plugin.DockForm { ShowDragLintDockLintOptions }
  ;

type
  TDLOtaHostContext = class(TInterfacedObject, IDLHostContext)
  public
    function ActiveProjectDir: string;
    function ShowRuleCatalog: Boolean;
  end;

function TDLOtaHostContext.ActiveProjectDir: string;
var
  MS: IOTAModuleServices;
  PG: IOTAProjectGroup  ;
  PR: IOTAProject       ;
begin
  Result:= '';
  try
    if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
    if MS = nil then Exit;
    PG:= MS.MainProjectGroup;
    if PG = nil then Exit;
    PR:= PG.ActiveProject;
    if PR = nil then Exit;
    Result:= ExtractFilePath(PR.FileName);
  except
    on Exception do
      Result:= ''; { the contract says "never raise": an Options page calls this }
  end;
end;

function TDLOtaHostContext.ShowRuleCatalog: Boolean;
begin
  ShowDragLintDockLintOptions;
  Result:= True;
end;

initialization
  DLSetHostContext(TDLOtaHostContext.Create);

finalization
  DLSetHostContext(nil);

end.
