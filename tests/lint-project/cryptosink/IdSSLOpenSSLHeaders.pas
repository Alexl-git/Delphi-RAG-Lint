unit IdSSLOpenSSLHeaders;

{ Stand-in for the Indy unit IdSSLOpenSSLHeaders: OpenSSL entry points are procedure variables loaded at run time. }

interface

var
  EVP_get_cipherbyname: function(const AName: PAnsiChar): Pointer cdecl = nil;
  EVP_get_digestbyname: function(const AName: PAnsiChar): Pointer cdecl = nil;

implementation

end.