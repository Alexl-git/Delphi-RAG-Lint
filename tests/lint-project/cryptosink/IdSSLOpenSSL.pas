unit IdSSLOpenSSL;

{ Stand-in for the Indy unit IdSSLOpenSSL: the SSL options the taint catalogue names. }

interface

type
  TIdSSLVerifyMode = (sslvrfPeer, sslvrfFailIfNoPeerCert, sslvrfClientOnce);
  TIdSSLVerifyModeSet = set of TIdSSLVerifyMode;

  TIdX509 = class
  end;

  TIdSSLOptions = class
  private
    FCipherList: string;
    FVerifyMode: TIdSSLVerifyModeSet;
    FVerifyDepth: Integer;
  public
    property CipherList: string read FCipherList write FCipherList;
    property VerifyMode: TIdSSLVerifyModeSet read FVerifyMode write FVerifyMode;
    property VerifyDepth: Integer read FVerifyDepth write FVerifyDepth;
  end;

  TIdSSLIOHandlerSocketOpenSSL = class
  private
    FSSLOptions: TIdSSLOptions;
  public
    property SSLOptions: TIdSSLOptions read FSSLOptions;
  end;

implementation

end.