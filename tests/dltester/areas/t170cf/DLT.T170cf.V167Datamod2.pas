unit DLT.T170cf.V167Datamod2;

/// <summary>Twin of run_v167_DATAMOD2.ps1 (1.67 lane DATAMOD-2, data-module tooling): the fixture tests\fixtures\v167\DATAMOD2 indexed once; `datamodule list` (L1-L4), `datamodule report` of a holder with no .dfm (C1-C7), `ask datamodule-map` with its csv and meta (M1-M7), the .dfm bindings in `usages --rw` and `query find-callers` (W1-W7), the four D2 rules datamodule-too-large, datamodule-component-unused, datamodule-ui-unit-in-uses and dataset-shared-by-unrelated-forms (exact FIRE lines with --rule and in a plain lint-all, --disable, catalog row, severity), one finding per place with datamodule-form-global, thresholds from the config, and F1 (the form component a module's .dfm binds).</summary>
/// <remarks>The runner's Check count (one per Check line of the script, the four per-rule checks times four rules) = the test count, 1:1; the per-rule ids carry the FIRE counts read from the fixture at registration. The engine is spawned or hosted as TT3.Go decides; the scratch folder is a TC4Fx run-root folder. Category t170cf.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_DATAMOD2.ps1 twin.</summary>
  [TestFixture]
  [Category('t170cf')]
  TDLT170cfV167Datamod2Test = class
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
    procedure T170cfDm2_Check(const pId: string);
  end;

implementation

// positive-control: datamodule-too-large
// positive-control: datamodule-component-unused
// positive-control: datamodule-ui-unit-in-uses
// positive-control: dataset-shared-by-unrelated-forms

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

type
  /// <summary>One rule of the D2 set.</summary>
  TDmRule = record
    Id: string;
    Sev: string;
  end;

const
  FIXTURE = 'tests\fixtures\v167\DATAMOD2';

function DmRule(const pId, pSev: string): TDmRule;
begin
  Result.Id:= pId;
  Result.Sev:= pSev;
end;

function DmRules: TArray<TDmRule>;
begin
  Result:= [DmRule('datamodule-too-large', 'info'), DmRule('datamodule-component-unused', 'hint'),
    DmRule('datamodule-ui-unit-in-uses', 'warning'), DmRule('dataset-shared-by-unrelated-forms', 'hint')];
end;

function IdRuleFire(const pId: string; pWant: Integer): string;
begin
  Result:= 'R ' + pId + ' --rule: exactly the ' + IntToStr(pWant) + ' FIRE line(s)';
end;

