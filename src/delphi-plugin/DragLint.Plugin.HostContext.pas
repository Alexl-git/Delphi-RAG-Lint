unit DragLint.Plugin.HostContext;

{ R18 (2.1, DL Console S3-A): the seam between the plugin's option frames and
  whatever hosts them. The frames (DragLint.Plugin.OptionsFrames,
  DragLint.Plugin.LintOptionsFrame) used to ask ToolsAPI for the active project
  and the dock form for the rule catalog; both now go through IDLHostContext,
  so the same frames compile and run in the stand-alone DL Console, where
  ToolsAPI does not exist (it ships only inside designide.dcp).

  The IDE side registers its implementation in DragLint.Plugin.HostContextOta;
  the console registers its own. With nothing registered the default host
  answers "no project" and "no rule catalog". No ToolsAPI, no VCL here. }

interface

type
  /// <summary>What an option frame may ask of the application hosting it: the
  /// IDE plugin, or the stand-alone DL Console.</summary>
  /// <remarks>Main thread only. Implementations must not raise: a frame calls
  /// them while the Options dialog is open, and an exception there takes the
  /// dialog down. Ownership: reference counted; DLSetHostContext keeps a
  /// reference until the next DLSetHostContext call.</remarks>
  IDLHostContext = interface
    ['{6E0B2C4A-9F1D-4E37-8C55-2A7D1B3F9E60}']
    /// <summary>Folder of the active project, with a trailing path delimiter.</summary>
    /// <returns>The folder holding the active project's file, or '' when no
    /// project is open (the frames then use the global manifest beside the
    /// engine).</returns>
    function ActiveProjectDir: string;
    /// <summary>Shows the per-project lint rule catalog (the dock's Lint Options
    /// tab in the IDE).</summary>
    /// <returns>True when the host showed it; False when it has no catalog view.</returns>
    function ShowRuleCatalog: Boolean;
  end;

/// <summary>The host the option frames talk to.</summary>
/// <returns>The registered host, or the default host (no project, no rule
/// catalog) when none is registered. Never nil.</returns>
/// <remarks>Main thread only.</remarks>
function DLHostContext: IDLHostContext;

/// <summary>Registers the host the option frames talk to.</summary>
/// <param name="pHost">The new host; nil restores the default host. The unit
/// keeps a reference until the next call.</param>
/// <remarks>Main thread only. The IDE plugin calls it at package load and with
/// nil at unload; the console calls it when its window is created.</remarks>
procedure DLSetHostContext(const pHost: IDLHostContext);

implementation

type
  TDLDefaultHostContext = class(TInterfacedObject, IDLHostContext)
  public
    function ActiveProjectDir: string;
    function ShowRuleCatalog: Boolean;
  end;

var
  GHost: IDLHostContext = nil;

function TDLDefaultHostContext.ActiveProjectDir: string;
begin
  Result:= '';
end;

function TDLDefaultHostContext.ShowRuleCatalog: Boolean;
begin
  Result:= False;
end;

function DLHostContext: IDLHostContext;
begin
  if GHost = nil then GHost:= TDLDefaultHostContext.Create;
  Result:= GHost;
end;

procedure DLSetHostContext(const pHost: IDLHostContext);
begin
  GHost:= pHost;
end;

end.
