unit DLT.V280ctorcall28.CallSites;

/// <summary>2.8 CTORCALL28. A call without parentheses inside an expression has no row of kind 'call'. The row it has carries
/// a call edge (project routine) or external_kind 'parenless-call' (library routine), and the readers of calls find it.
/// A routine taken as a value is no call.</summary>
/// <remarks>RED on the base: every check that starts with mark_, callees_, context_, flow_, writer_ or sequence_, but the silent
/// controls beside them. Category v280ctorcall28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The spellings of a call, a project unit against a library unit.</summary>
  [TestFixture]
  [Category('v280ctorcall28')]
  TDLTV280ctorcall28Test = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FDb: string;
    function Answer(const pArgs: array of string): string;
    function Sequence(const pRoutine: string): string;
    procedure CheckMark(const pId, pRoutine, pName, pWant: string);
    procedure CheckText(const pId, pText, pMust, pMustNot: string);
    procedure CheckMarks;
    procedure CheckReaders;
  public
    /// <summary>Indexes the library and the project once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280ctorcall28Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  AREA = 'v280ctorcall28';
  FIXTURE = 'tests\dltester\areas\v280ctorcall28\fixture';
  UNIT_NAME = 'CsApp.';
  { kind, external_kind and edge ('call' or 'address') of the rows of one name in one routine, one '<...>' per row }
  SQL_ROWS = 'SELECT ''row<'' || r.kind || '','' || COALESCE(r.external_kind, '''') || '','' || CASE WHEN e.ref_id IS NULL THEN '''' ' +
    'ELSE COALESCE(e.edge_kind, ''call'') END || ''>'' FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
    'LEFT JOIN call_edges e ON e.ref_id = r.id WHERE s.name = ''%s'' AND r.name_text = ''%s'' ORDER BY r.kind';

function TDLTV280ctorcall28Test.Answer(const pArgs: array of string): string;
begin
  var Args: TArray<string>:= nil;
  for var S: string in pArgs do Args:= Args + [S];
  Result:= FFx.Run(Args + ['--db', FDb]).Out;
end;

{ The source of the sequence chart of a routine. }
function TDLTV280ctorcall28Test.Sequence(const pRoutine: string): string;
begin
  var Folder: string:= FFx.P('sequence_' + pRoutine);
  Answer(['ask', 'sequence', '--target', UNIT_NAME + pRoutine, '--plain', '--out-root', Folder]);
  Result:= '';
  if not TDirectory.Exists(Folder) then Exit;
  for var Name: string in TDirectory.GetFiles(Folder, '*.dot', TSearchOption.soAllDirectories) do Result:= Result + TFile.ReadAllText(Name);
end;

