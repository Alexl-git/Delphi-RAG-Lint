unit uPcLocal;

{ v169 PARAMCHAIN-LOCAL fixture: a member chain rooted at a LOCAL that aliases a routine PARAMETER
  (LReq := ARequestInfo; LReq.Params.Values[..] and the inline `var R := ARequestInfo`) stores the same
  data_flows 'ref' source rows as the chain rooted at the parameter itself (1.67 EXT-PARAMCHAIN).
  Stub Indy types, no library DB. run_v169_EXT_PARAMCHAIN_LOCAL.ps1 finds lines by marker text. }

interface

type
  TStrings = class
  public
    function GetValue(const AName: string): string;
    property Values[const AName: string]: string read GetValue;
  end;

  TIdHTTPRequestInfo = class
  public
    Params: TStrings;
  end;

  TIdHTTPResponseInfo = class
  public
    ContentText: string;
  end;

  TPlServer = class
  public
    procedure ParamRooted(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure LocalFromParam(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure InlineFromParam(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
  end;

implementation

function TStrings.GetValue(const AName: string): string;
begin
  Result := AName;
end;

procedure TPlServer.ParamRooted(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  AResponseInfo.ContentText := ARequestInfo.Params.Values['x']; { pl-param }
end;

procedure TPlServer.LocalFromParam(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
var
  LReq: TIdHTTPRequestInfo;
begin
  LReq := ARequestInfo;
  AResponseInfo.ContentText := LReq.Params.Values['x']; { pl-local }
end;

procedure TPlServer.InlineFromParam(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  var R := ARequestInfo;
  AResponseInfo.ContentText := R.Params.Values['x']; { pl-inline }
end;

end.