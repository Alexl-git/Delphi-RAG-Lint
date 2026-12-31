unit DLT.T4e3.V160Frwrite;

/// <summary>Twin of run_v160_FRWRITE.ps1 : GridWriteTests.exe (built gated) plus repo write-grid on the gridwrite and gridviews fixtures (dry run, --json, usage errors, --apply, banded / layout views, --columns property rows against the pinned 1.61 golden) and the written forms built (gated, DevExpress) and loaded; 49 checks -> 49 tests.</summary>
/// <remarks>Port of run_v160_FRWRITE.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. Red unit-test steps are fatal like the runner's exit 1 (build, test exe, SKIP line, SUMMARY, fail=0, engine, pinned golden); CLI and form checks never stop it. The runner's -SkipBuild / -SkipForm are not set.
/// P1 compares the engine output with the pinned golden after the runner's Norm; since 2.15 the two pinned JSON files say width 0 for the new columns of ID and PRICE: DISPLAY_WIDTH is a number of characters (measured: 12 characters are 76 pixels in a TDBGrid and in a TcxGrid, Tahoma 8, 96 PPI, with no Width stated; Width = 12 shows 12 and 20 pixels); its JSON compare (Strip) is done on a key-sorted canonical form (the runner compares ConvertTo-Json of a hashtable, whose key order is not significant either). An exception inside a step is recorded red (ABORT) and ends the sequence like the runner's uncaught error. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_FRWRITE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V160FrwriteTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3V160FrwriteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
 System.Generics.Collections,
  DLT.T4e3.Common;

const
  CHECKS: array[0..48] of string = (
    'B0 the test runner builds (build script present, BUILD_EXITCODE=0, no error)',
    'B1 the test exe exists',
    'U1 unit tests: no SKIP line (a skipped check is a vanished regression pin)',
    'U2 unit tests: a SUMMARY line (the runner did not crash)',
    'U3 unit tests: exit 0 and fail=0',
    'E0 the engine exists',
    'C0 the schema-6 repository of the fixture rows is made',
    'C1 dry run: exit 0, the plan line, 7 inserts (the stored PRICE column first), the dry-run line, no file changed',
    'C2 --json: one object; verb, mode dry-run, the same plan, 8 columns (1 existing + 7 new), the change set, not written',
    'C3 no --to: exit 2, nothing written',
    'C4 a view the form does not have: exit 1',
    'C5 a --select file without the plan line: exit 2, no file changed',
    'C6 --dry-run wins over --apply',
    'C7 --apply: 7 applied, the DFM and the unit written, a backup of each beside it',
    'C8 TDBGrid1 by --select all: mode select, 5 applied (the 2 unbound entries blocked), written',
    'C9 TDBGrid2 (no persistent columns): 6 applied, the remark says it showed every field before',
    'C10 a second write has nothing to do',
    'C10b (1.65 FR165) --table ORDER_TOTALS: the internal-calc and the aggregate field are offered (2 changes, none blocked)',
    'C11 a banded view by --json: class, QTY new in Band2 col 1 with its Layout line, Band1 + Band2 added, nothing written',
    'C12 a layout view by --json: class, QTY new in lvOrdersGroup2, the group added; the draw entry gets its OnCustomDrawCell, nothing blocked',
    'C13 negative control: a schema-6 repository is refused for a banded view (exit 1, run repo migrate --apply), no file changed',
    'C14 control: the same schema-6 repository still serves a TDBGrid (exit 0)',
    'C15 --apply on the banded view writes the DFM and the unit',
    'C16 --apply on the layout view writes the DFM and the unit',
    'C17 a second write on the banded view has nothing to do',
    'G0 the four pinned golden files are present',
    'P1 tvOrders without --columns: the text is the 1.61 engine''s (pinned golden) byte for byte; the JSON too apart from the three new keys',
    'P1c tvOrders positive control: a golden changed by one character is NOT equal to the engine output',
    'P1 DBGrid1 without --columns: the text is the 1.61 engine''s (pinned golden) byte for byte; the JSON too apart from the three new keys',
    'P1c DBGrid1 positive control: a golden changed by one character is NOT equal to the engine output',
    'P12 --columns naming a column the view lacks: exit 2, the message lists its columns',
    'P2 --columns tvOrdersQTY --json: the selection, one Caption row Quantity -> Qty (id 8, unchecked), dfmText of the column',
    'P9a --dry-run still wins',
    'P2b --select the property row alone: applied 1, only the DFM written, Caption now Qty',
    'P9 --apply with --columns writes the 7 inserts only: the Caption stays Quantity',
    'P11a --select all on tvOrders --columns tvOrdersQTY: the inserts and the property row written',
    'P11a --select all on DBGrid1 --columns ID: the inserts and the property row written',
    'F1 control: the fixture form loads; 1 cxGrid column, DBGrid1 one column, DBGrid2 none',
    'F2 the form the CLI wrote compiles and loads: 8 cxGrid columns, 6 in each TDBGrid',
    'F3 the existing column is as before (field, caption, width, editor)',
    'F4 the new columns: repository order, field, caption, width, the stored editor, published',
    'F5 the unbound entries: no field, the generated handlers are assigned and the text one RUNS',
    'F6 TDBGrid columns: the ID item kept, the new ones after it with caption and width',
    'F7 control: the banded / layout fixture form loads',
    'F8 the banded / layout form the CLI wrote compiles and loads',
    'F9 the layout view: QTY has its layout item in the new group lvOrdersGroup2, published',
    'F10 (1.62) the column the repository places in no band is placed in band 0 after the last column, has a band and is shown',
    'F10b control (the DevExpress fact): the same column with its Position lines taken out loads with no band and is not shown',
    'P11 the form with the property changes compiles and loads: tvOrdersQTY caption Qty, DBGrid1 item 0 title Id');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  ERR_RX = '\[dcc\w*\] Error|: error ';

