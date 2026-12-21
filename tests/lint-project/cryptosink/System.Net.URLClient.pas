unit System.Net.URLClient;

{ Stand-in for the RTL unit System.Net.URLClient: the types of the certificate validation event. }

interface

type
  TCertificate = record
    Subject: string;
    Expiry: TDateTime;
  end;

  TURLRequest = class
  end;

implementation

end.