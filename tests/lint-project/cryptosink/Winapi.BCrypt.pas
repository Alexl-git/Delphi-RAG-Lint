unit Winapi.BCrypt;

{ Stand-in for the CNG import unit. }

interface

function BCryptOpenAlgorithmProvider(out phAlgorithm: Pointer; pszAlgId, pszImplementation: PWideChar; dwFlags: Cardinal): Integer; stdcall; external 'bcrypt.dll';

implementation

end.