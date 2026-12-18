unit DLT.T170r.DataMod1;

/// <summary>Twin of run_v167_DATAMOD1.ps1 (1.67 DATAMOD-1, data-module tooling slice D1). Fixture tests\fixtures\v167\DATAMOD1: data module DmMain (conn,
/// trn, qryCust, updCust, dsCust, qryOrders, qryUnused), data module DmOther (links into dmMain), form FrmCust (binds dmMain datasets, a STRING Hint that is no
/// binding) and form FrmOther with its OWN qryCust (the homonym). G1: `usages` / `impact` count the .dfm properties that name a component (U1..U7, I1..I3);
/// D1: `datamodule report` (R1..R10: counts, connection / transaction groups, one component in full, unused, consumers, links out, name lookup by class /
/// unit, a form, the text report) and its exit codes (E1..E3).</summary>
/// <remarks>All 25 checks of the runner, one test case each (the ids are the runner's messages). The fixture is copied into a scratch folder and indexed
/// into a scratch DB. Category t170r.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v167_DATAMOD1.ps1 twin.</summary>
  [TestFixture]
  [Category('t170r')]
  TDLT170rDataMod1Test = class
  strict private
    FRec: TS8Rec;
    FExe: string;
    FDb: string;
    FR: TJSONValue;
    FOwned: TObjectList<TJSONValue>;
    function Json(const pArgs: array of string): TJSONValue;
    procedure UsageChecks;
    procedure ImpactChecks;
    procedure ModuleChecks;
    procedure ComponentChecks;
    procedure ReachChecks;
    procedure ExitChecks;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1DataModCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170r.Common;

const
  CTimeoutMs = 600000;

/// <summary>True when every element of an array path sits in the file with the given leaf name.</summary>
function AllInFile(pV: TJSONValue; const pPath, pLeaf: string): Boolean;
begin
  Result:= True;
  for var I: TJSONValue in TJ170.Items(pV, pPath) do
    if TJ170.Leaf(TJ170.Str(I, 'file')) <> pLeaf then
      Exit(False);
end;

