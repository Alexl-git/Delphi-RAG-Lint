unit DLT.V230xres23c.LibCast;

/// <summary>2.3 lane XRES23C (library member binding): a hard cast to a LIBRARY type whose name does not follow the
/// T + capital convention (`TcxGridDBColumn(X)`, `TcxGridDBTableView(V)`) types its receiver through the library
/// store, so the member after the cast binds -- and every further step whose library member's result type is known
/// (`TcxGridDBTableView(V).DataController.DataSource.DataSet.Refresh`).</summary>
/// <remarks>One fixture project is written to a scratch folder, indexed with the platform library (read only;
/// DLT_LIBRARY_DB names another, e.g. a lane's copy) and asked, per probe (member name + receiver text), for its
/// stored external target and its bound project symbol. Controls: a variable of the same library type and a
/// conventional library cast (`TStringList(X)`) bound before this lane and must still bind. Negative: a member the
/// cast type does not declare, and a cast head that names no library type, stay unbound. Category v230xres23c.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  EXres23cSetup = class(Exception);

  /// <summary>Member accesses after a hard cast to a library type.</summary>
  [TestFixture]
  [Category('v230xres23c')]
  TDLV230Xres23cLibCast = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pName, pReceiver: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The member named at the receiver binds: the probe answers
    /// '&lt;external target&gt;|&lt;bound project symbol&gt;'.</summary>
    /// <param name="pName">The member (call or member access) name.</param>
    /// <param name="pReceiver">Its receiver text as the extractor writes it.</param>
    /// <param name="pExpected">The expected probe answer.</param>
    [Test]
    [TestCase('cast to a lower-case-prefixed library class', 'DataBinding,TcxGridDBColumn(X),cxGridDBTableView.TcxGridDBColumn.DataBinding|')]
    [TestCase('one step after the cast', 'FieldName,TcxGridDBColumn(X).DataBinding,cxGridDBDataDefinitions.TcxGridItemDBDataBinding.FieldName|')]
    [TestCase('cast of a library subscript', 'DataBinding,TcxGridDBColumn(AView.Items[i]),cxGridDBTableView.TcxGridDBColumn.DataBinding|')]
    [TestCase('cast of a subscript, one step further', 'FieldName,TcxGridDBColumn(AView.Items[i]).DataBinding,cxGridDBDataDefinitions.TcxGridItemDBDataBinding.FieldName|')]
    [TestCase('cast head of a chain', 'DataController,TcxGridDBTableView(V),cxGridDBTableView.TcxGridDBTableView.DataController|')]
    [TestCase('chain step 2', 'DataSource,TcxGridDBTableView(V).DataController,cxGridDBDataDefinitions.TcxGridDBDataController.DataSource|')]
    [TestCase('chain step 3 into the RTL', 'DataSet,TcxGridDBTableView(V).DataController.DataSource,Data.DB.TDataSource.DataSet|')]
    [TestCase('chain step 4', 'Refresh,TcxGridDBTableView(V).DataController.DataSource.DataSet,Data.DB.TDataSet.Refresh|')]
    [TestCase('control: variable of the library type', 'DataBinding,Col,cxGridDBTableView.TcxGridDBColumn.DataBinding|')]
    [TestCase('control: variable, one step further', 'FieldName,Col.DataBinding,cxGridDBDataDefinitions.TcxGridItemDBDataBinding.FieldName|')]
    [TestCase('control: conventional library cast', 'Sort,TStringList(X),System.Classes.TStringList.Sort|')]
    [TestCase('control: project cast', 'Run,TzzLocal(X),|XcCases.TzzLocal.Run')]
    procedure MemberBinds(const pName, pReceiver, pExpected: string);
    /// <summary>Negative controls: a member the library cast type does not declare, and a member after a cast head
    /// that names no library type, stay unbound (probe '|').</summary>
    /// <param name="pName">The undeclared member name.</param>
    /// <param name="pReceiver">Its receiver text.</param>
    [Test]
    [TestCase('member the cast type lacks', 'NoSuchColMember,TcxGridDBColumn(X)')]
    [TestCase('cast head no library declares', 'NoSuchCastHead,Tzzq(X)')]
    procedure UndeclaredMemberStaysUnbound(const pName, pReceiver: string);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'XcFx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v230 XRES23C: the platform library DB lives at this fixed machine path; read only
  LIBRARY_ENV = 'DLT_LIBRARY_DB';
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  NO_TARGET = '|';
  DPR =
    'program XcFx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  XcCases in ''XcCases.pas'';'#10 +
    'begin'#10'  RunAll;'#10'end.'#10;
  CASES =
    'unit XcCases;'#10 +
    'interface'#10 +
    'uses'#10 +
    '  System.SysUtils, System.Classes, Data.DB, cxGridCustomTableView, cxGridDBTableView;'#10 +
    'type'#10 +
    '  TzzLocal = class'#10 +
    '  public'#10 +
    '    procedure Run;'#10 +
    '  end;'#10 +
    'procedure RunAll;'#10 +
    'implementation'#10 +
    'procedure TzzLocal.Run; begin end;'#10 +
    'procedure RunAll;'#10 +
    'var'#10 +
    '  X, V: TObject;'#10 +
    '  AView: TcxCustomGridTableView;'#10 +
    '  i: Integer;'#10 +
    '  S: string;'#10 +
    '  Col: TcxGridDBColumn;'#10 +
    'begin'#10 +
    '  S := TcxGridDBColumn(X).DataBinding.FieldName;'#10 +
    '  S := TcxGridDBColumn(AView.Items[i]).DataBinding.FieldName;'#10 +
    '  TcxGridDBTableView(V).DataController.DataSource.DataSet.Refresh;'#10 +
    '  S := Col.DataBinding.FieldName;'#10 +
    '  TStringList(X).Sort;'#10 +
    '  TzzLocal(X).Run;'#10 +
    '  TcxGridDBColumn(X).NoSuchColMember;'#10 +
    '  Tzzq(X).NoSuchCastHead;'#10 +
    'end;'#10 +
    'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV230Xres23cLibCast.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23c');
  try
    var Lib: string:= GetEnvironmentVariable(LIBRARY_ENV);
    if Lib = '' then Lib:= LIBRARY_DB;
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'XcCases.pas'), CASES);
    FDb:= TPath.Combine(FWork, 'xc.sqlite');
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', Lib]);
    if not TFile.Exists(FDb) then
      raise EXres23cSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v230 XRES23C: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230Xres23cLibCast.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ '<external target>|<call edge target, else the ref's own symbol>' of the call or member access named pName at
  receiver pReceiver; the resolved row wins when several refs match (MAX: '|' sorts before any text) }
function TDLV230Xres23cLibCast.Probe(const pName, pReceiver: string): string;
begin
  var Sql: string:= 'SELECT MAX(COALESCE(r.external_target, '''') || ''|'' || COALESCE(s.qualified_name, ' +
    'o.qualified_name, '''')) FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = e.target_symbol_id LEFT JOIN symbols o ON o.id = r.symbol_id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.receiver_text = ''' + pReceiver + ''' ' +
    'AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise EXres23cSetup.Create('sql gave no row for ' + pName + ' at ' + pReceiver + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= M.Groups[1].Value;
end;

procedure TDLV230Xres23cLibCast.MemberBinds(const pName, pReceiver, pExpected: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(pExpected, Probe(pName, pReceiver), pName + ' at ' + pReceiver);
end;

procedure TDLV230Xres23cLibCast.UndeclaredMemberStaysUnbound(const pName, pReceiver: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(NO_TARGET, Probe(pName, pReceiver), pName + ' at ' + pReceiver);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230Xres23cLibCast);

end.