function Ids: TArray<string>;
begin
  Result:= ['setup: fixture indexed',
    'L1 list: the five data modules, biggest first, ties by name (dmBig, dmSmall, dmClean, dmRes, dmUi)',
    'L2 dmSmall sizes: components 11, datasets 8, sources 1, connections 1, updates 1, consumers 3 units + 6 dfm, unused 2',
    'L3 --all adds the six forms (kind form) and the code holders VmOrders, VmTwin (kind code)',
    'L4 text: one line per module, dmBig with components 26 and datasets 26',
    'C1 report VmOrders (no .dfm): kind code, 3 components (2 datasets, 1 data source)',
    'C2 FMemOrders: code op Open in VmOrders.pas; DataSet assigned in code: FDsOrders := FMemOrders',
    'C3 unused = FMemSpare only',
    'C4 consumers: FrmA.pas (uses VmOrders)',
    'C5 the class TOrdersViewModel names the same holder',
    'C6 a name that is neither a .dfm nor a data holder still exits 1',
    'C7 VmTwin: two classes each with FMem, both counted as used (no unused); 2 components',
    'M1 ask datamodule-map dmSmall exits 0 and writes datamodule_map.csv',
    'M2 nodes: 11 components, 3 code consumers, 6 .dfm consumers',
    'M3 edges: FrmB.dfm binds qryShared, qryUsed uses conn, FrmC.pas calls qryCode',
    'M4 meta: Components 11, Datasets 8, ConsumerUnits 3, ConsumerDfms 6, Unused 2',
    'M5 the unused components are marked: dsUnused, qryUnused',
    'M6 unknown module: refused with a reason',
    'M7 dmUi: link to another module FrmA.conMain drawn as an external node',
    'W1 usages --rw qryShared: dfm_bindings 3 (FrmA/B/C .dfm), totals.dfm_bindings 3',
    'W2 usages --rw text: "dfm bindings (3):"',
    'W3 find-callers qryShared --json: 3 rows of kind dfm_binding',
    'W4 find-callers text: exit 0 and "dfm bindings: 3 in 3 .dfm file(s)" (no code caller: exit 1 before)',
    'W5 find-callers --resolved: 3 rows with confidence dfm',
    'W6 find-callers qryUnused: exit 1, no dfm row (the reader invents nothing)',
    'W7 find-callers of a routine (Go) carries no dfm row'];
  for var R: TDmRule in DmRules do
    Result:= Result + [IdRuleFire(R.Id, Length(TTwinKit.Wanted(TDLPaths.Repo(FIXTURE), R.Id))),
      'R ' + R.Id + ' ON by default: a plain lint-all reports the same lines',
      'R ' + R.Id + ' --disable: 0 (positive control: the --rule run above)',
      'R ' + R.Id + ' catalog: default_enabled, default_severity ' + R.Sev];
  Result:= Result + ['R ui-unit-in-uses stays silent on DmUi "uses FrmA" while datamodule-form-global reports DmUi',
    'R positive control: with datamodule-form-global disabled, ui-unit-in-uses reports DmUi "uses FrmA"',
    'R thresholds: datasets 30 silences dmBig; shared 2 adds qryPair (FrmA + FrmB)'];
  for var R: TDmRule in DmRules do
    Result:= Result + ['R ' + R.Id + ' findings carry severity ' + R.Sev];
  Result:= Result + ['F1 datamodule-form-global on DmUi names the .dfm binding qryUi.Connection = FrmA.conMain'];
end;

function CiCompare(const pLeft, pRight: string): Integer;
begin
  Result:= CompareText(pLeft, pRight);
end;

procedure SortCi(var pList: TArray<string>);
begin
  TArray.Sort<string>(pList, TComparer<string>.Construct(CiCompare));
end;

/// <summary>Order-insensitive equality of two lists (the runner's Same: sorted, joined, compared case-insensitively).</summary>
function SameList(const pA, pB: TArray<string>): Boolean;
begin
  var A: TArray<string>:= Copy(pA);
  var B: TArray<string>:= Copy(pB);
  SortCi(A);
  SortCi(B);
  Result:= SameText(string.Join('|', A), string.Join('|', B));
end;

/// <summary>The text of an engine run, stdout and stderr (the runner's Run-Engine, 2>&1).</summary>
function Both(pFx: TC4Fx; const pArgs: array of string; out pCode: Integer): string;
begin
  var Res: TDLProcResult:= TT3.Go(pFx, pArgs, False);
  pCode:= Res.ExitCode;
  Result:= Res.Both;
end;

/// <summary>The parsed stdout of an engine run (the runner's Json-Of, 2>$null); owned by pKeep.</summary>
function JsonOf(pFx: TC4Fx; pKeep: TObjectList<TJSONValue>; const pArgs: array of string): TJSONValue;
begin
  Result:= TT4cs6.Json(TT3.Go(pFx, pArgs, False).StdOut);
  if Result <> nil then
    pKeep.Add(Result);
end;

