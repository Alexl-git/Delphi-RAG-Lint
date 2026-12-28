unit DragLint.Plugin.ChartPlace;

/// <summary>The size and place of the floating chart window: about half the monitor the first time, afterwards where the user
/// left it.</summary>
/// <remarks>Free of ToolsAPI, so the tests can call it. Kept in the registry of the current user.</remarks>

interface

uses
  System.Types;

/// <summary>Where the window opens.</summary>
/// <param name="pSaved">The place it had last; an empty rectangle when there is none.</param>
/// <param name="pWorkArea">The work area of the monitor to open on.</param>
/// <returns>pSaved, moved and cut so that it lies inside pWorkArea; without one, a window in the middle over half of the area.</returns>
function ChartWindowBounds(const pSaved, pWorkArea: TRect): TRect;

/// <summary>Reads the place the window had last.</summary>
/// <param name="pKey">The registry key below HKEY_CURRENT_USER.</param>
/// <returns>An empty rectangle when none is stored or it cannot be read.</returns>
function LoadChartBounds(const pKey: string): TRect;

/// <summary>Stores the place of the window.</summary>
/// <param name="pKey">The registry key below HKEY_CURRENT_USER; created when missing.</param>
/// <param name="pBounds">The place; an empty one is not stored.</param>
/// <remarks>Never raises: a place that cannot be stored is a window that opens at its first size again.</remarks>
procedure SaveChartBounds(const pKey: string; const pBounds: TRect);

/// <summary>The key of the chart window: a subkey of the plugin's settings.</summary>
/// <returns>The registry key below HKEY_CURRENT_USER.</returns>
function ChartPlaceKey: string;

/// <summary>Reads the place the window had last, also the one an earlier version stored.</summary>
/// <param name="pKey">The registry key below HKEY_CURRENT_USER.</param>
/// <param name="pOldKey">The key of the earlier version; read only when pKey holds no place, never written.</param>
/// <returns>An empty rectangle when neither key holds one.</returns>
function LoadChartBoundsOrOld(const pKey, pOldKey: string): TRect;

const
  /// <summary>Where 2.10 kept the place, beside the plugin's settings and not below them.</summary>
  OLD_CHART_PLACE_KEY = 'Software\DragLint\ChartWindow';

implementation

uses
  Winapi.Windows, System.Win.Registry, System.SysUtils, System.Math,
  DragLint.Plugin.Settings;

const
  SHARE = 70;          // percent of each side: 49 percent of the area
  PERCENT = 100;
  SMALLEST = 200;      // a stored side below this is not a window anybody chose
  VALUE_NAMES: array[0..3] of string = ('Left', 'Top', 'Width', 'Height');
  PLACE_SUBKEY = '\ChartWindow';

function ChartPlaceKey: string;
begin
  Result:= PluginSettingsKey + PLACE_SUBKEY;
end;

function LoadChartBoundsOrOld(const pKey, pOldKey: string): TRect;
begin
  Result:= LoadChartBounds(pKey);
  if Result.IsEmpty then
    Result:= LoadChartBounds(pOldKey);
end;

function ChartWindowBounds(const pSaved, pWorkArea: TRect): TRect;
begin
  Result:= pSaved;
  if (pSaved.Width < SMALLEST) or (pSaved.Height < SMALLEST) then
  begin
    Result:= TRect.Create(pWorkArea.TopLeft, pWorkArea.Width * SHARE div PERCENT, pWorkArea.Height * SHARE div PERCENT);
    Result.Offset((pWorkArea.Width - Result.Width) div 2, (pWorkArea.Height - Result.Height) div 2);
    Exit;
  end;
  Result.Width:= Min(Result.Width, pWorkArea.Width);
  Result.Height:= Min(Result.Height, pWorkArea.Height);
  Result.SetLocation(EnsureRange(Result.Left, pWorkArea.Left, pWorkArea.Right - Result.Width),
    EnsureRange(Result.Top, pWorkArea.Top, pWorkArea.Bottom - Result.Height));
end;

function LoadChartBounds(const pKey: string): TRect;
begin
  Result:= TRect.Empty;
  var Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if not Reg.OpenKeyReadOnly(pKey) then
      Exit;
    var Values: array[0..3] of Integer;
    for var I:= 0 to High(VALUE_NAMES) do
    begin
      if Reg.GetDataType(VALUE_NAMES[I]) <> rdInteger then
        Exit;
      Values[I]:= Reg.ReadInteger(VALUE_NAMES[I]);
    end;
    Result:= TRect.Create(TPoint.Create(Values[0], Values[1]), Values[2], Values[3]);
  finally
    Reg.Free;
  end;
end;

procedure SaveChartBounds(const pKey: string; const pBounds: TRect);
begin
  if pBounds.IsEmpty then
    Exit;
  var Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    try
      if not Reg.OpenKey(pKey, True) then
        Exit;
      Reg.WriteInteger(VALUE_NAMES[0], pBounds.Left);
      Reg.WriteInteger(VALUE_NAMES[1], pBounds.Top);
      Reg.WriteInteger(VALUE_NAMES[2], pBounds.Width);
      Reg.WriteInteger(VALUE_NAMES[3], pBounds.Height);
    except // dl:ok try-except-swallowed@a3ac -- a read-only profile loses the place only, see below
      on ERegistryException do
        Exit; { a read-only profile: the window opens at its first size next time }
    end;
  finally
    Reg.Free;
  end;
end;

end.