var
  GWork: string;
  GFix: string;
  GViewsFix: string;
  GRepoFile: string;
  GBin: string;

function Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
end;

function Wg(const pRepo: string; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'write-grid', '--repo', pRepo];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= Eng(A);
end;

function Wr(const pArgs: array of string): TDLProcResult;
begin
  Result:= Wg(GRepoFile, pArgs);
end;

function NewForm(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uGridWrite.dfm', 'uGridWrite.pas', 'GridWriteLoad.dpr'] do
    TFile.Copy(TPath.Combine(GFix, F), TPath.Combine(Result, F), True);
end;

function NewViews(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uGridPlace.dfm', 'uGridPlace.pas', 'GridViewsLoad.dpr'] do
    TFile.Copy(TPath.Combine(GViewsFix, F), TPath.Combine(Result, F), True);
end;

function BuildAndLoad(const pBatRel, pDir, pExeName: string): string;
begin
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo(pBatRel), [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
    Exit('BUILD FAILED ' + Copy(B.Both, Length(B.Both) - 600, 600));  // dl:ok magic-literal@6cf9, large-magic-number@6cf9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  Result:= TT4e3.RunExe(TPath.Combine(pDir, pExeName), [], GWork).StdOut.Trim;
end;

function BuildForm(const pDir: string): string;
begin
  Result:= BuildAndLoad('build\_build_fieldrepo_gridwrite_form_local.bat', pDir, 'GridWriteLoad.exe');
end;

function BuildViews(const pDir: string): string;
begin
  Result:= BuildAndLoad('build\_build_fieldrepo_gridviews_form_local.bat', pDir, 'GridViewsLoad.exe');
end;

function Hashes(const pDfm, pPas: string): string;
begin
  Result:= TT4e3.HashOf(pDfm) + TT4e3.HashOf(pPas);
end;

function PlanOf(const pText: string): string;
begin
  Result:= TRegEx.Match(pText, '# plan ([0-9a-f]{16})').Groups[1].Value;
end;

function ArrN(pObj: TJSONObject; const pPath: string): Integer;
begin
  Result:= 0;
  if pObj = nil then
    Exit;
  var V: TJSONValue:= pObj.FindValue(pPath);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

function Elem(pObj: TJSONObject; const pPath, pKey, pValue: string): TJSONObject;
begin
  Result:= nil;
  if pObj = nil then
    Exit;
  var V: TJSONValue:= pObj.FindValue(pPath);
  if V is TJSONArray then
    for var I: Integer:= 0 to TJSONArray(V).Count - 1 do
      if (TJSONArray(V).Items[I] is TJSONObject) and (TT4e3.JsonStr(TJSONObject(TJSONArray(V).Items[I]), pKey) = pValue) then
        Exit(TJSONObject(TJSONArray(V).Items[I]));
end;

function CountElem(pObj: TJSONObject; const pPath, pKey, pValue: string): Integer;
begin
  Result:= 0;
  if pObj = nil then
    Exit;
  var V: TJSONValue:= pObj.FindValue(pPath);
  if V is TJSONArray then
    for var I: Integer:= 0 to TJSONArray(V).Count - 1 do
      if (TJSONArray(V).Items[I] is TJSONObject) and (TT4e3.JsonStr(TJSONObject(TJSONArray(V).Items[I]), pKey) = pValue) then
        Inc(Result);
end;

function Canon(pValue: TJSONValue): string;
begin
  if pValue is TJSONObject then
  begin
    var Keys: TArray<string>:= [];
    for var P: TJSONPair in TJSONObject(pValue) do
      Keys:= Keys + [P.JsonString.Value];
    TArray.Sort<string>(Keys);
    Result:= '{';
    for var K: string in Keys do
      Result:= Result + '"' + K + '":' + Canon(TJSONObject(pValue).GetValue(K)) + ',';
    Result:= Result + '}';
  end
  else if pValue is TJSONArray then
  begin
    Result:= '[';
    for var I: Integer:= 0 to TJSONArray(pValue).Count - 1 do
      Result:= Result + Canon(TJSONArray(pValue).Items[I]) + ',';
    Result:= Result + ']';
  end
  else if pValue = nil then
    Result:= 'null'
  else
    Result:= pValue.ToJSON;
end;

function Strip(const pJson: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Trim);
  try
    if V is not TJSONObject then
      raise Exception.Create('not a JSON object: ' + Copy(pJson, 1, 200)); // dl:ok magic-literal@33c9, large-magic-number@33c9, raise-bare-exception@33c9 -- REVIEWED 2026-12-08 DTEST4E-LINT: diagnostic excerpt length; REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario; REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
    for var K: string in ['selection', 'propertyChanges', 'dfmText'] do
      TJSONObject(V).RemovePair(K).Free;
    Result:= Canon(V);
  finally
    V.Free;
  end;
end;

function Norm(const pText, pDfm: string): string;
begin
  var S: string:= pText.Replace(#13#10, #10).Replace(pDfm, '<DFM>').Replace(pDfm.Replace('\', '\\'), '<DFM>');
  S:= TRegEx.Replace(S, '(?m)^# plan [0-9a-f]+', '# plan <HASH>');
  S:= TRegEx.Replace(S, '"plan":"[0-9a-f]+"', '"plan":"<HASH>"');
  var Keep: TArray<string>:= [];
  for var L: string in S.Split([#10]) do
    if not TT4e3.Rx(L, '^\(loaded defaults') then
      Keep:= Keep + [L];
  Result:= string.Join(#10, Keep);
end;

// Every change of the plan that is not blocked: --apply alone leaves out the columns of fields the dataset does not have (2.13.1).
function WrAll(const pDfm, pView: string): TDLProcResult;
begin
  var Sel: string:= TPath.Combine(GWork, 'all.txt');
  TT4e3.WriteUtf8(Sel, '# plan ' + PlanOf(Wr(['--dfm', pDfm, '--to', pView]).StdOut) + #13#10'all'#13#10);
  Result:= Wr(['--dfm', pDfm, '--to', pView, '--select', Sel]);
end;

procedure PartTwoA(pSeq: TT4e3Seq; const pCli: string);  // dl:ok cyclomatic-complexity@bbba -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  var Dfm: string:= TPath.Combine(pCli, 'uGridWrite.dfm');
  var Pas: string:= TPath.Combine(pCli, 'uGridWrite.pas');
  var H0: string:= Hashes(Dfm, Pas);
  var R: TDLProcResult:= Wr(['--dfm', Dfm, '--to', 'tvOrders']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '(?m)^# plan [0-9a-f]{16}\r?$')  // dl:ok boolean-expression-complexity@d703 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and TT4e3.Rx(R.StdOut, 'write-grid ORDERS -> tvOrders \(TcxGridDBTableView\) in uGridWrite\.dfm: 7 changes, 0 blocked')
    and TT4e3.Rx(R.StdOut, '\[1\] insert uGridWrite\.dfm tvOrdersPRICE:  -> TcxGridDBColumn PRICE') and TT4e3.Rx(R.StdOut, 'dry run: nothing written')
    and (Hashes(Dfm, Pas) = H0), R.StdOut);
  var Plan: string:= PlanOf(R.StdOut);
  R:= Wr(['--dfm', Dfm, '--to', 'tvOrders', '--json']);
  var J: TJSONObject:= TT4e3.JsonObj(R.StdOut);
  try
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (TT4e3.JsonStr(J, 'verb') = 'write-grid') and (TT4e3.JsonStr(J, 'mode') = 'dry-run')  // dl:ok boolean-expression-complexity@3873 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(J, 'plan') = Plan) and (TT4e3.JsonStr(J, 'form') = 'frmWrite') and (TT4e3.JsonStr(J, 'class') = 'TcxGridDBTableView')
      and (TT4e3.JsonStr(J, 'table') = 'ORDERS') and (ArrN(J, 'columns') = 8) and (TT4e3.JsonStr(J, 'columns[0].column') = 'tvOrdersQTY')  // dl:ok magic-literal@33ff -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      and (TT4e3.JsonStr(J, 'columns[0].new') <> 'true') and (TT4e3.JsonStr(J, 'columns[1].column') = 'tvOrdersPRICE')
      and (TT4e3.JsonStr(J, 'columns[1].new') = 'true') and (TT4e3.JsonStr(J, 'columns[1].propertiesClass') = 'TcxSpinEditProperties')
      and (TT4e3.JsonStr(J, 'changeSet.direction') = 'repo-to-dfm') and (TT4e3.JsonStr(J, 'changeSet.count') = '7')
      and (TT4e3.JsonStr(J, 'written') = 'false') and (TT4e3.JsonStr(J, 'applied') = '0') and (ArrN(J, 'backups') = 0), R.StdOut);
  finally
    J.Free;
  end;
  R:= Wr(['--dfm', Dfm]);
  pSeq.Add((R.ExitCode = 2) and TT4e3.Rx(R.StdOut, 'give the grid view'), R.StdOut);
  R:= Wr(['--dfm', Dfm, '--to', 'tvNone']);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'no grid view tvNone'), R.StdOut);
  var Sel: string:= TPath.Combine(GWork, 'noplan.txt');
  TT4e3.WriteUtf8(Sel, '1'#13#10);
  R:= Wr(['--dfm', Dfm, '--to', 'tvOrders', '--select', Sel]);
  pSeq.Add((R.ExitCode = 2) and TT4e3.Rx(R.StdOut, 'has no line') and (Hashes(Dfm, Pas) = H0), R.StdOut);
  R:= Wr(['--dfm', Dfm, '--to', 'tvOrders', '--apply', '--dry-run']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'dry run: nothing written') and (Hashes(Dfm, Pas) = H0), R.StdOut);
  R:= WrAll(Dfm, 'tvOrders');
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied 7, written 2') and (Length(TDirectory.GetFiles(pCli, '*.before-write-dfm-*')) = 2), R.StdOut);
  Sel:= TPath.Combine(GWork, 'grid1.txt');
  R:= Wr(['--dfm', Dfm, '--to', 'DBGrid1']);
  TT4e3.WriteUtf8(Sel, '# plan ' + PlanOf(R.StdOut) + #13#10'all'#13#10);
  R:= Wr(['--dfm', Dfm, '--to', 'DBGrid1', '--select', Sel, '--json']);
  J:= TT4e3.JsonObj(R.StdOut);
  try
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (TT4e3.JsonStr(J, 'mode') = 'select') and (TT4e3.JsonStr(J, 'applied') = '5')  // dl:ok boolean-expression-complexity@a285 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(J, 'written') = 'true') and (TT4e3.JsonStr(J, 'changeSet.blocked') = '2') and (ArrN(J, 'backups') = 1), R.StdOut);
  finally
    J.Free;
  end;
  R:= WrAll(Dfm, 'DBGrid2');
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied 6, written 1') and TT4e3.Rx(R.StdOut, 'DBGrid2 had no persistent columns'), R.StdOut);
  R:= Wr(['--dfm', Dfm, '--to', 'tvOrders']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '0 changes, 0 blocked')
    and TT4e3.Rx(R.StdOut, 'tvOrders has a column for every field and entry of ORDERS already'), R.StdOut);
  R:= Wr(['--dfm', Dfm, '--to', 'tvOrders', '--table', 'ORDER_TOTALS']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '2 changes, 0 blocked')
    and TT4e3.Rx(R.StdOut, 'tvOrdersINTERNAL:  -> TcxGridDBColumn INTERNAL \(internal calculated\)')
    and TT4e3.Rx(R.StdOut, 'tvOrdersSUMQTY:  -> TcxGridDBColumn SUMQTY \(aggregate\)') and TT4e3.Rx(R.StdOut, 'every row shows the same value'), R.StdOut);
end;

procedure PartTwoB(pSeq: TT4e3Seq; const pCli: string; out pVw: string);
begin
  pVw:= NewViews('views');
  var VDfm: string:= TPath.Combine(pVw, 'uGridPlace.dfm');
  var VH0: string:= TT4e3.HashOf(VDfm);
  var R: TDLProcResult:= Wr(['--dfm', VDfm, '--to', 'bvOrders', '--json']);
  var J: TJSONObject:= TT4e3.JsonObj(R.StdOut);
  try
    var Bq: TJSONObject:= Elem(J, 'columns', 'column', 'bvOrdersQTY');
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (TT4e3.JsonStr(J, 'class') = 'TcxGridDBBandedTableView') and (Bq <> nil)  // dl:ok boolean-expression-complexity@264b -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(Bq, 'new') = 'true') and (TT4e3.JsonStr(Bq, 'container') = 'Band2') and (TT4e3.JsonStr(Bq, 'colIndex') = '1')
      and (TT4e3.JsonStr(Bq, 'layout') = 'Position.LineCount = 2') and (ArrN(J, 'containers') = 2) and (TT4e3.JsonStr(J, 'containers[0].name') = 'Band1')
      and (TT4e3.JsonStr(J, 'containers[1].parent') = 'Band1') and (TT4e3.JsonStr(J, 'written') = 'false') and (TT4e3.HashOf(VDfm) = VH0), R.StdOut);
  finally
    J.Free;
  end;
  R:= Wr(['--dfm', VDfm, '--to', 'lvOrders', '--json']);
  J:= TT4e3.JsonObj(R.StdOut);
  try
    var Lq: TJSONObject:= Elem(J, 'columns', 'column', 'lvOrdersQTY');
    var Li: TJSONObject:= Elem(J, 'columns', 'column', 'lvOrdersSTATUS_ICON');
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (TT4e3.JsonStr(J, 'class') = 'TcxGridDBLayoutView') and (Lq <> nil)  // dl:ok boolean-expression-complexity@92d8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(Lq, 'container') = 'lvOrdersGroup2') and (ArrN(J, 'containers') = 1) and (TT4e3.JsonStr(J, 'containers[0].name') = 'lvOrdersGroup2')
      and (TT4e3.JsonStr(J, 'changeSet.blocked') = '0') and (Li <> nil) and (TT4e3.JsonStr(Li, 'events[0].event') = 'OnCustomDrawCell'), R.StdOut);
  finally
    J.Free;
  end;
  var Repo6: string:= TPath.Combine(GWork, 'orders6.dlrepo');
  TT4e3.RunExe(GBin, ['--make-repo6', Repo6], GWork);
  R:= Wg(Repo6, ['--dfm', VDfm, '--to', 'bvOrders', '--table', 'ORDERS']);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'repo migrate --apply') and (TT4e3.HashOf(VDfm) = VH0), R.StdOut);
  R:= Wg(Repo6, ['--dfm', TPath.Combine(pCli, 'uGridWrite.dfm'), '--to', 'DBGrid2', '--table', 'ORDERS']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'write-grid ORDERS -> DBGrid2'), R.StdOut);
  R:= WrAll(VDfm, 'bvOrders');
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied \d+, written 2'), R.StdOut);
  R:= WrAll(VDfm, 'lvOrders');
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied \d+, written 2'), R.StdOut);
  R:= Wr(['--dfm', VDfm, '--to', 'bvOrders']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '0 changes, 0 blocked'), R.StdOut);
