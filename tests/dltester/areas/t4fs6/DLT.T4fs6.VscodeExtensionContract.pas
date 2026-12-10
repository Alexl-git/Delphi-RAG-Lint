unit DLT.T4fs6.VscodeExtensionContract;

/// <summary>Twin of run_vscode_extension_contract.ps1: the VS Code client's manifest (package.json) and its code (extension.js) must agree and the
/// pieces that exist to survive an engine redeploy must still be there. Every contributed command is registered and the reverse (a command
/// contributed but not registered is "command not found" in the palette), dragLint.restartServer exists on both sides, an errorHandler with a
/// restart budget above the stock 5 is passed, CloseAction / ErrorAction come from vscode-languageclient/node, CloseAction.Restart is returned,
/// empty dragLint.databases entries are filtered before becoming --db arguments, vscode-languageclient 9+ is declared, dragLint.fullRules is a
/// boolean contributed with default true and extension.js restarts on its change, and package-lock.json carries the package.json version.</summary>
/// <remarks>20 tests: the runner's 19 static Check lines (the installed-version / declared-range pair is one id) plus one manifest-parses guard. EDITOR-ONLY (node, never
/// run): the four lib\serverargs.js buildArgs checks (unset / true / false / databases beside --full-rules). A static contract check, as the
/// runner: nothing is launched. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_vscode_extension_contract.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6VscodeExtensionContractTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1VscodeExtensionContractCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4fs6.Common;

const
  ID_C1 = 'package.json contributes at least one command';
  ID_C2 = 'extension.js registers at least one command';
  ID_C3 = 'every contributed command is registered (else "command not found" in the palette)';
  ID_C4 = 'every registered command is contributed (else it is unreachable from the palette)';
  ID_C5 = 'the restart command specifically is present on both sides';
  ID_R1 = 'an errorHandler is passed in the client options';
  ID_R2 = 'CloseAction / ErrorAction are imported (undefined enums would silently no-op)';
  ID_R3 = 'the restart budget exceeds the stock 5-crash policy';
  ID_R4 = 'CloseAction.Restart is actually returned somewhere';
  ID_R5 = 'empty dragLint.databases entries are filtered before becoming --db args';
  ID_D1 = 'vscode-languageclient is a declared dependency';
  ID_D2 = 'the languageclient major version is 9 or later (installed, else the declared range lower bound)';
  ID_F1 = 'dragLint.fullRules is contributed as a boolean';
  ID_F2 = 'dragLint.fullRules defaults to true (the old default was none)';
  ID_F3 = 'lib/serverargs.js exists and extension.js uses it';
  ID_S1 = 'unset setting (nothing saved) runs the server WITH --full-rules';
  ID_S2 = 'true runs the server with --full-rules';
  ID_S3 = 'false (user switched it off) runs the plain lsp with NO --full-rules';
  ID_S4 = 'databases still become --db pairs beside --full-rules';
  SERVERARGS_JS = 'const a=require(process.argv[1]);const o=[a.buildArgs([],undefined),a.buildArgs([],true),a.buildArgs([],false),a.buildArgs([process.argv[2]],true)];console.log(JSON.stringify({r:o}))';
  ID_F4 = 'changing dragLint.fullRules restarts the server (a running server keeps its old argv)';
  ID_L1 = 'package-lock.json exists';
  ID_L2 = 'lock top-level version == package.json version (regen: npm install --package-lock-only)';
  ID_L3 = 'lock root package version == package.json version';
  ID_L4 = 'package.json has a parseable manifest';
  EXT_DIR = 'editors\vscode\drag-lint\';
  STOCK_RESTARTS = 5;
  MIN_MAJOR = 9;
  SERVERARGS_ROWS = 4;

function MajorOf(const pText: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, '\d+');
  Result:= (if M.Success then StrToInt(M.Value) else -1);
end;

