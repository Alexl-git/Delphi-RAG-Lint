unit DRagLint.Console.HostContext;

/// <summary>The DL Console's IDLHostContext: what the plugin's option frames see when the console hosts them.</summary>
/// <remarks>R18 (2.1, S3-A). The frames (DragLint.Plugin.OptionsFrames, DragLint.Plugin.LintOptionsFrame) ask the host
/// for the active project and for the rule catalog; in the console the active project is the one in the project
/// bar, and there is no rule catalog view yet (ShowRuleCatalog answers False).</remarks>

interface

uses
  System.SysUtils,
  DragLint.Plugin.HostContext;

type
  /// <summary>Answers the option frames from the console window.</summary>
  /// <remarks>Main thread only. Holds a getter, not the window: the window registers it in FormCreate and withdraws it
  /// (DLSetHostContext(nil)) in FormDestroy, so the getter never outlives what it reads.</remarks>
  TDLConsoleHostContext = class(TInterfacedObject, IDLHostContext)
  strict private
    FProject: TFunc<string>;
  public
    /// <summary>Creates the host.</summary>
    /// <param name="pProject">Returns the open project file (.dproj / .dpr / .dpk), or '' when none is open. Must not
    /// be nil.</param>
    constructor Create(const pProject: TFunc<string>);
    /// <summary>Folder of the project open in the console.</summary>
    /// <returns>The folder with a trailing path delimiter, or '' when no project is open.</returns>
    function ActiveProjectDir: string;
    /// <summary>The console has no rule catalog view yet.</summary>
    /// <returns>Always False.</returns>
    function ShowRuleCatalog: Boolean;
  end;

implementation

constructor TDLConsoleHostContext.Create(const pProject: TFunc<string>);
begin
  inherited Create;
  FProject := pProject;
end;

function TDLConsoleHostContext.ActiveProjectDir: string;
begin
  var Project := Trim(FProject());
  Result := if Project = '' then '' else ExtractFilePath(ExpandFileName(Project));
end;

function TDLConsoleHostContext.ShowRuleCatalog: Boolean;
begin
  Result := False;
end;

end.
