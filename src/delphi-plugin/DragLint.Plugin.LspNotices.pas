unit DragLint.Plugin.LspNotices;

(* Where a text the language server sends (window/showMessage, window/logMessage) goes in the IDE:
   the plugin log, or the log and the Messages pane (2.5 SHOWMSG25).

   Never a dialog box: these messages arrive from background saves and hovers, and stacked modal
   boxes over a closing IDE crashed it once.

   No Open Tools API and no VCL here, so DLTester area v250showmsg25 drives it outside the IDE and
   also checks the text fragments below against DRagLint.LSP.Server.pas, which owns the wording. *)

interface

const
  /// <summary>LSP method of a message meant for the user.</summary>
  LSP_METHOD_SHOW_MESSAGE = 'window/showMessage';
  /// <summary>LSP method of a message meant for the client's log.</summary>
  LSP_METHOD_LOG_MESSAGE = 'window/logMessage';
  /// <summary>The MessageType of a warning.</summary>
  LSP_MESSAGE_TYPE_WARNING = 2;
  /// <summary>The engine's SETTINGS_IGNORED_PREFIX (DRagLint.Project.Settings, not in this package): the start of
  /// the window/showMessage text for an unreadable project settings file.</summary>
  LSP_SETTINGS_IGNORED_PREFIX = 'drag-lint: settings ignored: ';

  /// <summary>Info-level texts the user can act on (open or name the project, build its index): shown although other
  /// info-level texts are only logged.</summary>
  LSP_INFO_FOR_PANE: array[0..1] of string = (
    'no project is known for ',
    ' has no index here -- ');

  /// <summary>Warning-level texts that need no action (a run that ends by itself, a fallback already taken): logged
  /// only, although every other warning is shown.</summary>
  LSP_WARNING_FOR_LOG: array[0..2] of string = (
    're-index in progress for ',
    ' is stale (its .dproj changed)',
    ' library from context defaults (');

  /// <summary>What the server's "no project is known" text tells the reader to do: VS Code commands.</summary>
  LSP_PICK_PROJECT_VSCODE = 'Pick one with dragLint.selectProject (draglint.setContext outside VS Code) or name it in a .dlcontext.json.';
  /// <summary>What the server's "no platform is known" text tells the reader to do: VS Code commands.</summary>
  LSP_PICK_PLATFORM_VSCODE = 'Pick one with dragLint.selectPlatform (draglint.setContext outside VS Code) or name it in a .dlcontext.json.';
  /// <summary>The same advice for RAD Studio (LspPaneText).</summary>
  LSP_PICK_PROJECT_IDE = 'Open the project that holds the file, or name it in a .dlcontext.json.';
  /// <summary>Part of the invalid-target-compiler warning. That text names the opened file, so a repeat is known by this part.</summary>
  LSP_BAD_TARGET_PART = ' at the default target ';

type
  /// <summary>Where one server message goes.</summary>
  TDLLspMessageRoute = (
    lmrNone  , { nothing to show: another method, no text, or already shown for this project }
    lmrLog   , { the plugin log only }
    lmrPane    { the plugin log and one line in the IDE Messages pane }
  );

  /// <summary>Routes the server's messages and remembers what was already shown in this IDE session.</summary>
  /// <remarks>Keep ONE instance per IDE session: it outlives a restarted server, which repeats its messages.
  /// Not thread-safe; main thread only.</remarks>
  TDLLspNotices = record
  strict private
    FSeen: TArray<string>;
    function FirstTime(const pProject, pText: string): Boolean;
  public
    /// <summary>Decides where one message goes, and remembers it.</summary>
    /// <param name="pProject">Project file the server was started for; '' = none. Any case.</param>
    /// <param name="pMethod">The JSON-RPC method.</param>
    /// <param name="pType">LSP MessageType: 1 error, 2 warning, 3 info, 4 log; 0 (absent) counts as a warning.</param>
    /// <param name="pText">The message text.</param>
    /// <returns>lmrPane for a warning or error, except LSP_WARNING_FOR_LOG, and for LSP_INFO_FOR_PANE; lmrLog for any
    /// other info text and for every window/logMessage; lmrNone for a repeat of a text in the same project
    /// (the invalid-target-compiler warning repeats whatever file it names). The
    /// "settings ignored" warning is always lmrPane: the server itself sends it once per problem.</returns>
    function Route(const pProject, pMethod: string; pType: Integer; const pText: string): TDLLspMessageRoute;  // dl:ok primitive-obsession@7980 -- REVIEWED 2026-12-23 SHOWMSG25: the parameters are the fields of one JSON-RPC message as it arrives; a record would be built by the only caller and taken apart here
  end;

/// <summary>The text for the IDE Messages pane: VS Code advice replaced by what to do in RAD Studio.</summary>
/// <param name="pText">The server's text.</param>
/// <returns>pText with LSP_PICK_PROJECT_VSCODE and LSP_PICK_PLATFORM_VSCODE replaced by LSP_PICK_PROJECT_IDE; any other text
/// unchanged. Also used for the hover popup and its clipboard copy.</returns>
function LspPaneText(const pText: string): string;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  ;

const
  { LSP MessageType: 1 error, 2 warning (interface), 3 info, 4 log }
  LSP_MESSAGE_TYPE_INFO = 3;

function LspPaneText(const pText: string): string;
begin
  Result:= pText.Replace(LSP_PICK_PROJECT_VSCODE, LSP_PICK_PROJECT_IDE, [rfReplaceAll])
    .Replace(LSP_PICK_PLATFORM_VSCODE, LSP_PICK_PROJECT_IDE, [rfReplaceAll]);
end;

/// <summary>True when pText holds one of pParts.</summary>
function HasAny(const pText: string; const pParts: array of string): Boolean;
begin
  for var LPart: string in pParts do
    if pText.Contains(LPart) then Exit(True);
  Result:= False;
end;

function TDLLspNotices.FirstTime(const pProject, pText: string): Boolean;  // dl:ok separate-query-from-modifier@205b -- REVIEWED 2026-12-23 SHOWMSG25: test-and-remember is one step by contract; its only caller is Route
begin
  var LKey: string:= pProject.ToLower + '|' + pText;
  if TArray.Contains<string>(FSeen, LKey) then Exit(False);
  FSeen := FSeen + [LKey];
  Result:= True;
end;

function TDLLspNotices.Route(const pProject, pMethod: string; pType: Integer; const pText: string): TDLLspMessageRoute;
begin
  if pText = '' then Exit(lmrNone);
  if pMethod = LSP_METHOD_LOG_MESSAGE then Result:= lmrLog
  else if pMethod <> LSP_METHOD_SHOW_MESSAGE then Exit(lmrNone)
  else if pText.StartsWith(LSP_SETTINGS_IGNORED_PREFIX) then Exit(lmrPane)
  else if pType >= LSP_MESSAGE_TYPE_INFO then Result:= if HasAny(pText, LSP_INFO_FOR_PANE) then lmrPane else lmrLog
  else Result:= if HasAny(pText, LSP_WARNING_FOR_LOG) then lmrLog else lmrPane;
  { the invalid-target text names the opened file: known by its kind, so it shows once per project, not once per file }
  var LSame: string:= if pText.Contains(LSP_BAD_TARGET_PART) then LSP_BAD_TARGET_PART else pText;
  { the method is part of the key: a text that was only logged may still be shown }
  if not FirstTime(pProject, pMethod + '|' + LSame) then Result:= lmrNone;
end;

end.
