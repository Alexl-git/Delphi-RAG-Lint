unit sshhostkey;

interface

uses
  System.Curl;

const
  SCP_ANY = 'scp -o StrictHostKeyChecking=no report.csv user@host:/in'; {FIRE}
  SCP_NEW = 'scp -o StrictHostKeyChecking=accept-new report.csv user@host:/in';
  SCP_STRICT = 'scp -o StrictHostKeyChecking=yes report.csv user@host:/in';

implementation

function AcceptEveryKey(pCurl: TCURL; pKnown, pFound: pcurl_khkey; pMatch: curl_khmatch; pUser: Pointer): curl_khstat; cdecl;
begin
  Result := CURLKHSTAT_FINE; {FIRE}
end;

function AcceptKnownKey(pCurl: TCURL; pKnown, pFound: pcurl_khkey; pMatch: curl_khmatch; pUser: Pointer): curl_khstat; cdecl;
begin
  if pMatch = CURLKHMATCH_OK then
    Result := CURLKHSTAT_FINE
  else
    Result := CURLKHSTAT_REJECT;
end;

procedure RunSsh(const pHost: string; H: TCURL; const pKnownHosts: string);
begin
  Execute('ssh -o "StrictHostKeyChecking no" ' + pHost); {FIRE}
  Execute('ssh -o UserKnownHostsFile=/dev/null ' + pHost); {FIRE}
  Execute('winscp.com /command "open sftp://u@h/ -hostkey=*"'); {FIRE}
  curl_easy_setopt(H, CURLOPT_SSH_KNOWNHOSTS, nil); {FIRE}
  Execute('ssh -o UserKnownHostsFile=C:\Data\known_hosts ' + pHost);
  Execute('winscp.com /command "open sftp://u@h/ -hostkey=""ssh-ed25519 255 AbC="""');
  curl_easy_setopt(H, CURLOPT_SSH_KNOWNHOSTS, PAnsiChar(AnsiString(pKnownHosts)));
  curl_easy_setopt(H, CURLOPT_SSH_KEYDATA, nil);
end;

end.