/// <summary>The sorted-insensitive membership test of pItem in a list.</summary>
function InList(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S = pItem then
      Exit(True);
end;

/// <summary>The commands registered by extension.js: registerCommand( 'name'.</summary>
function Registered(const pExt: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pExt, 'registerCommand\(\s*''([^'']+)''') do
    Result:= Result + [M.Groups[1].Value];
end;

function Declared(pPkg: TJSONObject): TArray<string>;
begin
  Result:= nil;
  var C: TJSONArray:= pPkg.GetValue<TJSONArray>('contributes.commands', nil);
  if C <> nil then
    for var E: TJSONValue in C do
      Result:= Result + [E.GetValue<string>('command', '')];
end;

function Missing(const pFrom, pIn: TArray<string>): Integer;
begin
  Result:= 0;
  for var S: string in pFrom do
    if not InList(pIn, S) then
      Inc(Result);
end;

/// <summary>The four lib\serverargs.js buildArgs checks of the runner (node -e, one JSON row per call), recorded into pRec.</summary>
procedure ServerArgs(pRec: TC4Rec);
begin
  var Sa: string:= TDLPaths.Repo(EXT_DIR + 'lib\serverargs.js');
  var Rows: TArray<string>:= nil;
  var Raw: string:= '';
  if TFile.Exists(Sa) then
  begin
    var R: TDLProcResult:= TS6.NodeRun(['-e', SERVERARGS_JS, Sa, 'X.sqlite']);
    Raw:= Trim(R.Both);
    var Doc: TJSONObject:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
    try
      var Arr: TJSONArray:= (if Doc = nil then nil else Doc.GetValue<TJSONArray>('r', nil));
      if Arr <> nil then
        for var Row: TJSONValue in Arr do
        begin
          var Words: string:= '';
          for var W: TJSONValue in TJSONArray(Row) do
            Words:= Words + (if Words = '' then '' else ' ') + W.Value;
          Rows:= Rows + [Words];
        end;
    finally
      Doc.Free;
    end;
  end;
  var Need: Boolean:= Length(Rows) = SERVERARGS_ROWS;
  var D: string:= 'rows=' + IntToStr(Length(Rows)) + ' ' + Raw;
  pRec.Add(ID_S1, Need and (' ' + Rows[0] + ' ').Contains(' --full-rules '), D);
  pRec.Add(ID_S2, Need and (' ' + Rows[1] + ' ').Contains(' --full-rules '), D);
  pRec.Add(ID_S3, Need and (Rows[2] = 'lsp'), D);
  pRec.Add(ID_S4, Need and (Rows[3] = 'lsp --db X.sqlite --full-rules'), D);
end;

procedure TDLT4fs6VscodeExtensionContractTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var PkgText: string:= TS6.Repo(EXT_DIR + 'package.json');
  var Ext: string:= TS6.Repo(EXT_DIR + 'extension.js');
  var Pkg: TJSONObject:= TJSONObject.ParseJSONValue(PkgText) as TJSONObject;
  try
    FRec.Add(ID_L4, (Pkg <> nil) and (Ext <> ''));
    if Pkg = nil then
      Exit;
    var Dec: TArray<string>:= Declared(Pkg);
    var Reg: TArray<string>:= Registered(Ext);
    FRec.Add(ID_C1, Length(Dec) >= 1, 'declared=' + string.Join(',', Dec));
    FRec.Add(ID_C2, Length(Reg) >= 1, 'registered=' + string.Join(',', Reg));
    FRec.Add(ID_C3, Missing(Dec, Reg) = 0, 'missing=' + IntToStr(Missing(Dec, Reg)));
    FRec.Add(ID_C4, Missing(Reg, Dec) = 0, 'undeclared=' + IntToStr(Missing(Reg, Dec)));
    FRec.Add(ID_C5, InList(Dec, 'dragLint.restartServer') and InList(Reg, 'dragLint.restartServer'));
    FRec.Add(ID_R1, TS6.Has(Ext, 'errorHandler\s*:'));
    FRec.Add(ID_R2, Ext.Contains('CloseAction') and Ext.Contains('ErrorAction') and Ext.Contains('require(''vscode-languageclient/node'')'));
    var Budget: TMatch:= TRegEx.Match(Ext, 'RESTART_BUDGET\s*=\s*(\d+)');
    FRec.Add(ID_R3, Budget.Success and (StrToInt(Budget.Groups[1].Value) > STOCK_RESTARTS), 'budget=' + Budget.Groups[1].Value);
    FRec.Add(ID_R4, Ext.Contains('CloseAction.Restart'));
    FRec.Add(ID_R5, TRegEx.IsMatch(Ext, 'databases''\s*\)[\s\S]{0,200}?\.filter\('));
    var Dep: string:= Pkg.GetValue<string>('dependencies.vscode-languageclient', '');
    FRec.Add(ID_D1, Dep <> '', 'range=' + Dep);
    var Installed: string:= TDLPaths.Repo(EXT_DIR + 'node_modules\vscode-languageclient\package.json');
    if TFile.Exists(Installed) then
    begin
      var Iv: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Installed, TEncoding.UTF8)) as TJSONObject;
      try
        FRec.Add(ID_D2, (Iv <> nil) and (MajorOf(Iv.GetValue<string>('version', '')) >= MIN_MAJOR), 'installed');
      finally
        Iv.Free;
      end;
    end
    else
      FRec.Add(ID_D2, MajorOf(Dep) >= MIN_MAJOR, 'declared=' + Dep + ' (node_modules absent)');
    var Fr: TJSONValue:= Pkg.GetValue<TJSONValue>('contributes.configuration.properties', nil);
    var Prop: TJSONValue:= (if Fr is TJSONObject then TJSONObject(Fr).GetValue('dragLint.fullRules') else nil);
    FRec.Add(ID_F1, (Prop <> nil) and (Prop.GetValue<string>('type', '') = 'boolean'));
    FRec.Add(ID_F2, (Prop <> nil) and (Prop.GetValue<TJSONValue>('default', nil) is TJSONTrue));
    FRec.Add(ID_F3, TFile.Exists(TDLPaths.Repo(EXT_DIR + 'lib\serverargs.js')) and Ext.Contains('serverargs'));
    ServerArgs(FRec);
    FRec.Add(ID_F4, TRegEx.IsMatch(Ext, 'affectsConfiguration\(.dragLint\.fullRules.\)'));
    var LockText: string:= TS6.Repo(EXT_DIR + 'package-lock.json');
    FRec.Add(ID_L1, LockText <> '');
    if LockText <> '' then
    begin
      var Lk: TJSONObject:= TJSONObject.ParseJSONValue(LockText) as TJSONObject;
      try
        var Ver: string:= Pkg.GetValue<string>('version', '');
        var Top: string:= (if Lk = nil then '' else Lk.GetValue<string>('version', ''));
        var Packages: TJSONValue:= (if Lk = nil then nil else Lk.GetValue('packages'));
        var Root: TJSONValue:= (if Packages is TJSONObject then TJSONObject(Packages).GetValue('') else nil);
        var RootVer: string:= (if Root = nil then '' else Root.GetValue<string>('version', ''));
        FRec.Add(ID_L2, Top = Ver, 'lock=' + Top + ' package=' + Ver);
        FRec.Add(ID_L3, RootVer = Ver, 'lock=' + RootVer);
      finally
        Lk.Free;
      end;
    end;
  finally
    Pkg.Free;
  end;
end;

procedure TDLT4fs6VscodeExtensionContractTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6VscodeExtensionContractTest.T1VscodeExtensionContractCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1VscodeExtensionContractCheck', [ID_L4, ID_C1, ID_C2, ID_C3, ID_C4, ID_C5, ID_R1, ID_R2, ID_R3, ID_R4, ID_R5, ID_D1, ID_D2, ID_F1, ID_F2, ID_F3,
    ID_S1, ID_S2, ID_S3, ID_S4, ID_F4, ID_L1, ID_L2, ID_L3]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6VscodeExtensionContractTest);

end.
