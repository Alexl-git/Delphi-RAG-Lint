unit Winapi.WinInet;

{ Stand-in for Winapi.WinInet. }

interface

const
  INTERNET_OPTION_SECURITY_FLAGS = 31;

function InternetSetOption(hInternet: Pointer; dwOption: Cardinal; lpBuffer: Pointer; dwBufferLength: Cardinal): LongBool; stdcall; external 'wininet.dll' name 'InternetSetOptionW';

implementation

end.