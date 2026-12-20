unit uParamChain;

{ v167 EXT-PARAMCHAIN fixture (INBOX-param-chain-member-reads): a member chain rooted at a
  routine PARAMETER (ARequestInfo.Params.Values[..]) gets one data_flows 'ref' source row per
  member read, like the same chain rooted at a field, so a catalogued source read through a
  handler parameter is visible to the taint rules. A chain rooted at a LOCAL is unchanged.
  The stub types stand in for WebBroker / Indy, so the fixture indexes without a library DB.
  DLTester DLT.T4bs6.ExtParamchain finds every asserted line by its marker text, not its number. }

interface

type
  TPcList = class
  private
    function GetValue(const AName: string): string;
  public
    property Values[const AName: string]: string read GetValue;
  end;

  TPcRequest = class
  private
    FParams: TPcList;
  public
    property Params: TPcList read FParams;
  end;

  TPcResponse = class
  public
    Location: string;
    procedure Redirect(const AUrl: string);
  end;

  TStrings = class
  public
    function GetValue(const AName: string): string;
    property Values[const AName: string]: string read GetValue;
  end;

  TWebRequest = class
  public
    QueryFields: TStrings;
  end;

  TWebResponse = class
  public
    Content: string;
  end;

  TIdHTTPRequestInfo = class
  public
    Params: TStrings;
  end;

  TIdHTTPResponseInfo = class
  public
    ContentText: string;
  end;

  TPcServer = class
  private
    FReq: TPcRequest;
    FRequest: TWebRequest;
    FResponse: TWebResponse;
  public
    procedure ParamRooted(ARequestInfo: TPcRequest; AResponseInfo: TPcResponse);
    procedure ConstParamRooted(const ARequestInfo: TPcRequest; AResponseInfo: TPcResponse);
    procedure VarParamRooted(var ARequestInfo: TPcRequest; AResponseInfo: TPcResponse);
    procedure LocalRooted(AResponseInfo: TPcResponse);
    procedure FieldRooted(AResponseInfo: TPcResponse);
    procedure WebParam(Sender: TObject; ARequest: TWebRequest; AResponse: TWebResponse; var Handled: Boolean);
    procedure IndyParam(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure WebField;
    procedure WebParamNonSource(ARequest: TPcRequest; AResponse: TWebResponse);
  end;

implementation

function TPcList.GetValue(const AName: string): string;
begin
  Result := AName;
end;

procedure TPcResponse.Redirect(const AUrl: string);
begin
  Location := AUrl;
end;

function TStrings.GetValue(const AName: string): string;
begin
  Result := AName;
end;

procedure TPcServer.ParamRooted(ARequestInfo: TPcRequest; AResponseInfo: TPcResponse);
begin
  AResponseInfo.Redirect(ARequestInfo.Params.Values['next']); { pc-param-arg }
  AResponseInfo.Location := ARequestInfo.Params.Values['to']; { pc-param-write }
end;

procedure TPcServer.ConstParamRooted(const ARequestInfo: TPcRequest; AResponseInfo: TPcResponse);
begin
  AResponseInfo.Redirect(ARequestInfo.Params.Values['next']); { pc-constparam-arg }
end;

procedure TPcServer.VarParamRooted(var ARequestInfo: TPcRequest; AResponseInfo: TPcResponse);
begin
  AResponseInfo.Redirect(ARequestInfo.Params.Values['next']); { pc-varparam-arg }
end;

procedure TPcServer.LocalRooted(AResponseInfo: TPcResponse);
var
  LReq: TPcRequest;
begin
  LReq := FReq;
  AResponseInfo.Redirect(LReq.Params.Values['next']); { pc-local-arg }
end;

procedure TPcServer.FieldRooted(AResponseInfo: TPcResponse);
begin
  AResponseInfo.Redirect(FReq.Params.Values['next']); { pc-field-arg }
end;

procedure TPcServer.WebParam(Sender: TObject; ARequest: TWebRequest; AResponse: TWebResponse; var Handled: Boolean);
begin
  AResponse.Content := ARequest.QueryFields.Values['c']; { pc-web-param-html }
  Handled := True;
end;

procedure TPcServer.IndyParam(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  AResponseInfo.ContentText := ARequestInfo.Params.Values['x']; { pc-indy-param-html }
end;

procedure TPcServer.WebField;
begin
  FResponse.Content := FRequest.QueryFields.Values['c']; { pc-web-field-html }
end;

procedure TPcServer.WebParamNonSource(ARequest: TPcRequest; AResponse: TWebResponse);
begin
  AResponse.Content := ARequest.Params.Values['c']; { pc-param-nonsource-html }
end;

end.