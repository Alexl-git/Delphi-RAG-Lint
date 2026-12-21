unit Winapi.WinHTTP;

{ Stand-in for Winapi.WinHTTP. }

interface

const
  WINHTTP_OPTION_SECURITY_FLAGS = 31;
  WINHTTP_OPTION_USER_AGENT = 41;

function WinHttpSetOption(hInternet: Pointer; dwOption: Cardinal; lpBuffer: Pointer; dwBufferLength: Cardinal): LongBool; stdcall; external 'winhttp.dll';

implementation

end.