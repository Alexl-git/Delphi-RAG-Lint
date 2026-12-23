unit DLT.HoldHelper;

/// <summary>Native stand-in "editor" for tests that need ANOTHER PROCESS holding a file open: the test exe started
/// again with the --dltester-hold switch (the same self-spawn route as TDLTemp's --dltester-cleanup), so no pwsh.exe
/// child is needed for the holder.</summary>
/// <remarks>It opens the file with share read+write but NOT share delete (like SQLite), so a rename of it is refused
/// while it runs; then it writes the ready flag. With honour = yes it closes the file once the hold sentinel holds a
/// unix time in the future; it always closes at the latest after the max seconds. It must be a separate PROCESS: a
/// rename by the process that holds the file is not refused. Arguments: <c>--dltester-hold db sentinel yes|no maxSec ready</c>.</remarks>

interface

type
  /// <summary>Command-line entry and spawn helper of the hold process.</summary>
  TDLHoldHelper = class
  public
    /// <summary>The switch that makes the tester exe act as the holder.</summary>
    const SWITCH = '--dltester-hold';
    /// <summary>Builds the command line (exe path quoted) that starts the holder.</summary>
    /// <param name="pDb">File to hold.</param>
    /// <param name="pSentinel">Hold sentinel path (read only).</param>
    /// <param name="pHonour">Let go once the sentinel carries a future unix time.</param>
    /// <param name="pMaxSec">Longest hold in seconds.</param>
    /// <param name="pReady">Flag file written once the file is held.</param>
    /// <returns>A CreateProcess command line for this very exe.</returns>
    class function CommandLine(const pDb, pSentinel: string; pHonour: Boolean; pMaxSec: Integer; const pReady: string): string;
    /// <summary>Runs the holder when the command line asks for it (call first in the dpr).</summary>
    /// <param name="pExitCode">0 when the holder ran; 1 when the file could not be opened.</param>
    /// <returns>True when this process was started as the holder (the caller must exit at once).</returns>
    class function HandleCommandLine(out pExitCode: Integer): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.DateUtils;

const
  ARG_DB = 2;
  ARG_SENTINEL = 3;
  ARG_HONOUR = 4;
  ARG_MAXSEC = 5;
  ARG_READY = 6;
  ARG_COUNT = 6;
  POLL_MS = 200;
  MS_PER_SEC = 1000;

class function TDLHoldHelper.CommandLine(const pDb, pSentinel: string; pHonour: Boolean; pMaxSec: Integer; const pReady: string): string;
begin
  Result:= Format('"%s" %s "%s" "%s" %s %d "%s"', [ParamStr(0), SWITCH, pDb, pSentinel, if pHonour then 'yes' else 'no', pMaxSec, pReady]);
end;

/// True when the sentinel file holds a unix time later than now.
function HoldActive(const pSentinel: string): Boolean;
begin
  Result:= False;
  if not TFile.Exists(pSentinel) then Exit;
  var UntilTs: Int64:= 0;
  try
    if TryStrToInt64(Trim(TFile.ReadAllText(pSentinel)), UntilTs) then
      Result:= UntilTs > DateTimeToUnix(Now, False);
  except
    on EInOutError do Result:= False; { the engine may be rewriting it right now: look again next poll }
  end;
end;

class function TDLHoldHelper.HandleCommandLine(out pExitCode: Integer): Boolean;
begin
  pExitCode:= 0;
  Result:= (ParamCount >= ARG_COUNT) and SameText(ParamStr(1), SWITCH);
  if not Result then Exit;
  var H: THandle:= CreateFile(PChar(ParamStr(ARG_DB)), GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    pExitCode:= 1;
    Exit;
  end;
  try
    TFile.WriteAllText(ParamStr(ARG_READY), 'x');
    var Honour: Boolean:= SameText(ParamStr(ARG_HONOUR), 'yes');
    var Deadline: UInt64:= GetTickCount64 + UInt64(StrToIntDef(ParamStr(ARG_MAXSEC), 0)) * MS_PER_SEC;
    while GetTickCount64 < Deadline do
    begin
      if Honour and HoldActive(ParamStr(ARG_SENTINEL)) then Break;
      Sleep(POLL_MS);
    end;
  finally
    CloseHandle(H);
  end;
end;

end.