/// <summary>The sorted "leaf=sites" list of a consumers array.</summary>
function Consumers(pV: TJSONValue; const pPath: string): string;
begin
  var L: TArray<string>:= nil;
  for var I: TJSONValue in TJ170.Items(pV, pPath) do
    L:= L + [TJ170.Leaf(TJ170.Str(I, 'file')) + '=' + TJ170.Str(I, 'sites')];
  TArray.Sort<string>(L, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  Result:= string.Join(',', L);
end;

/// <summary>The component of a report by name, or nil.</summary>
function Comp(pV: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  for var I: TJSONValue in TJ170.Items(pV, 'components') do
    if TJ170.Str(I, 'name') = pName then
      Exit(I);
end;

/// <summary>The comma-joined leaf file names of the dfm_bindings of a usages answer.</summary>
function BindingFiles(pV: TJSONValue): string;
begin
  var L: TArray<string>:= nil;
  for var I: TJSONValue in TJ170.Items(pV, 'dfm_bindings') do
    L:= L + [TJ170.Leaf(TJ170.Str(I, 'file'))];
  Result:= string.Join(',', L);
end;

/// <summary>How many dfm_bindings of an answer sit in a file (leaf name), optionally for an object / on a line ('' = any).</summary>
function CountBindings(pV: TJSONValue; const pLeaf, pObject, pLine: string): Integer;
begin
  Result:= 0;
  for var I: TJSONValue in TJ170.Items(pV, 'dfm_bindings') do
    if (TJ170.Leaf(TJ170.Str(I, 'file')) = pLeaf) and ((pObject = '') or (TJ170.Str(I, 'object') = pObject)) and ((pLine = '') or (TJ170.Str(I, 'line') = pLine)) then
      Inc(Result);
end;

/// <summary>The members of the named group (connection / transaction) of the report.</summary>
function GroupMembers(pV: TJSONValue; const pPath, pName: string): string;
begin
  Result:= '';
  for var I: TJSONValue in TJ170.Items(pV, pPath) do
    if TJ170.Str(I, 'name') = pName then
      Exit(TJ170.Names(I, 'members', ''));
end;

function TDLT170rDataMod1Test.Json(const pArgs: array of string): TJSONValue;
begin
  Result:= TJ170.Parse(TDLProcess.Run(FExe, pArgs, '', CTimeoutMs).StdOut);
  FOwned.Add(Result);
end;

procedure TDLT170rDataMod1Test.UsageChecks;
begin
  var U1: TJSONValue:= Json(['usages', '--name', 'qryCust', '--db', FDb, '--json']);
  var U1Count: Integer:= Length(TJ170.Items(U1, 'dfm_bindings'));
  FRec.Add('U1 usages qryCust (project): 3 dfm bindings in DmMain/FrmCust/FrmOther', (U1Count = 3) and (BindingFiles(U1) = 'DmMain.dfm,FrmCust.dfm,FrmOther.dfm'),  // dl:ok magic-literal@0e02 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
    'got ' + BindingFiles(U1));
  var U2: TJSONValue:= Json(['usages', '--name', 'DmMain.TdmMain.qryCust', '--db', FDb, '--json']);
  var U2Count: Integer:= Length(TJ170.Items(U2, 'dfm_bindings'));
  FRec.Add('U2 usages DmMain.TdmMain.qryCust (symbol): 2, the FrmOther homonym left out', (U2Count = 2) and (CountBindings(U2, 'FrmOther.dfm', '', '') = 0),
    'got ' + IntToStr(U2Count));
  FRec.Add('U2 positive control: the FrmOther binding exists at project scope', CountBindings(U1, 'FrmOther.dfm', 'dsLocal', '') = 1);
  var U3: TJSONValue:= Json(['usages', '--name', 'dmMain', '--db', FDb, '--json']);
  var Cross: Integer:= 0;
  for var I: TJSONValue in TJ170.Items(U3, 'dfm_bindings') do
    if TJ170.Str(I, 'cross_file') = 'true' then
      Inc(Cross);
  FRec.Add('U3 usages dmMain: 4 cross-file dfm bindings', (Length(TJ170.Items(U3, 'dfm_bindings')) = 4) and (Cross = 4),  // dl:ok magic-literal@069c -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
    'got ' + IntToStr(Length(TJ170.Items(U3, 'dfm_bindings'))) + ': ' + TJ170.Names(U3, 'dfm_bindings', 'value'));
  var U4: TJSONValue:= Json(['usages', '--name', 'conn', '--db', FDb, '--json']);
  FRec.Add('U4 usages conn: 6 dfm bindings', Length(TJ170.Items(U4, 'dfm_bindings')) = 6, 'got ' + IntToStr(Length(TJ170.Items(U4, 'dfm_bindings'))));  // dl:ok magic-literal@d651 -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
  var U5: TJSONValue:= Json(['usages', '--name', 'qryUnused', '--db', FDb, '--json']);
  FRec.Add('U5 usages qryUnused: 0 dfm bindings (key present)', (U5 <> nil) and (TJ170.At(U5, 'dfm_bindings') <> nil) and (Length(TJ170.Items(U5, 'dfm_bindings')) = 0));
  FRec.Add('U6 a string Hint = ''qryCust'' is not a binding', CountBindings(U1, 'FrmCust.dfm', '', '13') = 0);
  var U7: TDLProcResult:= TDLProcess.Run(FExe, ['usages', '--name', 'qryCust', '--db', FDb], '', CTimeoutMs);
  var BindLine: Boolean:= TRegEx.IsMatch(U7.Both, '^\s+dfm bindings: 3\s*$', [roMultiLine]);
  var CountsLine: Boolean:= TRegEx.IsMatch(U7.Both,
    '^\s+reads: \d+  writes: \d+  calls: \d+  types: \d+  attributes: \d+  events: \d+  raises: \d+  handles: \d+\s*$', [roMultiLine]);
  FRec.Add('U7 usages text: "dfm bindings: 3" on its own line, counts line unchanged', BindLine and CountsLine, U7.Both);
end;

procedure TDLT170rDataMod1Test.ImpactChecks;
begin
  var I1: TJSONValue:= Json(['impact', '--qname', 'DmMain.TdmMain.qryCust', '--db', FDb, '--format', 'json']);
  FRec.Add('I1 impact qryCust --json: dfm_bindings 2 in 2 files', (Length(TJ170.Items(I1, 'dfm_bindings')) = 2) and (TJ170.Str(I1, 'dfm_files') = '2'),
    'got ' + IntToStr(Length(TJ170.Items(I1, 'dfm_bindings'))) + '/' + TJ170.Str(I1, 'dfm_files'));
  var I2: TDLProcResult:= TDLProcess.Run(FExe, ['impact', '--qname', 'DmMain.TdmMain.dsCust', '--db', FDb], '', CTimeoutMs);
  FRec.Add('I2 impact dsCust: exit 0 with "dfm bindings: 1 in 1 .dfm file(s)"', (I2.ExitCode = 0) and TRegEx.IsMatch(I2.Both, 'dfm bindings: 1 in 1 \.dfm file\(s\)'),
    'exit ' + IntToStr(I2.ExitCode) + ': ' + I2.Both);
  var I3: TDLProcResult:= TDLProcess.Run(FExe, ['impact', '--qname', 'DmMain.TdmMain.qryUnused', '--db', FDb], '', CTimeoutMs);
  FRec.Add('I3 impact qryUnused: exit 1, (no callers)', (I3.ExitCode = 1) and TRegEx.IsMatch(I3.Both, '\(no callers\)') and not TRegEx.IsMatch(I3.Both, 'dfm bindings'),
    'exit ' + IntToStr(I3.ExitCode));
end;

procedure TDLT170rDataMod1Test.ModuleChecks;
begin
  FR:= Json(['datamodule', 'report', 'dmMain', '--db', FDb, '--json']);
  var ModuleOk: Boolean:= (TJ170.Str(FR, 'module.name') = 'dmMain') and (TJ170.Str(FR, 'module.class') = 'TdmMain') and (TJ170.Str(FR, 'module.data_module') = 'true');
  var CountsA: Boolean:= (TJ170.Str(FR, 'counts.dataset') = '3') and (TJ170.Str(FR, 'counts.datasource') = '1') and (TJ170.Str(FR, 'counts.field') = '1');
  var CountsB: Boolean:= (TJ170.Str(FR, 'counts.connection') = '1') and (TJ170.Str(FR, 'counts.transaction') = '1') and (TJ170.Str(FR, 'counts.update') = '1');
  FRec.Add('R1 DmMain: module, data_module, role counts', ModuleOk and CountsA and CountsB, TJ170.Str(FR, 'counts'));
  var ConnMembers: string:= GroupMembers(FR, 'connections', 'conn');
  var TrnMembers: string:= GroupMembers(FR, 'transactions', 'trn');
  var OneEach: Boolean:= (Length(TJ170.Items(FR, 'connections')) = 1) and (Length(TJ170.Items(FR, 'transactions')) = 1);
  FRec.Add('R2 groups: conn -> 5 members, trn -> qryCust', OneEach and (ConnMembers = 'trn,qryCust,updCust,qryOrders,qryUnused') and (TrnMembers = 'qryCust'),
    'conn=' + ConnMembers + ' trn=' + TrnMembers);
end;

procedure TDLT170rDataMod1Test.ComponentChecks;
begin
  var Q: TJSONValue:= Comp(FR, 'qryCust');
  var Ev: Integer:= 0;
  for var I: TJSONValue in TJ170.Items(Q, 'events') do
    if (TJ170.Str(I, 'event') = 'BeforePost') and (TJ170.Str(I, 'handler') = 'qryCustBeforePost') then
      Inc(Ev);
  var Own: Boolean:= (Q <> nil) and (TJ170.Names(Q, 'tables', '') = 'CUST') and (TJ170.Str(Q, 'fields') = '1') and (TJ170.Str(Q, 'update_object') = 'updCust') and (Ev = 1);
  var Ops: Boolean:= (TJ170.Names(Q, 'code_ops', 'op') = 'Open,Post,ApplyUpdates') and AllInFile(Q, 'code_ops', 'FrmCust.pas');
  var Dfm: Boolean:= (TJ170.Names(Q, 'dfm_local', 'object') = 'dsCust') and (TJ170.Names(Q, 'dfm_inbound', 'object') = 'dsForm');
  FRec.Add('R3 qryCust: tables, fields, update object, event, code ops, dfm local + inbound', Own and Ops and Dfm, if Q <> nil then Q.ToString else '(no qryCust)');
  var O: TJSONValue:= Comp(FR, 'qryOrders');
  FRec.Add('R4 qryOrders: Close, Open in DmMain.pas; inbound dsOrd', (O <> nil) and (TJ170.Names(O, 'code_ops', 'op') = 'Close,Open') and AllInFile(O, 'code_ops', 'DmMain.pas') and
    (TJ170.Names(O, 'dfm_inbound', 'object') = 'dsOrd'), if O <> nil then TJ170.Names(O, 'code_ops', 'op') else '(no qryOrders)');
  FRec.Add('R5 unused = qryUnused only', TJ170.Names(FR, 'unused', '') = 'qryUnused', TJ170.Names(FR, 'unused', ''));
end;

procedure TDLT170rDataMod1Test.ReachChecks;
begin
  var CC: string:= Consumers(FR, 'consumers.code');
  var CD: string:= Consumers(FR, 'consumers.dfm');
  FRec.Add('R6 consumers: code DataModFx.dpr=1,FrmCust.pas=4; dfm DmOther.dfm=2,FrmCust.dfm=2', (CC = 'DataModFx.dpr=1,FrmCust.pas=4') and (CD = 'DmOther.dfm=2,FrmCust.dfm=2'),
    'code=' + CC + ' dfm=' + CD);
  var RO: TJSONValue:= Json(['datamodule', 'report', 'DmOther', '--db', FDb, '--json']);
  FRec.Add('R7 links out: DmOther 2 (dmMain.conn, dmMain.dsCust), DmMain 0', (TJ170.Names(RO, 'links_out', 'value') = 'dmMain.conn,dmMain.dsCust') and
    (Length(TJ170.Items(FR, 'links_out')) = 0), TJ170.Names(RO, 'links_out', 'value'));
  var RC: TJSONValue:= Json(['datamodule', 'report', 'TdmMain', '--db', FDb, '--json']);
  var RU: TJSONValue:= Json(['datamodule', 'report', 'DmMain', '--db', FDb, '--json']);
  var Dfm: string:= TJ170.Str(FR, 'module.dfm');
  FRec.Add('R8 class and unit name find the same module', (Dfm <> '') and (TJ170.Str(RC, 'module.dfm') = Dfm) and (TJ170.Str(RU, 'module.dfm') = Dfm) and
    (TJ170.Str(RC, 'counts.components') = TJ170.Str(FR, 'counts.components')));
  var RF: TJSONValue:= Json(['datamodule', 'report', 'frmOther', '--db', FDb, '--json']);
  var FQ: TJSONValue:= Comp(RF, 'qryCust');
  FRec.Add('R9 FrmOther: a form; its qryCust bound locally only', (TJ170.Str(RF, 'module.data_module') = 'false') and (FQ <> nil) and
    (TJ170.Names(FQ, 'dfm_local', 'object') = 'dsLocal') and (Length(TJ170.Items(FQ, 'dfm_inbound')) = 0));
  var RT: TDLProcResult:= TDLProcess.Run(FExe, ['datamodule', 'report', 'dmMain', '--db', FDb], '', CTimeoutMs);
  FRec.Add('R10 text report: unused 1 + the qryUnused line', (RT.ExitCode = 0) and TRegEx.IsMatch(RT.Both, 'unused \([^)]*\): 1') and
    TRegEx.IsMatch(RT.Both, '^\s+qryUnused \(TFDQuery\)', [roMultiLine]), RT.Both);
end;

procedure TDLT170rDataMod1Test.ExitChecks;
begin
  var E1: TDLProcResult:= TDLProcess.Run(FExe, ['datamodule', 'report', 'dmNothing', '--db', FDb], '', CTimeoutMs);
  FRec.Add('E1 unknown module: exit 1', E1.ExitCode = 1, 'exit ' + IntToStr(E1.ExitCode));
  var E2: TDLProcResult:= TDLProcess.Run(FExe, ['datamodule', '--db', FDb], '', CTimeoutMs);
  FRec.Add('E2 no sub-verb: exit 2', E2.ExitCode = 2, 'exit ' + IntToStr(E2.ExitCode));
  var E3: TDLProcResult:= TDLProcess.Run(FExe, ['datamodule', 'report', 'dmMain', '--db', FDb, '--bogus'], '', CTimeoutMs);
  FRec.Add('E3 unknown flag: exit 3', E3.ExitCode = 3, 'exit ' + IntToStr(E3.ExitCode));  // dl:ok magic-literal@d06d -- REVIEWED 2026-12-18 TESTCONVR: expected value, line, exit code or count copied from the runner check
end;

procedure TDLT170rDataMod1Test.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1DataModCheck');
  FOwned:= TObjectList<TJSONValue>.Create(True);
  var Work: string:= TDLWorkDir.New('datamod1');
  try
    FExe:= TT3.Exe;
    var Fx: string:= TPath.Combine(Work, 'fx');
    TDirectory.CreateDirectory(Fx);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\v167\DATAMOD1')) do
      TFile.Copy(F, TPath.Combine(Fx, ExtractFileName(F)), True);
    FDb:= TPath.Combine(Fx, 'fx.sqlite');
    var Ix: TDLProcResult:= TDLProcess.Run(FExe, ['index', Fx, '--db', FDb], '', CTimeoutMs);
    FRec.Add('setup: fixture indexed', (Ix.ExitCode = 0) and TFile.Exists(FDb), Ix.Both);
    UsageChecks;
    ImpactChecks;
    ModuleChecks;
    ComponentChecks;
    ReachChecks;
    ExitChecks;
  finally
    FreeAndNil(FOwned);
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170rDataMod1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170rDataMod1Test.T1DataModCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DataModCheck', ['setup: fixture indexed', 'U1 usages qryCust (project): 3 dfm bindings in DmMain/FrmCust/FrmOther',
    'U2 usages DmMain.TdmMain.qryCust (symbol): 2, the FrmOther homonym left out', 'U2 positive control: the FrmOther binding exists at project scope',
    'U3 usages dmMain: 4 cross-file dfm bindings', 'U4 usages conn: 6 dfm bindings', 'U5 usages qryUnused: 0 dfm bindings (key present)',
    'U6 a string Hint = ''qryCust'' is not a binding', 'U7 usages text: "dfm bindings: 3" on its own line, counts line unchanged',
    'I1 impact qryCust --json: dfm_bindings 2 in 2 files', 'I2 impact dsCust: exit 0 with "dfm bindings: 1 in 1 .dfm file(s)"',
    'I3 impact qryUnused: exit 1, (no callers)', 'R1 DmMain: module, data_module, role counts', 'R2 groups: conn -> 5 members, trn -> qryCust',
    'R3 qryCust: tables, fields, update object, event, code ops, dfm local + inbound', 'R4 qryOrders: Close, Open in DmMain.pas; inbound dsOrd',
    'R5 unused = qryUnused only', 'R6 consumers: code DataModFx.dpr=1,FrmCust.pas=4; dfm DmOther.dfm=2,FrmCust.dfm=2',
    'R7 links out: DmOther 2 (dmMain.conn, dmMain.dsCust), DmMain 0', 'R8 class and unit name find the same module',
    'R9 FrmOther: a form; its qryCust bound locally only', 'R10 text report: unused 1 + the qryUnused line', 'E1 unknown module: exit 1',
    'E2 no sub-verb: exit 2', 'E3 unknown flag: exit 3']);
  TDUnitX.RegisterTestFixture(TDLT170rDataMod1Test);

end.
