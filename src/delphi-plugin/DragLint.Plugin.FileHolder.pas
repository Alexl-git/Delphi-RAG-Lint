unit DragLint.Plugin.FileHolder;

{ LOCK28 (2.8): which program has a file open, so that a message can name it. Asks the Restart Manager of Windows, the way
  an installer does. No ToolsAPI, no VCL here. }

interface

/// <summary>The programs that have a file open now.</summary>
/// <param name="pPath">The file.</param>
/// <returns>'name (process 123), ...', at most three; '' when nobody has it open or Windows does not tell.</returns>
/// <remarks>Never raises. Takes some ten milliseconds: only for a message about a file that could not be read.</remarks>
function ProgramsHolding(const pPath: string): string;

implementation

uses
  Winapi.Windows
  ;

const
  RM_DLL              = 'rstrtmgr.dll';
  RM_SESSION_KEY_LEN  = 32;
  RM_APP_NAME_LEN     = 255;
  RM_SERVICE_NAME_LEN = 63;
  MAX_NAMED           = 3;

type
  { RM_PROCESS_INFO of restartmanager.h }
  TRmProcessInfo = record
    ProcessId    : DWORD;
    StartTime    : TFileTime;
    AppName      : array[0..RM_APP_NAME_LEN] of WideChar;
    ServiceName  : array[0..RM_SERVICE_NAME_LEN] of WideChar;
    AppType      : DWORD;
    AppStatus    : ULONG;
    TSSessionId  : DWORD;
    IsRestartable: BOOL;
  end;

function RmStartSession(out pSession: DWORD; pFlags: DWORD; pKey: PWideChar): DWORD; stdcall; external RM_DLL;
function RmEndSession(pSession: DWORD): DWORD; stdcall; external RM_DLL;
function RmRegisterResources(pSession: DWORD; pFiles: UINT; pFileNames: PPWideChar; pApps: UINT; pAppInfo: Pointer; pServices: UINT;
  pServiceNames: PPWideChar): DWORD; stdcall; external RM_DLL;
function RmGetList(pSession: DWORD; out pNeeded: UINT; var pCount: UINT; pInfo: Pointer; out pReasons: DWORD): DWORD; stdcall;
  external RM_DLL;

function ProgramsHolding(const pPath: string): string;
begin
  Result:= '';
  var Session: DWORD;
  var Key: array[0..RM_SESSION_KEY_LEN] of WideChar;
  FillChar(Key, SizeOf(Key), 0);
  if RmStartSession(Session, 0, Key) <> ERROR_SUCCESS then Exit;
  try
    var Name: PWideChar:= PWideChar(pPath);
    if RmRegisterResources(Session, 1, @Name, 0, nil, 0, nil) <> ERROR_SUCCESS then Exit;
    var Holders: array[0..MAX_NAMED - 1] of TRmProcessInfo;
    var Count: UINT:= MAX_NAMED;
    var Needed: UINT;
    var Reasons: DWORD;
    var Answer: DWORD:= RmGetList(Session, Needed, Count, @Holders, Reasons);
    if Answer <> ERROR_SUCCESS then Exit; { more than three: "used by another process" is all there is to say }
    for var I: Integer:= 0 to Integer(Count) - 1 do
    begin
      var Number: string;
      Str(Holders[I].ProcessId, Number);
      if Result <> '' then Result:= Result + ', ';
      Result:= Result + PWideChar(@Holders[I].AppName) + ' (process ' + Number + ')';
    end;
  finally
    RmEndSession(Session);
  end;
end;

end.