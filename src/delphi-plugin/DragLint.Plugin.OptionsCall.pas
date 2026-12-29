unit DragLint.Plugin.OptionsCall;

/// <summary>Opens the options dialog of RAD Studio on one page of drag-lint.</summary>

interface

const
  /// <summary>The page the menu item "drag-lint Options..." opens; DragLint.Plugin.Options registers it under this name.</summary>
  OPTIONS_PAGE_GENERAL = 'drag-lint.General';

/// <summary>Opens Tools > Options on a page of the group Third Party.</summary>
/// <param name="pServices">BorlandIDEServices.</param>
/// <param name="pPage">The caption the page is registered with, its dots included.</param>
/// <returns>False when this RAD Studio offers no such call; nothing was opened then.</returns>
/// <remarks>Main thread; returns after the dialog is closed. BorlandIDEServices itself does not answer for
/// IOTAEnvironmentOptions140: the options object comes from IOTAServices.</remarks>
function OpenOptionsPage(const pServices: IInterface; const pPage: string): Boolean;

implementation

uses
  System.SysUtils,
  ToolsAPI;

const
  AREA_THIRD_PARTY = ''; { ToolsAPI: an empty area is Third Party }

function OpenOptionsPage(const pServices: IInterface; const pPage: string): Boolean;
begin
  var Services: IOTAServices;
  var Options: IOTAEnvironmentOptions140;
  Result:= Supports(pServices, IOTAServices, Services) and Supports(Services.GetEnvironmentOptions, IOTAEnvironmentOptions140, Options);
  if Result then Options.EditOptions(AREA_THIRD_PARTY, pPage);
end;

end.
