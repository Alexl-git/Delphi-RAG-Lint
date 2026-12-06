unit DLT.T3s11.VscodeExtensionContract;

/// <summary>Twin of run_vscode_extension_contract.ps1 (PARTIAL): the VS Code client's manifest (editors\vscode\drag-lint\package.json) and its code (extension.js) must agree, and the pieces that exist to survive an engine redeploy must still be there. A static contract check, it never launches VS Code: every contributed command is registered and every registered command is contributed, the restart command is on both sides, an errorHandler with a restart budget above the stock 5 is wired, empty dragLint.databases entries are filtered before they become --db arguments, vscode-languageclient is a declared dependency, dragLint.fullRules is a boolean that defaults to true, extension.js uses lib/serverargs.js and restarts the server when dragLint.fullRules changes, and package-lock.json agrees with package.json on the version.</summary>
/// <remarks>PARTIAL: 18 of the runner's 22 checks (19 when node_modules is installed in the tree, as in the runner). The four checks of the "fullRules" block that evaluate lib/serverargs.js with `node -e` (unset / true / false / databases pairs) stay in the runner: they need node, and a twin that shells out to node is a node-only twin. The two lock-version checks read the lock as JSON (the runner reads it with node). The files are only READ from the repo tree. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_vscode_extension_contract.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11VscodeExtensionContractTest = class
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
    procedure T1ContractCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths;

const
  DIR_REL = 'editors\vscode\drag-lint';
  ID_DECL = 'package.json contributes at least one command';
  ID_REG = 'extension.js registers at least one command';
  ID_ONLY_DECL = 'every contributed command is registered (else "command not found" in the palette)';
  ID_ONLY_REG = 'every registered command is contributed (else it is unreachable from the palette)';
  ID_RESTART = 'the restart command specifically is present on both sides';
  ID_ERRHANDLER = 'an errorHandler is passed in the client options';
  ID_ENUMS = 'CloseAction / ErrorAction are imported (undefined enums would silently no-op)';
  ID_BUDGET = 'the restart budget exceeds the stock 5-crash policy';
  ID_RESTART_RET = 'CloseAction.Restart is actually returned somewhere';
  ID_FILTER = 'empty dragLint.databases entries are filtered before becoming --db args';
  ID_DEP = 'vscode-languageclient is a declared dependency';
  ID_INSTALLED = 'the installed major version is 9 or later (CloseAction lives in /node from 9)';
  ID_FR_BOOL = 'dragLint.fullRules is contributed as a boolean';
  ID_FR_DEFAULT = 'dragLint.fullRules defaults to true (the old default was none)';
  ID_SERVERARGS = 'lib/serverargs.js exists and extension.js uses it';
  ID_FR_RESTART = 'changing dragLint.fullRules restarts the server (a running server keeps its old argv)';
  ID_LOCK_EXISTS = 'package-lock.json exists';
  ID_LOCK_TOP = 'lock top-level version == package.json version (regen: npm install --package-lock-only)';
  ID_LOCK_ROOT = 'lock root package version == package.json version';

function Dir: string;
begin
  Result:= TDLPaths.Repo(DIR_REL);
end;

function InstalledPackage: string;
begin
  Result:= TPath.Combine(Dir, 'node_modules\vscode-languageclient\package.json');
end;

function Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

function Minus(const pA, pB: TArray<string>): string;
begin
  Result:= '';
  for var S: string in pA do
    if not Has(pB, S) then
      Result:= Result + (if Result = '' then '' else ',') + S;
end;

function Join(const pList: TArray<string>): string;
begin
  Result:= string.Join(',', pList);
end;

/// <summary>A member of a JSON object path of objects (nil when any step is missing).</summary>
function Member(pJ: TJSONValue; const pPath: array of string): TJSONValue;
begin
  Result:= pJ;
  for var Step: string in pPath do
  begin
    if Result is not TJSONObject then
      Exit(nil);
    Result:= TJSONObject(Result).GetValue(Step);
  end;
end;

function Text(pJ: TJSONValue): string;
begin
  Result:= (if pJ is TJSONString then TJSONString(pJ).Value else (if pJ = nil then '' else pJ.ToString));
end;

/// <summary>The version members of a package-lock.json: the top-level one and the root package's ("packages" -> "").</summary>
procedure LockVersions(pLock: TJSONValue; out pTop, pRoot: string);
begin
  pTop:= Text(Member(pLock, ['version']));
  pRoot:= '';
  var Pkgs: TJSONValue:= Member(pLock, ['packages']);
  if Pkgs is TJSONObject then
    for var P: TJSONPair in TJSONObject(Pkgs) do
      if P.JsonString.Value = '' then
        pRoot:= Text(Member(P.JsonValue, ['version']));
end;