end;

procedure PartGolden(pSeq: TT4e3Seq);
begin
  var Gold: string:= TPath.Combine(GFix, 'golden');
  var Missing: string:= '';
  for var Gf: string in ['p1-1.61-tvOrders.txt', 'p1-1.61-tvOrders.json', 'p1-1.61-DBGrid1.txt', 'p1-1.61-DBGrid1.json'] do
    if not TFile.Exists(TPath.Combine(Gold, Gf)) then
      Missing:= Missing + ' ' + Gf;
  if not pSeq.Add(Missing = '', 'pinned golden missing:' + Missing, True) then
    Exit;
  var Pdfm: string:= TPath.Combine(NewForm('props'), 'uGridWrite.dfm');
  for var V: string in ['tvOrders', 'DBGrid1'] do
  begin
    var Gt: string:= Norm(TFile.ReadAllText(TPath.Combine(Gold, 'p1-1.61-' + V + '.txt'), TEncoding.UTF8), Pdfm).TrimRight([#10]);
    var Gj: string:= Norm(TFile.ReadAllText(TPath.Combine(Gold, 'p1-1.61-' + V + '.json'), TEncoding.UTF8), Pdfm).TrimRight([#10]);
    var New_: TDLProcResult:= Wr(['--dfm', Pdfm, '--to', V]);
    var Nj: TDLProcResult:= Wr(['--dfm', Pdfm, '--to', V, '--json']);
    var Nt: string:= Norm(New_.StdOut, Pdfm).TrimRight([#10]);
    var Njn: string:= Norm(Nj.StdOut, Pdfm).TrimRight([#10]);
    var Nk: TJSONObject:= TT4e3.JsonObj(Nj.StdOut);
    try
      pSeq.Add((New_.ExitCode = 0) and (Nt = Gt) and (Nk <> nil) and (ArrN(Nk, 'selection') = 0) and (ArrN(Nk, 'propertyChanges') = 0)  // dl:ok boolean-expression-complexity@e5cc -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
        and (ArrN(Nk, 'dfmText') = 0) and (Strip(Njn) = Strip(Gj)), 'golden:'#10 + Gt + #10'new:'#10 + Nt);
    finally
      Nk.Free;
    end;
    pSeq.Add((Nt <> Gt + 'x') and (Nt <> Gt.Replace('write-grid', 'write-gri')) and (Strip(Njn) <> Strip(Gj.Replace('"verb"', '"verbX"'))),
      'the comparison cannot fail');
  end;
end;

procedure PartProps(pSeq: TT4e3Seq);
begin
  var Pdfm: string:= TPath.Combine(GWork, 'props\uGridWrite.dfm');
  var R: TDLProcResult:= Wr(['--dfm', Pdfm, '--to', 'tvOrders', '--columns', 'tvNope']);
  pSeq.Add((R.ExitCode = 2) and TT4e3.Rx(R.StdOut, 'has no column tvNope; its columns: tvOrdersQTY'), R.StdOut);
  R:= Wr(['--dfm', Pdfm, '--to', 'tvOrders', '--columns', 'tvOrdersQTY', '--json']);
  var J: TJSONObject:= TT4e3.JsonObj(R.StdOut);
  var PPlan: string:= '';
  try
    if J <> nil then
      PPlan:= TT4e3.JsonStr(J, 'plan');
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (ArrN(J, 'selection') = 1) and (TT4e3.JsonStr(J, 'selection[0]') = 'tvOrdersQTY')  // dl:ok boolean-expression-complexity@eafe -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (ArrN(J, 'propertyChanges') = 1) and (TT4e3.JsonStr(J, 'propertyChanges[0].id') = '8') and (TT4e3.JsonStr(J, 'propertyChanges[0].property') = 'Caption')
      and (TT4e3.JsonStr(J, 'propertyChanges[0].current') = 'Quantity') and (TT4e3.JsonStr(J, 'propertyChanges[0].repository') = 'Qty')
      and (TT4e3.JsonStr(J, 'propertyChanges[0].source') = 'DL_FIELDS_INFO.DISPLAY_LABEL') and (TT4e3.JsonStr(J, 'changeSet.changes[7].checked') <> 'true')
      and (CountElem(J, 'dfmText', 'object', 'tvOrdersQTY') = 1), R.StdOut);
  finally
    J.Free;
  end;
  var H0: string:= TT4e3.HashOf(Pdfm);
  R:= Wr(['--dfm', Pdfm, '--to', 'tvOrders', '--columns', 'tvOrdersQTY', '--apply', '--dry-run']);
  pSeq.Add((R.ExitCode = 0) and (TT4e3.HashOf(Pdfm) = H0), R.StdOut);
  var Sel: string:= TPath.Combine(GWork, 'props.txt');
  TT4e3.WriteUtf8(Sel, '# plan ' + PPlan + #13#10'8'#13#10);
  R:= Wr(['--dfm', Pdfm, '--to', 'tvOrders', '--columns', 'tvOrdersQTY', '--select', Sel]);
  var PText: string:= TFile.ReadAllText(Pdfm, TEncoding.UTF8);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied 1, written 1') and TT4e3.Rx(PText, 'Caption = ''Qty''') and not TT4e3.Rx(PText, 'Quantity'), R.StdOut);
  var P9: string:= NewForm('props9');
  R:= Wr(['--dfm', TPath.Combine(P9, 'uGridWrite.dfm'), '--to', 'tvOrders', '--columns', 'tvOrdersQTY', '--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied 6, written 2')
    and TT4e3.Rx(TFile.ReadAllText(TPath.Combine(P9, 'uGridWrite.dfm'), TEncoding.UTF8), 'Caption = ''Quantity'''), R.StdOut);
end;

procedure PartLoadProps(pSeq: TT4e3Seq; out pPl: string);
begin
  pPl:= NewForm('propload');
  var Pldfm: string:= TPath.Combine(pPl, 'uGridWrite.dfm');
  var Pairs: TArray<TArray<string>>:= [['tvOrders', 'tvOrdersQTY'], ['DBGrid1', 'ID']];
  for var Pair: TArray<string> in Pairs do
  begin
    var D: TDLProcResult:= Wr(['--dfm', Pldfm, '--to', Pair[0], '--columns', Pair[1]]);
    var F: string:= TPath.Combine(GWork, 'all-' + Pair[0] + '.txt');
    TT4e3.WriteUtf8(F, '# plan ' + PlanOf(D.StdOut) + #13#10'all'#13#10);
    var R: TDLProcResult:= Wr(['--dfm', Pldfm, '--to', Pair[0], '--columns', Pair[1], '--select', F]);
    pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied \d+, written'), R.StdOut);
  end;
end;

function ReplaceGroup1(const pText, pPattern, pSuffix: string): string;  // dl:ok duplicate-code@63f0 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= pText;
  var Ms: TMatchCollection:= TRegEx.Matches(pText, pPattern);
  for var I: Integer:= Ms.Count - 1 downto 0 do
    Result:= Copy(Result, 1, Ms[I].Index - 1) + Ms[I].Groups[1].Value + pSuffix + Copy(Result, Ms[I].Index + Ms[I].Length, MaxInt);
end;
procedure PartForms(pSeq: TT4e3Seq; const pCli, pVw, pPl: string);
begin
  var Before: string:= BuildForm(NewForm('load0'));
  pSeq.Add(TT4e3.Rx(Before, 'LOADED$') and TT4e3.Rx(Before, '(?m)^tvOrders\|TcxGridDBTableView\|items=1\r?$')
    and TT4e3.Rx(Before, '(?m)^DBGrid1\|TDBGrid\|columns=1\|state=customized\r?$') and TT4e3.Rx(Before, '(?m)^DBGrid2\|TDBGrid\|columns=\d+\|state=default\r?$'), Before);
  var After: string:= BuildForm(pCli);
  pSeq.Add(TT4e3.Rx(After, 'LOADED$') and TT4e3.Rx(After, '(?m)^tvOrders\|TcxGridDBTableView\|items=8\r?$')
    and TT4e3.Rx(After, '(?m)^DBGrid1\|TDBGrid\|columns=6\|state=customized\r?$') and TT4e3.Rx(After, '(?m)^DBGrid2\|TDBGrid\|columns=6\|state=customized\r?$'), After);
  var Qty: string:= '';
  for var L: string in TT4e3.Lines(Before) do
    if TT4e3.Rx(L, '^  tvOrdersQTY\|') then
      Qty:= Qty + L;  // dl:ok concat-in-loop@3350 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  pSeq.Add((Qty <> '') and TT4e3.Rx(After, TRegEx.Escape(Qty.TrimRight([#13]))), Qty);
  pSeq.Add(TT4e3.Rx(After, '(?ms)^  tvOrdersQTY\|.*^  tvOrdersPRICE\|TcxGridDBColumn\|PRICE\|caption=Price\|width=72\|editor=TcxSpinEditProperties\|text=>x\|draw=\|published=TRUE\r?$.*^  tvOrdersID\|TcxGridDBColumn\|ID\|caption=Id\|width=(?!40\|)\d+\|')
    and TT4e3.Rx(After, '(?m)^  tvOrdersTOTAL\|TcxGridDBColumn\|TOTAL\|caption=Total\|') and TT4e3.Rx(After, '(?m)^  tvOrdersSTATUS_NAME\|TcxGridDBColumn\|STATUS_NAME\|caption=Status\|'), After);
  pSeq.Add(TT4e3.Rx(After, '(?m)^  tvOrdersSTATUS_ICON\|TcxGridDBColumn\|\|caption=State\|width=24\|editor=\|text=>x\|draw=tvOrdersSTATUS_ICONCustomDrawCell\|published=TRUE\r?$')
    and TT4e3.Rx(After, '(?m)^  tvOrdersLABEL_TEXT\|TcxGridDBColumn\|\|caption=Label\|width=80\|editor=\|text=tvOrdersLABEL_TEXTGetDisplayText><x>\|draw=\|published=TRUE\r?$'), After);
  pSeq.Add(TT4e3.Rx(After, '(?ms)^DBGrid1\|.*?^  0\|ID\|caption=ID\|width=40\r?$\s+^  1\|QTY\|caption=Qty\|')
    and TT4e3.Rx(After, '(?ms)^DBGrid2\|.*?^  0\|ID\|caption=Id\|width=(?!40\r?$)\d+\r?$'), After);
  var Vb: string:= BuildViews(NewViews('vload0'));
  pSeq.Add(TT4e3.Rx(Vb, 'LOADED$') and TT4e3.Rx(Vb, '(?m)^bvOrders\|TcxGridDBBandedTableView\|bands=1\|items=1\r?$')
    and TT4e3.Rx(Vb, '(?m)^  bvOrdersID\|TcxGridDBBandedColumn\|ID\|band=0\|') and TT4e3.Rx(Vb, '(?m)^lvOrders\|TcxGridDBLayoutView\|items=1\r?$')
    and TT4e3.Rx(Vb, '(?m)^  lvOrdersID\|TcxGridDBLayoutViewItem\|ID\|layoutitem=lvOrdersLayoutItem1\|group=lvOrdersGroup1\|'), Vb);
  var Va: string:= BuildViews(pVw);
  pSeq.Add(TT4e3.Rx(Va, 'LOADED$') and TT4e3.Rx(Va, '(?m)^bvOrders\|TcxGridDBBandedTableView\|bands=3\|') and TT4e3.Rx(Va, '(?m)^  band1\|caption=Amounts\|')  // dl:ok boolean-expression-complexity@5e21 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and TT4e3.Rx(Va, '(?m)^  band2\|caption=Detail\|width=80\|parent=1\r?$')
    and TT4e3.Rx(Va, '(?m)^  bvOrdersQTY\|TcxGridDBBandedColumn\|QTY\|band=2\|col=\d\|row=0\|lines=2\|published=TRUE\r?$')
    and TT4e3.Rx(Va, '(?m)^  bvOrdersID\|TcxGridDBBandedColumn\|ID\|band=0\|col=0\|row=0\|'), Va);
  pSeq.Add(TT4e3.Rx(Va, '(?m)^  lvOrdersQTY\|TcxGridDBLayoutViewItem\|QTY\|layoutitem=lvOrdersLayoutItem2\|group=lvOrdersGroup2\|published=TRUE\r?$')
    and TT4e3.Rx(Va, '(?m)^  lvOrdersID\|TcxGridDBLayoutViewItem\|ID\|layoutitem=lvOrdersLayoutItem1\|group=lvOrdersGroup1\|'), Va);
  pSeq.Add(TT4e3.Rx(Va, '(?m)^  bvOrdersNOTE\|TcxGridDBBandedColumn\|NOTE\|band=0\|col=[1-9]\d*\|row=0\|')
    and TT4e3.Rx(Va, '(?m)^  shown\|bvOrdersNOTE\|hasband=TRUE\|visible=TRUE\|visibleindex=\d+\r?$'), Va);
  var V61: string:= NewViews('vload61');
  var D61: string:= TPath.Combine(V61, 'uGridPlace.dfm');
  var O61: TDLProcResult:= WrAll(D61, 'bvOrders');
  var T61: string:= TFile.ReadAllText(D61, TEncoding.UTF8);
  T61:= ReplaceGroup1(T61, '(?s)(object bvOrdersNOTE: TcxGridDBBandedColumn\r\n(?:(?!\s+end\r\n).)*?)\s+Position\.BandIndex = 0\r\n\s+Position\.ColIndex = \d+\r\n', #13#10);
  TFile.WriteAllText(D61, T61, TEncoding.ASCII);
  var Vb61: string:= BuildViews(V61);
  pSeq.Add(TT4e3.Rx(T61, 'object bvOrdersNOTE') and TT4e3.Rx(Vb61, 'LOADED$')
    and TT4e3.Rx(Vb61, '(?m)^  shown\|bvOrdersNOTE\|hasband=FALSE\|visible=TRUE\|visibleindex=-1\r?$'), O61.StdOut + #10 + Vb61);
  var Pa: string:= BuildForm(pPl);
  pSeq.Add(TT4e3.Rx(Pa, 'LOADED$') and TT4e3.Rx(Pa, '(?m)^  tvOrdersQTY\|TcxGridDBColumn\|QTY\|caption=Qty\|') and TT4e3.Rx(Pa, '(?ms)^DBGrid1\|.*?^  0\|ID\|caption=Id\|width=40\r?$'), Pa);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  GFix:= TDLPaths.Repo('tests\fixtures\fieldrepo\gridwrite');
  GViewsFix:= TDLPaths.Repo('tests\fixtures\fieldrepo\gridviews');
  GBin:= TPath.Combine(pWork, 'GridWriteTests.exe');
  GRepoFile:= TPath.Combine(pWork, 'orders.dlrepo');
  try
    if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_gridwrite_tests_local.bat', [pWork], ERR_RX, '') then
      Exit;
    if not TT4e3.ExeThere(pSeq, GBin) then
      Exit;
    var U: TDLProcResult:= TT4e3.RunExe(GBin, [GFix], pWork);
    TT4e3.Verdict(pSeq, U, skNone, '', False, '^SUMMARY ');
    if pSeq.Stopped then
      Exit;
    if not pSeq.Add((TDLPaths.EngineExe <> '') and TFile.Exists(TDLPaths.EngineExe), 'engine not found', True) then
      Exit;
    var Mk: TDLProcResult:= TT4e3.RunExe(GBin, ['--make-repo', GRepoFile], pWork);
    pSeq.Add(TFile.Exists(GRepoFile), Mk.StdOut);
    var Cli: string:= NewForm('cli');
    PartTwoA(pSeq, Cli);
    var Vw: string;
    PartTwoB(pSeq, Cli, Vw);
    PartGolden(pSeq);
    if pSeq.Stopped then
      Exit;
    PartProps(pSeq);
    var Pl: string;
    PartLoadProps(pSeq, Pl);
    PartForms(pSeq, Cli, Vw, Pl);
  except
    on E: Exception do
      pSeq.Add(False, 'ABORT: ' + E.Message, True);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3v160frwrite');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V160FrwriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V160FrwriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V160FrwriteTest.T4e3V160FrwriteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V160FrwriteCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V160FrwriteTest);

end.