{ pWant is the whole set of rows, in the order of their kinds. }
procedure TDLTV280ctorcall28Test.CheckMark(const pId, pRoutine, pName, pWant: string);
begin
  var Text: string:= Answer(['sql', '--query', Format(SQL_ROWS, [pRoutine, pName])]);
  var Rows: string:= '';
  var Parts: TArray<string>:= Text.Split([#10'row<']);  { the first part is the heading }
  for var I: Integer:= 1 to High(Parts) do Rows:= Rows + '<' + Parts[I].Substring(0, Parts[I].IndexOf('>') + 1);
  FRec.Add(pId, Rows = pWant, Text);
end;

procedure TDLTV280ctorcall28Test.CheckText(const pId, pText, pMust, pMustNot: string);
begin
  FRec.Add(pId, ((pMust = '') or C4Rx(pText, pMust)) and ((pMustNot = '') or not C4Rx(pText, pMustNot)), pText);
end;

procedure TDLTV280ctorcall28Test.CheckMarks;
begin
  { the project side: right before 2.8 as well }
  CheckMark('edge_ctor', 'ProjectCtor', 'Create', '<member-access,,call>');
  CheckMark('edge_class_function', 'ProjectClassFunction', 'Build', '<member-access,,call>');
  CheckMark('edge_plain', 'ProjectPlain', 'Plain', '<read,,call>');
  CheckMark('edge_getter', 'ProjectGetter', 'Count', '<member-access,,call>');
  CheckMark('edge_value', 'ProjectValue', 'Plain', '<read,,address>');
  { the library side }
  CheckMark('mark_ctor', 'LibraryCtor', 'Create', '<member-access,parenless-call,>');
  CheckMark('mark_function', 'LibraryFunction', 'Execute', '<member-access,parenless-call,>');
  CheckMark('mark_assigned', 'LibraryAssigned', 'Execute', '<member-access,parenless-call,>');
  CheckMark('mark_unit_name', 'LibraryUnitName', 'LibTicks', '<member-access,parenless-call,>');
  CheckMark('mark_generic', 'LibraryGeneric', 'Keep', '<member-access,parenless-call,>');
  CheckMark('mark_address', 'LibraryAddress', 'Execute', '<member-access,proc-value,>');
  CheckMark('mark_event', 'LibraryEvent', 'Execute', '<member-access,proc-value,>');
  CheckMark('silent_ctor_parens', 'LibraryCtorParens', 'Create', '<call,,><member-access,,>');
  CheckMark('silent_statement', 'LibraryStatement', 'Clear', '<call,,><member-access,,>');
  CheckMark('silent_property', 'LibraryProperty', 'Name', '<member-access,,>');
  CheckMark('silent_arguments', 'LibraryArguments', 'Find', '<call,,><member-access,,>');
end;

procedure TDLTV280ctorcall28Test.CheckReaders;
begin
  CheckText('callees_ctor', Answer(['find-callees', '--qname', UNIT_NAME + 'LibraryCtor']), 'CsLib\.TLibDialog\.Create', '');
  CheckText('callees_function', Answer(['find-callees', '--qname', UNIT_NAME + 'LibraryFunction']), 'CsLib\.TLibDialog\.Execute', '');
  CheckText('callees_once', Answer(['find-callees', '--qname', UNIT_NAME + 'LibraryCtorParens']), 'TLibDialog\.Create',
    '(?s)TLibDialog\.Create.*TLibDialog\.Create');
  CheckText('silent_callees_property', Answer(['find-callees', '--qname', UNIT_NAME + 'LibraryProperty']), '', 'TLibDialog');
  CheckText('silent_callees_event', Answer(['find-callees', '--qname', UNIT_NAME + 'LibraryEvent']), '', 'TLibDialog\.Execute');
  CheckText('context_library_calls', Answer(['context', '--task', 'modify ' + UNIT_NAME + 'LibraryFunction', '--format', 'markdown']),
    'TLibDialog\.Execute', '');
  CheckText('flow_ctor', Answer(['flow', '--from', UNIT_NAME + 'ProjectCtor']), '(?s)call +CsApp\.TMaker\.Create .*call +CsApp\.Plain ', '');
  CheckText('flow_plain', Answer(['flow', '--from', UNIT_NAME + 'ProjectPlain']), 'call +CsApp\.Plain ', '');
  CheckText('flow_member', Answer(['flow', '--from', UNIT_NAME + 'ProjectMember']), 'call +CsApp\.TMaker\.Leaf ', '');
  CheckText('silent_flow_getter', Answer(['flow', '--from', UNIT_NAME + 'ProjectGetter']), 'reads Count -> CsApp\.TMaker\.GetCount ',
    '(?s)TMaker\.GetCount.*TMaker\.GetCount');
  CheckText('flow_library', Answer(['flow', '--from', UNIT_NAME + 'LibraryFunction']), 'library .*Execute', '');
  CheckText('silent_flow_value', Answer(['flow', '--from', UNIT_NAME + 'ProjectValue']), 'CsApp\.ProjectValue', 'CsApp\.Plain');
  CheckText('silent_flow_event', Answer(['flow', '--from', UNIT_NAME + 'LibraryEvent']), 'CsApp\.LibraryEvent', 'Execute');
  CheckText('writer_caller', Answer(['check-init', '--name', UNIT_NAME + 'Setting', '--at', 'CsApp.pas:82:12', '--json']),
    '"callers":\{"count":1,"top":\["CsApp\.ProjectWriter"\]', '');
  CheckText('sequence_project', Sequence('ProjectCtor'), '\d: Create', '');
  CheckText('sequence_library', Sequence('LibraryFunction'), '\d: Execute', '');
  CheckText('silent_sequence_getter', Sequence('ProjectGetter'), '\d: Writeln', '\d: (Get)?Count');
  CheckText('silent_sequence_value', Sequence('ProjectValue'), '\d: Writeln', '\d: Plain');
end;

procedure TDLTV280ctorcall28Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create(AREA);
  try
    TDirectory.CreateDirectory(FFx.P('lib'));
    TDirectory.CreateDirectory(FFx.P('app'));
    FFx.CopyFixture(FIXTURE + '\lib', 'lib');
    FFx.CopyFixture(FIXTURE + '\app', 'app');
    var LibDb: string:= FFx.P('lib.sqlite');
    FDb:= FFx.P('app.sqlite');
    FFx.Run(['index', FFx.P('lib'), '--db', LibDb]);
    FFx.Run(['index', FFx.P('app'), '--db', FDb, '--library-db', LibDb]);
    CheckMarks;
    CheckReaders;
  finally
    FFx.Free;
  end;
end;

procedure TDLTV280ctorcall28Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280ctorcall28Test.V280ctorcall28Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V280ctorcall28Check', [
    'edge_ctor', 'edge_class_function', 'edge_plain', 'edge_getter', 'edge_value',
    'mark_ctor', 'mark_function', 'mark_assigned', 'mark_unit_name', 'mark_generic', 'mark_address', 'mark_event',
    'silent_ctor_parens', 'silent_statement', 'silent_property', 'silent_arguments',
    'callees_ctor', 'callees_function', 'callees_once', 'silent_callees_property', 'silent_callees_event', 'context_library_calls',
    'flow_ctor', 'flow_plain', 'flow_member', 'silent_flow_getter', 'flow_library', 'silent_flow_value', 'silent_flow_event',
    'writer_caller', 'sequence_project', 'sequence_library', 'silent_sequence_getter', 'silent_sequence_value']);
  TDUnitX.RegisterTestFixture(TDLTV280ctorcall28Test);

end.
