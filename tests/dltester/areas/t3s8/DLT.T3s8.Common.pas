unit DLT.T3s8.Common;

/// <summary>Shared helper of the t3s8 twins (DTEST3 slice 8, 1.67): setting an environment variable for the spawned engines of one fixture and restoring it afterwards.</summary>
/// <remarks>The twins that need a private TEMP / APPDATA / LOCALAPPDATA for their spawned engines (MarkerSharedUnion, V152BkTooling2b) call SwapEnv with the scratch folder and restore the old value in a finally block; the tester runs the fixtures one after the other, so the change is never seen by another test.</remarks>

interface

type
  /// <summary>Static helpers shared by the t3s8 twins.</summary>
  TT3s8 = class
  public
    /// <summary>Sets or clears an environment variable of this process (and so of the engines it spawns).</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">New value; #0 clears the variable.</param>
    /// <returns>The previous value, #0 when it was unset.</returns>
    class function SwapEnv(const pName, pValue: string): string;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows;

class function TT3s8.SwapEnv(const pName, pValue: string): string;
begin
  Result:= GetEnvironmentVariable(pName);
  if Result = '' then
    Result:= #0;
  if pValue = #0 then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

end.