function Leaf(const pPath: string): string;
begin
  Result:= (if pPath = '' then '' else TPath.GetFileName(pPath.Replace('/', '\')));
end;

function Num(pO: TJSONValue; const pName: string; pWant: Integer): Boolean;
begin
  Result:= (pO <> nil) and (pO.FindValue(pName) <> nil) and (C4Int(pO, pName) = pWant);
end;

function Arr(pJ: TJSONValue; const pPath: string): TArray<TJSONObject>;
begin
  Result:= C4Objs(pJ, pPath);
end;

function FirstWhere(const pItems: TArray<TJSONObject>; const pKey, pValue: string): TJSONObject;
begin
  Result:= nil;
  for var O: TJSONObject in pItems do
    if SameText(C4Str(O, pKey), pValue) then
      Exit(O);
end;

function CountWhere(const pItems: TArray<TJSONObject>; const pKey, pValue: string): Integer;
begin
  Result:= 0;
  for var O: TJSONObject in pItems do
    if SameText(C4Str(O, pKey), pValue) then
      Inc(Result);
end;

function NamesOf(const pItems: TArray<TJSONObject>; const pKey: string): string;
begin
  Result:= '';
  for var O: TJSONObject in pItems do
    Result:= Result + (if Result = '' then '' else ',') + C4Str(O, pKey);
end;

/// <summary>Rows of a JSON array in an engine output (from the first bracket), the runner's Get-Rows.</summary>
function Rows(pFx: TC4Fx; pKeep: TObjectList<TJSONValue>; const pArgs: array of string): TArray<TJSONObject>;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, pArgs, False).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  if J = nil then
    Exit;
  pKeep.Add(J);
  if J is TJSONArray then
    for var V: TJSONValue in TJSONArray(J) do
      if V is TJSONObject then
        Result:= Result + [TJSONObject(V)];
end;

function Newest(const pDir, pFilter: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pDir) then
    Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pDir, pFilter, TSearchOption.soAllDirectories) do
    if (Result = '') or (TFile.GetLastWriteTime(F) >= Best) then
    begin
      Result:= F;
      Best:= TFile.GetLastWriteTime(F);
    end;
end;

/// <summary>Splits one csv line (quotes and doubled quotes honoured).</summary>
function CsvFields(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Cur: string:= '';
  var Quoted: Boolean:= False;
  var I: Integer:= 1;
  while I <= Length(pLine) do
  begin
    var C: Char:= pLine[I];
    if Quoted then
    begin
      if (C = '"') and (I < Length(pLine)) and (pLine[I + 1] = '"') then
      begin
        Cur:= Cur + '"';  // dl:ok concat-in-loop@0e60 -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): concat-in-loop here mirrors the runner's own expectation text/structure
        Inc(I);
      end
      else if C = '"' then
        Quoted:= False
      else
        Cur:= Cur + C;  // dl:ok concat-in-loop@1bce -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): concat-in-loop here mirrors the runner's own expectation text/structure
    end
    else if C = '"' then
      Quoted:= True
    else if C = ',' then
    begin
      Result:= Result + [Cur];
      Cur:= '';
    end
    else
      Cur:= Cur + C;  // dl:ok concat-in-loop@1bce -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): concat-in-loop here mirrors the runner's own expectation text/structure
    Inc(I);
  end;
  Result:= Result + [Cur];
end;

/// <summary>The "kind:name" keys (edges: "kind:name>target") of one row type of the newest datamodule_map.csv, sorted; pUnusedOnly lists instead the names of the rows whose detail carries the word unused.</summary>
function CsvKeys(const pOut, pRow: string; pUnusedOnly: Boolean = False): TArray<string>;
begin
  Result:= nil;
  var F: string:= Newest(pOut, 'datamodule_map.csv');
  if F = '' then
    Exit;
  var Lines: TArray<string>:= TFile.ReadAllLines(F);
  var Head: TArray<string>:= CsvFields(Lines[0]);
  var Cols: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var N: Integer:= 0 to High(Head) do
      Cols.AddOrSetValue(Head[N], N);
    for var N: Integer:= 1 to High(Lines) do
    begin
      if Lines[N] = '' then
        Continue;
      var Fl: TArray<string>:= CsvFields(Lines[N]);
      if (Length(Fl) <= Cols['detail']) or not SameText(Fl[Cols['row']], pRow) then
        Continue;
      if pUnusedOnly then
      begin
        if TRegEx.IsMatch(Fl[Cols['detail']], '\bunused\b', [roIgnoreCase]) then
          Result:= Result + [Fl[Cols['name']]];
      end
      else if pRow = 'edge' then
        Result:= Result + [Fl[Cols['kind']] + ':' + Fl[Cols['name']] + '>' + Fl[Cols['target']]]
      else
        Result:= Result + [Fl[Cols['kind']] + ':' + Fl[Cols['name']]];
    end;
  finally
    Cols.Free;
  end;
  SortCi(Result);
end;

function CountMatching(const pKeys: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var K: string in pKeys do
    if TRegEx.IsMatch(K, pPattern, [roIgnoreCase]) then
      Inc(Result);
end;

function LineEquals(const pFile, pText: string): Integer;
begin
  Result:= -1;
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var N: Integer:= 0 to High(Lines) do
    if Lines[N] = pText then
      Exit(N + 1);
end;

function OnlyRule(const pAll: TArray<TTwinFind>; const pRule: string): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if SameText(F.Rule, pRule) then
      Result:= Result + [F.Key];
end;

function SeveritiesOf(const pAll: TArray<TTwinFind>; const pRule: string): string;
begin
  var Sevs: TStringList:= TStringList.Create;
  try
    Sevs.Sorted:= True;
    Sevs.Duplicates:= dupIgnore;
    for var F: TTwinFind in pAll do
      if SameText(F.Rule, pRule) then
        Sevs.Add(F.Severity);
    Result:= Sevs.CommaText;
  finally
    Sevs.Free;
  end;
end;

procedure TDLT170cfV167Datamod2Test.SetupFixture;  // dl:ok cyclomatic-complexity@f5de -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): cyclomatic-complexity here mirrors the runner's own expectation text/structure
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  var Fx: TC4Fx:= TC4Fx.Create('t170cfdm2');
  try
    Fx.CopyFixture(FIXTURE, 'fx');
    var Dir: string:= Fx.P('fx');
    var Db: string:= Fx.P('fx\fx.sqlite');
    var Code: Integer;
    var Txt: string:= Both(Fx, ['index', Dir, '--db', Db], Code);
    FRec.Add('setup: fixture indexed', (Code = 0) and FileExists(Db), Txt);
    Fx.Put('cfg.json', '{}');
    var Cfg: string:= Fx.P('cfg.json');
    // ---- L: datamodule list
    var Mods: TArray<TJSONObject>:= Arr(JsonOf(Fx, Keep, ['datamodule', 'list', '--db', Db, '--json']), 'modules');
    FRec.Add('L1 list: the five data modules, biggest first, ties by name (dmBig, dmSmall, dmClean, dmRes, dmUi)', NamesOf(Mods, 'name') = 'dmBig,dmSmall,dmClean,dmRes,dmUi', 'got ' + NamesOf(Mods, 'name'));
    var S: TJSONObject:= FirstWhere(Mods, 'name', 'dmSmall');
    FRec.Add('L2 dmSmall sizes: components 11, datasets 8, sources 1, connections 1, updates 1, consumers 3 units + 6 dfm, unused 2',
      Num(S, 'components', 11) and Num(S, 'datasets', 8) and Num(S, 'datasources', 1) and Num(S, 'connections', 1) and Num(S, 'updates', 1)  // dl:ok boolean-expression-complexity@6469 -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): boolean-expression-complexity here mirrors the runner's own expectation text/structure
      and Num(S, 'consumer_units', 3) and Num(S, 'consumer_dfms', 6) and Num(S, 'unused', 2) and (C4Str(S, 'kind') = 'data module'), '');
    var All: TArray<TJSONObject>:= Arr(JsonOf(Fx, Keep, ['datamodule', 'list', '--db', Db, '--json', '--all']), 'modules');
    var VmOrders: Integer:= 0;
    for var O: TJSONObject in All do
      if (C4Str(O, 'kind') = 'code') and (C4Str(O, 'name') = 'VmOrders') then
        Inc(VmOrders);
    FRec.Add('L3 --all adds the six forms (kind form) and the code holders VmOrders, VmTwin (kind code)',
      (Length(All) = 13) and (CountWhere(All, 'kind', 'form') = 6) and (VmOrders = 1) and (CountWhere(All, 'kind', 'code') = 2), 'got ' + IntToStr(Length(All)));  // dl:ok magic-literal@1ea8 -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): magic-literal here mirrors the runner's own expectation text/structure
    Txt:= Both(Fx, ['datamodule', 'list', '--db', Db], Code);
    FRec.Add('L4 text: one line per module, dmBig with components 26 and datasets 26', (Code = 0) and TT4cs6.Rx(Txt, '(?m)^\s*dmBig\b.*components 26\b.*datasets 26\b'), Txt);
    // ---- C: report of a holder with no .dfm
    var C1: TJSONValue:= JsonOf(Fx, Keep, ['datamodule', 'report', 'VmOrders', '--db', Db, '--json']);
    FRec.Add('C1 report VmOrders (no .dfm): kind code, 3 components (2 datasets, 1 data source)',
      (C1 <> nil) and (C4Str(C1, 'module.kind') = 'code') and Num(C1, 'counts.components', 3) and Num(C1, 'counts.dataset', 2) and Num(C1, 'counts.datasource', 1), '');
    var Mo: TJSONObject:= FirstWhere(Arr(C1, 'components'), 'name', 'FMemOrders');
    var Ops: Integer:= 0;
    if Mo <> nil then
      for var Op: TJSONObject in C4Objs(Mo, 'code_ops') do
        if (C4Str(Op, 'op') = 'Open') and SameText(Leaf(C4Str(Op, 'file')), 'VmOrders.pas') then
          Inc(Ops);
    var Binds: Integer:= 0;
    for var B: TJSONObject in Arr(C1, 'code_bindings') do
      if SameText(C4Str(B, 'target'), 'FDsOrders') and SameText(C4Str(B, 'source'), 'FMemOrders') then
        Inc(Binds);
    FRec.Add('C2 FMemOrders: code op Open in VmOrders.pas; DataSet assigned in code: FDsOrders := FMemOrders', (Mo <> nil) and (Ops = 1) and (Binds = 1), '');
    FRec.Add('C3 unused = FMemSpare only', string.Join(',', C4Strs(C1, 'unused')) = 'FMemSpare', 'got ' + string.Join(',', C4Strs(C1, 'unused')));
    var Cons: string:= '';
    for var K: TJSONObject in Arr(C1, 'consumers.code') do
      Cons:= Cons + (if Cons = '' then '' else ',') + Leaf(C4Str(K, 'file'));
    FRec.Add('C4 consumers: FrmA.pas (uses VmOrders)', Cons = 'FrmA.pas', 'got ' + Cons);
    var C5: TJSONValue:= JsonOf(Fx, Keep, ['datamodule', 'report', 'TOrdersViewModel', '--db', Db, '--json']);
    FRec.Add('C5 the class TOrdersViewModel names the same holder', (C5 <> nil) and (C4Str(C5, 'module.kind') = 'code') and Num(C5, 'counts.components', 3), '');
    Both(Fx, ['datamodule', 'report', 'NoSuchHolder', '--db', Db], Code);
    FRec.Add('C6 a name that is neither a .dfm nor a data holder still exits 1', Code = 1, 'exit=' + IntToStr(Code));
    var C7: TJSONValue:= JsonOf(Fx, Keep, ['datamodule', 'report', 'VmTwin', '--db', Db, '--json']);
    FRec.Add('C7 VmTwin: two classes each with FMem, both counted as used (no unused); 2 components', (C7 <> nil) and Num(C7, 'counts.components', 2) and (C4Len(C7, 'unused') = 0), '');
    // ---- M: ask datamodule-map
    var O1: string:= Fx.P('map1');
    Txt:= Both(Fx, ['ask', 'datamodule-map', '--target', 'dmSmall', '--db', Db, '--plain', '--out-root', O1], Code);
    FRec.Add('M1 ask datamodule-map dmSmall exits 0 and writes datamodule_map.csv', (Code = 0) and (Newest(O1, 'datamodule_map.csv') <> ''), Txt);
    var Nodes: TArray<string>:= CsvKeys(O1, 'node');
    FRec.Add('M2 nodes: 11 components, 3 code consumers, 6 .dfm consumers',
      (CountMatching(Nodes, '^(dataset|datasource|connection|transaction|update|other):') = 11) and (CountMatching(Nodes, '^consumer-code:') = 3)  // dl:ok magic-literal@0b6f -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): magic-literal here mirrors the runner's own expectation text/structure
      and (CountMatching(Nodes, '^consumer-dfm:') = 6), string.Join(' ', Nodes));  // dl:ok magic-literal@7b2e -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): magic-literal here mirrors the runner's own expectation text/structure
    var Edges: TArray<string>:= CsvKeys(O1, 'edge');
    FRec.Add('M3 edges: FrmB.dfm binds qryShared, qryUsed uses conn, FrmC.pas calls qryCode',
      TTwinKit.Has(Edges, 'binds:FrmB.dfm>qryShared') and TTwinKit.Has(Edges, 'connection:qryUsed>conn') and TTwinKit.Has(Edges, 'calls:FrmC.pas>qryCode'), string.Join(' ', Edges));
    var Meta: string:= Newest(O1, 'meta.json');
    var MJ: TJSONValue:= (if Meta = '' then nil else TJSONObject.ParseJSONValue(TFile.ReadAllText(Meta)));
    if MJ <> nil then
      Keep.Add(MJ);
    var Em: TJSONValue:= (if MJ = nil then nil else MJ.FindValue('emitter'));
    FRec.Add('M4 meta: Components 11, Datasets 8, ConsumerUnits 3, ConsumerDfms 6, Unused 2', Num(Em, 'Components', 11) and Num(Em, 'Datasets', 8)
      and Num(Em, 'ConsumerUnits', 3) and Num(Em, 'ConsumerDfms', 6) and Num(Em, 'Unused', 2), '');
    var Un: TArray<string>:= CsvKeys(O1, 'node', True);
    FRec.Add('M5 the unused components are marked: dsUnused, qryUnused', string.Join(',', Un) = 'dsUnused,qryUnused', 'got ' + string.Join(',', Un));
    Txt:= Both(Fx, ['ask', 'datamodule-map', '--target', 'NoSuchModule', '--db', Db, '--plain', '--out-root', Fx.P('map2')], Code);
    FRec.Add('M6 unknown module: refused with a reason', (Code <> 0) and TT4cs6.Rx(Txt, 'datamodule-map: no'), Txt);
    var O3: string:= Fx.P('map3');
    Both(Fx, ['ask', 'datamodule-map', '--target', 'dmUi', '--db', Db, '--plain', '--out-root', O3], Code);
    var N3: TArray<string>:= CsvKeys(O3, 'node');
    FRec.Add('M7 dmUi: link to another module FrmA.conMain drawn as an external node', (Code = 0) and TTwinKit.Has(N3, 'external:FrmA.conMain'), string.Join(' ', N3));
    // ---- W: .dfm bindings
    var W1: TJSONValue:= JsonOf(Fx, Keep, ['usages', '--rw', '--name', 'qryShared', '--db', Db, '--json']);
    var T1: TJSONObject:= nil;
    for var T: TJSONObject in Arr(W1, 'targets') do
      if (T1 = nil) and TRegEx.IsMatch(C4Str(T, 'qname'), 'TdmSmall\.qryShared$', [roIgnoreCase]) then
        T1:= T;
    var DfmFiles: TArray<string>:= nil;
    if T1 <> nil then
      for var D: TJSONObject in Arr(T1, 'dfm_bindings') do
        DfmFiles:= DfmFiles + [Leaf(C4Str(D, 'file'))];
    SortCi(DfmFiles);
    FRec.Add('W1 usages --rw qryShared: dfm_bindings 3 (FrmA/B/C .dfm), totals.dfm_bindings 3',
      (T1 <> nil) and (C4Len(T1, 'dfm_bindings') = 3) and Num(T1, 'totals.dfm_bindings', 3) and (string.Join(',', DfmFiles) = 'FrmA.dfm,FrmB.dfm,FrmC.dfm'), 'got ' + string.Join(',', DfmFiles));  // dl:ok magic-literal@d7e3 -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): magic-literal here mirrors the runner's own expectation text/structure
    Txt:= Both(Fx, ['usages', '--rw', '--name', 'qryShared', '--db', Db], Code);
    FRec.Add('W2 usages --rw text: "dfm bindings (3):"', TT4cs6.Rx(Txt, 'dfm bindings \(3\):'), Txt);
    var W3: TArray<TJSONObject>:= Rows(Fx, Keep, ['query', 'find-callers', '--name', 'qryShared', '--db', Db, '--json']);
    FRec.Add('W3 find-callers qryShared --json: 3 rows of kind dfm_binding', CountWhere(W3, 'kind', 'dfm_binding') = 3, IntToStr(Length(W3)) + ' rows');  // dl:ok magic-literal@da9e -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): magic-literal here mirrors the runner's own expectation text/structure
    Txt:= Both(Fx, ['query', 'find-callers', '--name', 'qryShared', '--db', Db], Code);
    FRec.Add('W4 find-callers text: exit 0 and "dfm bindings: 3 in 3 .dfm file(s)" (no code caller: exit 1 before)', (Code = 0) and TT4cs6.Rx(Txt, 'dfm bindings: 3 in 3 \.dfm file\(s\)'), 'exit=' + IntToStr(Code) + ' ' + Txt);
    var W5: TArray<TJSONObject>:= Rows(Fx, Keep, ['query', 'find-callers', '--resolved', '--name', 'qryShared', '--db', Db, '--json']);
    FRec.Add('W5 find-callers --resolved: 3 rows with confidence dfm', CountWhere(W5, 'confidence', 'dfm') = 3, IntToStr(Length(W5)) + ' rows');  // dl:ok magic-literal@3853 -- REVIEWED 2026-12-18 TESTCONVCF: test twin of a PowerShell runner (chunk064): magic-literal here mirrors the runner's own expectation text/structure
    Txt:= Both(Fx, ['query', 'find-callers', '--name', 'qryUnused', '--db', Db], Code);
    FRec.Add('W6 find-callers qryUnused: exit 1, no dfm row (the reader invents nothing)', (Code = 1) and not TT4cs6.Rx(Txt, 'dfm bindings'), 'exit=' + IntToStr(Code) + ' ' + Txt);
    var W7: TArray<TJSONObject>:= Rows(Fx, Keep, ['query', 'find-callers', '--name', 'Go', '--db', Db, '--json']);
    FRec.Add('W7 find-callers of a routine (Go) carries no dfm row', CountWhere(W7, 'kind', 'dfm_binding') = 0, '');
    // ---- R: the four rules
    var Plain: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg], False);
    var Cat: TJSONValue:= JsonOf(Fx, Keep, ['rules', '--json']);
    for var R: TDmRule in DmRules do
    begin
      var Want: TArray<string>:= TTwinKit.Wanted(Dir, R.Id);
      var Got: TArray<string>:= TTwinKit.Keys(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--rule', R.Id], False));
      FRec.Add(IdRuleFire(R.Id, Length(Want)), (Length(Want) > 0) and SameList(Got, Want), 'want ' + TTwinKit.Join(Want) + ' got ' + TTwinKit.Join(Got));
      var Mine: TArray<string>:= OnlyRule(Plain, R.Id);
      FRec.Add('R ' + R.Id + ' ON by default: a plain lint-all reports the same lines', SameList(Mine, Want), 'got ' + TTwinKit.Join(Mine));
      var Off: TArray<string>:= OnlyRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--disable', R.Id], False), R.Id);
      FRec.Add('R ' + R.Id + ' --disable: 0 (positive control: the --rule run above)', Length(Off) = 0, TTwinKit.Join(Off));
      var Row: TJSONObject:= TT4cs6.RuleRow(Cat, R.Id);
      FRec.Add('R ' + R.Id + ' catalog: default_enabled, default_severity ' + R.Sev, (Row <> nil) and SameText(TT4cs6.Str(Row, 'default_enabled'), 'true') and (TT4cs6.Str(Row, 'default_severity') = R.Sev), R.Id);
    end;
    var UsesLine: Integer:= LineEquals(Fx.P('fx\DmUi.pas'), '  FrmA;');
    var WithFg: TArray<string>:= TTwinKit.Keys(Plain);
    FRec.Add('R ui-unit-in-uses stays silent on DmUi "uses FrmA" while datamodule-form-global reports DmUi',
      not TTwinKit.Has(WithFg, 'DmUi.pas:' + IntToStr(UsesLine) + ' datamodule-ui-unit-in-uses') and (CountMatching(WithFg, '^DmUi\.pas:\d+ datamodule-form-global$') = 1), TTwinKit.Join(WithFg));
    var NoFg: TArray<string>:= TTwinKit.Keys(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--disable', 'datamodule-form-global'], False));
    FRec.Add('R positive control: with datamodule-form-global disabled, ui-unit-in-uses reports DmUi "uses FrmA"', TTwinKit.Has(NoFg, 'DmUi.pas:' + IntToStr(UsesLine) + ' datamodule-ui-unit-in-uses'), TTwinKit.Join(NoFg));
    Fx.Put('cfg2.json', '{ "thresholds": { "datamodule-too-large": 30, "dataset-shared-by-unrelated-forms": 2 } }');
    var T2: TArray<string>:= TTwinKit.Keys(TT3.Finds(Fx, ['lint-all', '--db', Db, '--config', Fx.P('cfg2.json')], False));
    FRec.Add('R thresholds: datasets 30 silences dmBig; shared 2 adds qryPair (FrmA + FrmB)', (CountMatching(T2, ' datamodule-too-large$') = 0)
      and TTwinKit.Has(T2, 'DmSmall.pas:' + IntToStr(LineEquals(Fx.P('fx\DmSmall.pas'), '    qryPair: TFDQuery;')) + ' dataset-shared-by-unrelated-forms'), TTwinKit.Join(T2));
    for var R: TDmRule in DmRules do
      FRec.Add('R ' + R.Id + ' findings carry severity ' + R.Sev, SeveritiesOf(Plain, R.Id) = R.Sev, 'got ' + SeveritiesOf(Plain, R.Id));
    // ---- F1
    var Fg: Integer:= 0;
    var FgMsg: string:= '';
    for var F: TTwinFind in Plain do
      if SameText(F.Rule, 'datamodule-form-global') and SameText(F.FileName, 'DmUi.pas') then
      begin
        Inc(Fg);
        FgMsg:= F.Msg;
      end;
    FRec.Add('F1 datamodule-form-global on DmUi names the .dfm binding qryUi.Connection = FrmA.conMain', (Fg = 1) and TT4cs6.Rx(FgMsg, 'FrmA\.conMain'), FgMsg);
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLT170cfV167Datamod2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170cfV167Datamod2Test.T170cfDm2_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170cfDm2_Check', Ids);  // dl:ok heavy-initialization@1c2f -- REVIEWED 2026-12-18 TESTCONVCF : DUnitX fixture registration: the initialization section reads the runner fixture once to build the expected-result registry, test code linked only by DLTester1
  TDUnitX.RegisterTestFixture(TDLT170cfV167Datamod2Test);

end.
