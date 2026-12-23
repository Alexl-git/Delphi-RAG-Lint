unit uRegTier;

{ 2.3 TAINTREG23 fixture. CLEAN lines carry no taint-* finding of the rule named in the
  marker; FIRES lines carry exactly one. (1) a HKCU read of the host IDE's own settings
  (Software\Embarcadero\BDS\..) and the BDS environment variable are trusted for regex
  and path sinks only; (2) a settings record whose ONE field holds a tainted value does
  not taint a value built from ANOTHER field. }

interface

procedure RegexFromStudioRoot;
procedure RegexFromStudioEnv;
procedure RegexFromOtherApp;
procedure RegexFromStudioRootHklm;
procedure SqlFromStudioRoot;
procedure RegexFromOptionsDb;
procedure RegexFromOptionsLsp;
procedure RegexFromOptionsCopy;
procedure RegexFromEdit;
procedure RegexFromOptionsField;
procedure RegexFromOptionsAlias;
procedure DbParamFromEdit;
procedure DbParamFromConst;
procedure OtherParamFromEdit;

implementation

uses
  System.SysUtils, System.Win.Registry, Winapi.Windows, System.RegularExpressions, Data.DB, FireDAC.Comp.Client,
  Vcl.StdCtrls;

const
  REG_KEY = 'Software\Embarcadero\BDS\37.0';
  OTHER_KEY = 'Software\OtherVendor\OtherApp';

type
  TOpts = record
    Lsp: string;
    Db: string;
    Limit: Integer;
  end;

  TOptsAlias = TOpts;

  TOptsUser = class
  strict private
    FOpts: TOpts;
  public
    constructor Create(const pOpts: TOpts);
    procedure Check;
  end;

var
  Edit1: TEdit;
  Q: TFDQuery;
  Conn: TFDConnection;

function StudioRoot: string;
var
  Reg: TRegistry;
begin
  Result:= '';
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(REG_KEY) then
      Result:= Reg.ReadString('RootDir');
  finally
    Reg.Free;
  end;
end;

function OtherAppRoot: string;
var
  Reg: TRegistry;
begin
  Result:= '';
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(OTHER_KEY) then
      Result:= Reg.ReadString('RootDir');
  finally
    Reg.Free;
  end;
end;

function StudioRootHklm: string;
var
  Reg: TRegistry;
begin
  Result:= '';
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_LOCAL_MACHINE;
    if Reg.OpenKeyReadOnly('Software\Embarcadero\BDS\37.0') then
      Result:= Reg.ReadString('RootDir');
  finally
    Reg.Free;
  end;
end;

procedure RegexFromStudioRoot;
begin
  if TRegEx.IsMatch('abc', StudioRoot) then Exit; // CLEAN taint-regex-injection
end;

procedure RegexFromStudioEnv;
begin
  if TRegEx.IsMatch('abc', GetEnvironmentVariable('BDS')) then Exit; // CLEAN taint-regex-injection
end;

procedure RegexFromOtherApp;
begin
  if TRegEx.IsMatch('abc', OtherAppRoot) then Exit; // FIRES taint-regex-injection
end;

procedure RegexFromStudioRootHklm;
begin
  if TRegEx.IsMatch('abc', StudioRootHklm) then Exit; // FIRES taint-regex-injection
end;

procedure SqlFromStudioRoot;
begin
  Q.SQL.Text:= 'select * from t where p = ''' + StudioRoot + ''''; // FIRES taint-sql-injection
end;

procedure ReadOpts(out pOpts: TOpts);
begin
  pOpts:= Default(TOpts);
  pOpts.Lsp:= GetEnvironmentVariable('LSP_EXE');
  pOpts.Db:= 'index.sqlite';
  pOpts.Limit:= 10;
end;

function DbOf(const pOpts: TOpts): string;
begin
  if pOpts.Db <> '' then Exit(pOpts.Db);
  Result:= 'default.sqlite';
end;

function LspOf(const pOpts: TOpts): string;
begin
  Result:= pOpts.Lsp;
end;

function CopyOpts(const pOpts: TOpts): TOpts;
begin
  Result:= pOpts;
end;

function CopyAlias(const pOpts: TOpts): TOptsAlias;
begin
  Result:= pOpts;
end;

procedure UseAlias(const pOpts: TOpts);
begin
  var C: TOptsAlias:= CopyAlias(pOpts);
  var D: string:= C.Lsp;
  if TRegEx.IsMatch('abc', D) then Exit; // FIRES taint-regex-injection
end;

procedure UseDb(const pOpts: TOpts);
begin
  var D: string:= DbOf(pOpts);
  if TRegEx.IsMatch('abc', D) then Exit; // CLEAN taint-regex-injection
end;

procedure UseLsp(const pOpts: TOpts);
begin
  var D: string:= LspOf(pOpts);
  if TRegEx.IsMatch('abc', D) then Exit; // FIRES taint-regex-injection
end;

procedure UseCopy(const pOpts: TOpts);
begin
  var C: TOpts:= CopyOpts(pOpts);
  var D: string:= C.Lsp;
  if TRegEx.IsMatch('abc', D) then Exit; // FIRES taint-regex-injection
end;

procedure RegexFromOptionsDb;
var
  O: TOpts;
begin
  ReadOpts(O);
  UseDb(O);
end;

procedure RegexFromOptionsLsp;
var
  O: TOpts;
begin
  ReadOpts(O);
  UseLsp(O);
end;

procedure RegexFromOptionsCopy;
var
  O: TOpts;
begin
  ReadOpts(O);
  UseCopy(O);
end;

procedure UseDbField(const pOpts: TOpts);
begin
  if TRegEx.IsMatch('abc', DbOf(pOpts)) then Exit; // CLEAN taint-regex-injection
end;

constructor TOptsUser.Create(const pOpts: TOpts);
begin
  inherited Create;
  FOpts:= pOpts;
end;

procedure TOptsUser.Check;
begin
  UseDbField(FOpts);
end;

procedure RegexFromOptionsField;
var
  O: TOpts;
begin
  ReadOpts(O);
  var U: TOptsUser:= TOptsUser.Create(O);
  try
    U.Check;
  finally
    U.Free;
  end;
end;

procedure RegexFromOptionsAlias;
var
  O: TOpts;
begin
  ReadOpts(O);
  UseAlias(O);
end;

procedure RegexFromEdit;
begin
  if TRegEx.IsMatch('abc', Edit1.Text) then Exit; // FIRES taint-regex-injection
end;

procedure DbParamFromEdit;
begin
  Conn.Params.Values['Database']:= Edit1.Text; // FIRES taint-path-traversal
end;

procedure DbParamFromConst;
begin
  Conn.Params.Values['Database']:= 'app.fdb'; // CLEAN taint-path-traversal
end;

procedure OtherParamFromEdit;
begin
  Conn.Params.Values['User_Name']:= Edit1.Text; // CLEAN taint-path-traversal
end;

end.
