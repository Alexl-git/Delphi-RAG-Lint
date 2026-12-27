unit Winapi.Windows;

{ A small stand-in for the unit of Windows. }

interface

type
  HKEY = type NativeUInt;

function RegOpenKeyEx(hKey: HKEY; lpSubKey: PChar; ulOptions: Cardinal; samDesired: Cardinal; var phkResult: HKEY): Integer; stdcall;

implementation

function RegOpenKeyEx; external 'advapi32.dll' name 'RegOpenKeyExW';

end.
