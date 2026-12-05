unit uTaint167;

{ v167 RC-G5 fixture: taint-format-string (CWE-134), taint-open-redirect (CWE-601) and
  taint-regex-injection (CWE-1333) over the BUILT-IN rules\taint-*.json rows (no --config).
  The stub types stand in for the VCL / RTL / WebBroker / Indy / RegularExpressions types the
  catalogue rows name, so the fixture indexes without a library DB. Every line the runner
  asserts carries a unique marker text (run_v167_RCG5.ps1 finds lines by text, not number). }

interface

type
  TEdit = class
  public
    Text: string;
  end;

  Exception = class
  public
    constructor CreateFmt(const AMsg: string; const AArgs: array of const);
  end;

  EApp = class(Exception)
  end;

  TStringBuilder = class
  public
    function AppendFormat(const AFormat: string; const AArgs: array of const): TStringBuilder;
    function Append(const AValue: string): TStringBuilder;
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
    Location: string;
    procedure SendRedirect(const AUri: string);
  end;

  TIdHTTPRequestInfo = class
  public
    Params: TStrings;
  end;

  TIdHTTPResponseInfo = class
  public
    Location: string;
    procedure Redirect(const AUrl: string);
  end;

  TRegEx = record
  public
    constructor Create(const APattern: string);
    function Replace(const AInput, AReplacement: string): string; overload;
    class function Replace(const AInput, APattern, AReplacement: string): string; overload; static;
    class function IsMatch(const AInput, APattern: string): Boolean; static;
    class function Escape(const AStr: string; AUseWildCards: Boolean = False): string; static;
  end;

  TPerlRegEx = class
  public
    RegEx: string;
  end;

  TForm1 = class
  public
    Edit1: TEdit;
    Caption: string;
    procedure FmtBad;
    procedure FmtCreateFmtBad;
    procedure FmtViaHelper;
    procedure FmtStrBad;
    procedure FmtBuilderBad;
    procedure FmtGood;
    procedure FmtParamStr;
    procedure FmtSanitized;
    procedure FmtBuilderAppend;
    procedure FmtArgCount;
    procedure RegexBad;
    procedure RegexCreateBad;
    procedure RegexReplaceStaticBad;
    procedure RegexPerlBad;
    procedure RegexInputOnly;
    procedure RegexEscaped;
    procedure RegexInstanceReplace;
  end;

  TWebModule1 = class
  public
    Request: TWebRequest;
    Response: TWebResponse;
    procedure RedirectBad;
    procedure RedirectLocationBad;
    procedure RedirectConst;
    procedure ContentConst;
    procedure ContentTainted;
  end;

  TIdServer1 = class
  public
    RequestInfo: TIdHTTPRequestInfo;
    procedure CommandGet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure CommandGetLocation(AResponseInfo: TIdHTTPResponseInfo);
    procedure CommandGetParamGap(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure ActionParamGap(Sender: TObject; ARequest: TWebRequest; AResponse: TWebResponse; var Handled: Boolean);
  end;

implementation

function FmtHelper(const AFormat: string; ACount: Integer): string;
begin
  Result := Format(AFormat, [ACount]); { fmt-helper-sink }
end;

procedure TForm1.FmtBad;
var
  S: string;
  N: Integer;
begin
  N := 1;
  S := Format(Edit1.Text, [N]); { fmt-direct-bad }
  Caption := S;
end;

procedure TForm1.FmtCreateFmtBad;
var
  N: Integer;
begin
  N := 2;
  raise EApp.CreateFmt(Edit1.Text, [N]); { fmt-createfmt-bad }
end;

procedure TForm1.FmtViaHelper;
begin
  Caption := FmtHelper(Edit1.Text, 1);
end;

procedure TForm1.FmtStrBad;
var
  S: string;
begin
  FmtStr(S, Edit1.Text, [3]); { fmt-fmtstr-bad }
  Caption := S;
end;

procedure TForm1.FmtBuilderBad;
var
  SB: TStringBuilder;
begin
  SB := TStringBuilder.Create;
  SB.AppendFormat(Edit1.Text, [4]); { fmt-builder-bad }
end;

procedure TForm1.FmtGood;
var
  S: string;
  N: Integer;
begin
  N := 5;
  S := Format('%s: %d', [Edit1.Text, N]); { fmt-literal-good }
  Caption := S;
end;

procedure TForm1.FmtParamStr;
var
  S: string;
begin
  S := Format(ParamStr(1), []); { fmt-paramstr-near }
  Caption := S;
end;

procedure TForm1.FmtSanitized;
var
  S: string;
begin
  S := Format(StrToInt(Edit1.Text).ToString, []); { fmt-sanitized-near }
  Caption := S;
end;

procedure TForm1.FmtBuilderAppend;
var
  SB: TStringBuilder;
begin
  SB := TStringBuilder.Create;
  SB.Append(Edit1.Text); { fmt-append-near }
end;

procedure TForm1.FmtArgCount;
var
  S: string;
  N: Integer;
begin
  N := 6;
  S := Format('%d %d', [N]); { near-control-argcount }
  Caption := S;
end;

procedure TForm1.RegexBad;
var
  S: string;
begin
  S := 'abc';
  if TRegEx.IsMatch(S, Edit1.Text) then { regex-ismatch-bad }
    Caption := S;
end;

procedure TForm1.RegexCreateBad;
var
  R: TRegEx;
begin
  R := TRegEx.Create(Edit1.Text); { regex-create-bad }
  Caption := R.Replace('a', 'b');
end;

procedure TForm1.RegexReplaceStaticBad;
begin
  Caption := TRegEx.Replace('abc', Edit1.Text, 'x'); { regex-replace-static-bad }
end;

procedure TForm1.RegexPerlBad;
var
  P: TPerlRegEx;
begin
  P := TPerlRegEx.Create;
  P.RegEx := Edit1.Text; { regex-perl-bad }
end;

procedure TForm1.RegexInputOnly;
begin
  if TRegEx.IsMatch(Edit1.Text, '^\d+$') then { regex-input-good }
    Caption := 'digits';
end;

procedure TForm1.RegexEscaped;
var
  S: string;
begin
  S := 'abc';
  if TRegEx.IsMatch(S, TRegEx.Escape(Edit1.Text)) then { regex-escaped-near }
    Caption := S;
end;

procedure TForm1.RegexInstanceReplace;
var
  R: TRegEx;
  S: string;
begin
  R := TRegEx.Create('a+');
  S := 'aaa';
  Caption := R.Replace(S, Edit1.Text); { regex-instance-replace-near }
end;

procedure TWebModule1.RedirectBad;
begin
  Response.SendRedirect(Request.QueryFields.Values['u']); { redirect-send-bad }
end;

procedure TWebModule1.RedirectLocationBad;
begin
  Response.Location := Request.QueryFields.Values['next']; { redirect-location-bad }
end;

procedure TWebModule1.RedirectConst;
begin
  Response.SendRedirect('/home'); { redirect-const-near }
end;

procedure TWebModule1.ContentConst;
begin
  Response.Content := 'x'; { content-const-near }
end;

procedure TWebModule1.ContentTainted;
begin
  Response.Content := Request.QueryFields.Values['c']; { content-tainted-html }
end;

procedure TIdServer1.CommandGet(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  AResponseInfo.Redirect(RequestInfo.Params.Values['next']); { redirect-indy-bad }
end;

procedure TIdServer1.CommandGetLocation(AResponseInfo: TIdHTTPResponseInfo);
begin
  AResponseInfo.Location := RequestInfo.Params.Values['to']; { redirect-indy-location-bad }
end;

{ EXT168 gap (not asserted): a member chain rooted at a PARAMETER emits only the `param` data_flows
  row (src_kind param, no `ref` rows for Params / QueryFields), so a catalogued source read through a
  handler parameter is never seen -- for every taint rule, not only this lane's. }
procedure TIdServer1.CommandGetParamGap(ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  AResponseInfo.Redirect(ARequestInfo.Params.Values['next']); { redirect-indy-param-gap }
end;

procedure TIdServer1.ActionParamGap(Sender: TObject; ARequest: TWebRequest; AResponse: TWebResponse; var Handled: Boolean);
begin
  AResponse.SendRedirect(ARequest.QueryFields.Values['u']); { redirect-web-param-gap }
  Handled := True;
end;

end.