procedure TDLT3s11VscodeExtensionContractTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Pkg: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Dir, 'package.json'), TEncoding.UTF8));
  try
    var Ext: string:= TFile.ReadAllText(TPath.Combine(Dir, 'extension.js'), TEncoding.UTF8);

    // Manifest and code agree on the contributed commands
    var Declared: TArray<string>:= nil;
    var Cmds: TJSONValue:= Member(Pkg, ['contributes', 'commands']);
    if Cmds is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cmds) do
        Declared:= Declared + [Text(Member(C, ['command']))];
    var Registered: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(Ext, 'registerCommand\(\s*''([^'']+)''') do
      Registered:= Registered + [M.Groups[1].Value];
    FRec.Add(ID_DECL, Length(Declared) >= 1, 'declared=' + Join(Declared));
    FRec.Add(ID_REG, Length(Registered) >= 1, 'registered=' + Join(Registered));
    FRec.Add(ID_ONLY_DECL, Minus(Declared, Registered) = '', 'missing=' + Minus(Declared, Registered));
    FRec.Add(ID_ONLY_REG, Minus(Registered, Declared) = '', 'undeclared=' + Minus(Registered, Declared));
    FRec.Add(ID_RESTART, Has(Declared, 'dragLint.restartServer') and Has(Registered, 'dragLint.restartServer'), '');

    // The redeploy-survival machinery is still wired
    FRec.Add(ID_ERRHANDLER, C4Rx(Ext, 'errorHandler\s*:'), '');
    FRec.Add(ID_ENUMS, C4Rx(Ext, 'CloseAction') and C4Rx(Ext, 'ErrorAction') and C4Rx(Ext, 'require\(''vscode-languageclient/node''\)'), '');
    var Budget: TMatch:= TRegEx.Match(Ext, 'RESTART_BUDGET\s*=\s*(\d+)', [roIgnoreCase]);
    FRec.Add(ID_BUDGET, Budget.Success and (StrToInt(Budget.Groups[1].Value) > 5), 'budget=' + (if Budget.Success then Budget.Groups[1].Value else ''));  // dl:ok magic-literal@3834 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    FRec.Add(ID_RESTART_RET, C4Rx(Ext, 'CloseAction\.Restart'), '');
    FRec.Add(ID_FILTER, C4Rx(Ext, 'databases''\s*\)[\s\S]{0,200}?\.filter\('), '');

    // The declared languageclient dependency supports what the code uses
    var Dep: TJSONValue:= Member(Pkg, ['dependencies', 'vscode-languageclient']);
    FRec.Add(ID_DEP, Dep <> nil, 'range=' + Text(Dep));
    if TFile.Exists(InstalledPackage) then
    begin
      var Inst: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(InstalledPackage, TEncoding.UTF8));
      try
        var Iv: string:= Text(Member(Inst, ['version']));
        FRec.Add(ID_INSTALLED, StrToIntDef(Iv.Split(['.'])[0], 0) >= 9, 'installed=' + Iv);  // dl:ok magic-literal@2f36 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      finally
        Inst.Free;
      end;
    end;

    // Full rules are ON by default (owner ruling 2026-11-05); the four serverargs.js evaluations with node stay in the runner
    var Fr: TJSONValue:= Member(Pkg, ['contributes', 'configuration', 'properties', 'dragLint.fullRules']);
    FRec.Add(ID_FR_BOOL, (Fr <> nil) and (Text(Member(Fr, ['type'])) = 'boolean'), '');
    var Def: TJSONValue:= Member(Fr, ['default']);
    FRec.Add(ID_FR_DEFAULT, (Def is TJSONBool) and TJSONBool(Def).AsBoolean, '');
    FRec.Add(ID_SERVERARGS, TFile.Exists(TPath.Combine(Dir, 'lib\serverargs.js')) and C4Rx(Ext, 'serverargs'), '');
    FRec.Add(ID_FR_RESTART, C4Rx(Ext, 'affectsConfiguration\(.dragLint\.fullRules.\)'), '');

    // package-lock.json agrees with package.json
    var LockPath: string:= TPath.Combine(Dir, 'package-lock.json');
    FRec.Add(ID_LOCK_EXISTS, TFile.Exists(LockPath), '');
    if TFile.Exists(LockPath) then
    begin
      var Lock: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(LockPath, TEncoding.UTF8));
      try
        var Top, Root: string;
        LockVersions(Lock, Top, Root);
        var Ver: string:= Text(Member(Pkg, ['version']));
        FRec.Add(ID_LOCK_TOP, Top = Ver, 'lock=' + Top + ' package=' + Ver);
        FRec.Add(ID_LOCK_ROOT, Root = Ver, 'lock=' + Root);
      finally
        Lock.Free;
      end;
    end;
  finally
    Pkg.Free;
  end;
end;

procedure TDLT3s11VscodeExtensionContractTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11VscodeExtensionContractTest.T1ContractCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= [ID_DECL, ID_REG, ID_ONLY_DECL, ID_ONLY_REG, ID_RESTART, ID_ERRHANDLER, ID_ENUMS, ID_BUDGET, ID_RESTART_RET, ID_FILTER, ID_DEP];
  if TFile.Exists(InstalledPackage) then  // the runner adds this check only when node_modules is installed  // dl:ok heavy-initialization@124a -- REVIEWED 2026-12-06 DTEST3: the optional installed-version check is registered only when node_modules exists in the tree, as the runner runs it only then; one file-existence stat when the unit initialises (no engine, no side effect); same pattern as t3s9 / t3s10
    Ids:= Ids + [ID_INSTALLED];
  Ids:= Ids + [ID_FR_BOOL, ID_FR_DEFAULT, ID_SERVERARGS, ID_FR_RESTART, ID_LOCK_EXISTS, ID_LOCK_TOP, ID_LOCK_ROOT];
  TC4Registry.Add('T1ContractCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s11VscodeExtensionContractTest);

end.
