unit Winapi.Windows;

{ Stand-in for the Windows unit. }

interface

const
  INFINITE = $FFFFFFFF;

procedure Sleep(dwMilliseconds: Cardinal); stdcall;
function WaitForSingleObject(hHandle: NativeUInt; dwMilliseconds: Cardinal): Cardinal; stdcall;
function GetCurrentThreadId: Cardinal; stdcall;

implementation

procedure Sleep; external 'kernel32.dll' name 'Sleep';
function WaitForSingleObject; external 'kernel32.dll' name 'WaitForSingleObject';
function GetCurrentThreadId; external 'kernel32.dll' name 'GetCurrentThreadId';

end.
