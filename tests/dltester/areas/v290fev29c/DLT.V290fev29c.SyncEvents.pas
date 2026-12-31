unit DLT.V290fev29c.SyncEvents;

/// <summary>2.9 lane FEV29-C: `repo sync-events`, the OnCalcFields offer of `repo write-dfm`, and the warnings a form adds to
/// `repo event-side --list --dfm`.</summary>
/// <remarks>Spec: docs\wiki\repo-sync-events.md. The sample is an invented table DEMO_ORDER: a client form with four events
/// (EVMARK_ marks each), a second client form and a server data module with none. Category v290fev29c.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>The engine on a repository and copies of the sample forms.</summary>
  [TestFixture]
  [Category('v290fev29c')]
  TDLV290Fev29cTest = class
  strict private
    FDir: string;
    function PathOf(const pName: string): string;
    function Text(const pName: string): string;
    procedure Put(const pName, pText: string);
    procedure Change(const pName, pOld, pNew: string);
    procedure ToBinary(const pName: string);
    function FromRepository(const pArgs: TArray<string>): string;
    function TextOfBinary(const pName: string): string;
    function Engine(const pArgs: TArray<string>): TDLRunResult;
    function Repo(const pArgs: TArray<string>): TDLRunResult;
    function Sync(const pArgs: TArray<string>): TDLRunResult;
    function SyncOk(const pArgs: TArray<string>): string;
    function SyncBoth(const pArgs: TArray<string>): string;
    class function CountOf(const pPart, pText: string): Integer;
    procedure WriteSelection(const pOutput: string; const pIds: array of Integer);
    procedure MakeProject(const pName: string; const pUnits: array of string);
    procedure ServerUnit(const pName, pBody: string);
    procedure Build(const pCompiler: string);
    procedure AddEvent(const pForm, pDataset, pEvent, pParams, pCode: string);
    procedure AddThreeEvents;
    function ApplyAll(const pArgs: TArray<string>): string;
    function BothArgs: TArray<string>;
    function Scalar(const pRepo, pSql: string): string;
    procedure ReadForm;
  public
    /// <summary>The sample forms and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A1: one command brings the three field events and OnCalcFields into the second form, and only those of both sides
    /// into the server module; the source keeps its bytes; the second run is empty.</summary>
    [Test] procedure A1_OneCommand;
    /// <summary>A2: a dry run changes no file and no byte of the repository.</summary>
    [Test] procedure A2_DryRun;
    /// <summary>A3: the forms and the module compile, load and have the events, as text and as binary DFM.</summary>
    [Test]
    [TestCase('win32 text', 'dcc32.exe,text')]
    [TestCase('win64 text', 'dcc64.exe,text')]
    [TestCase('win32 binary', 'dcc32.exe,binary')]
    [TestCase('win64 binary', 'dcc64.exe,binary')]
    procedure A3_CompilesAndLoads(const pCompiler, pFormat: string);
    /// <summary>A4: a selection made before a file changed is refused, whichever file it was.</summary>
    [Test]
    [TestCase('source unit', 'ClientForm.pas')]
    [TestCase('target form', 'ServerDm.dfm')]
    [TestCase('target unit', 'SecondForm.pas')]
    procedure A4_ChangedFile(const pFile: string);
    /// <summary>A5: a selection writes its rows only; a row without the repository row it needs is refused.</summary>
    [Test] procedure A5_Selection;
    /// <summary>A6: a --select file without a plan line is refused.</summary>
    [Test] procedure A6_NoPlanLine;
    /// <summary>B1: a binary DFM stays binary, its text is that of the text run, and without the new lines it is the old form.</summary>
    [Test] procedure B1_BinaryForm;
    /// <summary>B2: bytes outside the new lines stay: a text form with odd values, line by line.</summary>
    [Test] procedure B2_OtherBytes;
    /// <summary>C1: a handler written by hand is left as it is and named; the other events are written.</summary>
    [Test] procedure C1_HandWritten;
    /// <summary>C2: an empty handler takes the stored code.</summary>
    [Test] procedure C2_EmptyHandler;
    /// <summary>C3: code that changed in the source replaces the region in the targets, nothing else.</summary>
    [Test] procedure C3_ChangedCode;
    /// <summary>C4: a region somebody edited is left as it is and named; the other files are written.</summary>
    [Test] procedure C4_EditedRegion;
    /// <summary>C5: an inherited dataset gets no OnCalcFields: its ancestor may have one.</summary>
    [Test] procedure C5_InheritedDataset;
    /// <summary>C6: an event the unit assigns in code gets no second handler.</summary>
    [Test] procedure C6_AssignedInCode;
    /// <summary>C7: a dataset without persistent fields is named.</summary>
    [Test] procedure C7_NoPersistentFields;
    /// <summary>C8: a target that cannot be read is named, the other one is written.</summary>
    [Test] procedure C8_DamagedTarget;
    /// <summary>C9: a target unit with other than ASCII text keeps its bytes and gets the new handlers.</summary>
    [Test] procedure C9_AnsiUnit;
    /// <summary>C10: an event of the source that has no code there and no handler in the target is not made up.</summary>
    [Test] procedure C10_EventNotInSource;
    /// <summary>C11: events of a dataset without a table go into the repository only, and the run says so.</summary>
    [Test] procedure C11_DatasetWithoutTable;
    /// <summary>D1: a display event somebody gave to both sides gets into the server module; the line says so.</summary>
    [Test] procedure D1_DisplayEventOnServer;
    /// <summary>D2: a check somebody gave to one side stays out of the other.</summary>
    [Test]
    [TestCase('client', 'client,SecondForm.pas,ServerDm.pas')]
    [TestCase('server', 'server,ServerDm.pas,SecondForm.pas')]
    procedure D2_OneSide(const pSide, pWith, pWithout: string);
    /// <summary>D3: a side changed to client after the sync: the handler in the server module stays, and is named.</summary>
    [Test] procedure D3_SideChangedLater;
    /// <summary>D4: a server module named with --to is known by the server project.</summary>
    [Test] procedure D4_ServerProjectKnowsTheSide;
    /// <summary>D5: a targets file gives the sides.</summary>
    [Test] procedure D5_TargetsFile;
    /// <summary>E1: code that names a control of the source form gets a warning and is not written where the control is not.</summary>
    [Test] procedure E1_ComponentByName;
    /// <summary>E2: a routine of the form's unit that opens a dialog, directly or through another one.</summary>
    [Test]
    [TestCase('direct', 'procedure AskUser; begin ShowMessage(''x''); end;|AskUser, which uses ShowMessage', '|')]
    [TestCase('through another', 'procedure Inner; begin MessageBeep(0); InputBox('''', '''', ''''); end; procedure AskUser; begin Inner; end;|AskUser, which uses Inner, which uses InputBox', '|')]
    [TestCase('itself', 'procedure AskUser; begin if False then AskUser; ShowMessage(''x''); end;|AskUser, which uses ShowMessage', '|')]
    procedure E2_OwnDialogRoutine(const pRoutine, pUse: string);
    /// <summary>E3: no warning for a routine without user interface, a dataset, a field, or a local of a control's name.</summary>
    [Test]
    [TestCase('plain routine', 'AskUser;')]
    [TestCase('member of an object', 'Query1.Tag := TEncoding.ASCII.CodePage;')]
    [TestCase('local', 'var edtQty: Integer; begin edtQty := 1; if edtQty = 2 then Abort; end;')]
    [TestCase('comment', 'Query1.Tag := 1; // edtQty')]
    procedure E3_NoWarning(const pCode: string);
    /// <summary>E4: a dialog routine of another unit is found with the project index, and only when the form uses that unit.</summary>
    [Test] procedure E4_RoutineOfAnotherUnit;
    /// <summary>F1: server code that sets a field past a client-only OnValidate: by name, by field component, by ORM property.</summary>
    [Test] procedure F1_ServerWrites;
    /// <summary>F2: the same event on both sides gives no line.</summary>
    [Test] procedure F2_BothSides;
    /// <summary>F3: a dataset on another table gives no line.</summary>
    [Test] procedure F3_OtherTable;
    /// <summary>F4: a unit that is in the client project only gives no line.</summary>
    [Test] procedure F4_ClientUnit;
    /// <summary>F5: a server project without an index: the run says that nothing was checked.</summary>
    [Test] procedure F5_NoIndex;
    /// <summary>G1: a wrong command line is exit 2 and names the reason.</summary>
    [Test]
    [TestCase('no source', '--to SecondForm.dfm|--from')]
    [TestCase('no target', '--from ClientForm.dfm|give a target')]
    [TestCase('no such source', '--from None.dfm --to SecondForm.dfm|does not exist')]
    [TestCase('no such target', '--from ClientForm.dfm --to None.dfm|does not exist')]
    [TestCase('source as target', '--from ClientForm.dfm --to ClientForm.dfm|among the targets')]
    [TestCase('twice', '--from ClientForm.dfm --to SecondForm.dfm --to-server SecondForm.dfm|twice')]
    procedure G1_Usage(const pLine: string);
    /// <summary>G2: the JSON document has targets, rows with sides, the plan and what was applied.</summary>
    [Test] procedure G2_Json;
    /// <summary>W1: write-dfm offers OnCalcFields for a dataset without one, unchecked; chosen, it is written.</summary>
    [Test] procedure W1_WriteDfmOffersCalc;
    /// <summary>W2: write-dfm still refuses a binary DFM.</summary>
    [Test] procedure W2_WriteDfmRefusesBinary;
    /// <summary>H1: a read keeps the events of the dataset for its table, with code, touched fields and side; the reports show
    /// them; a second read finds nothing.</summary>
    [Test] procedure H1_ReadAndReport;
    /// <summary>H2: the sync offers them, never checked; a plain --apply writes none.</summary>
    [Test] procedure H2_OfferedUnchecked;
    /// <summary>H3: chosen, they are written, compile, load and are assigned.</summary>
    [Test]
    [TestCase('win32 text', 'dcc32.exe,text')]
    [TestCase('win64 text', 'dcc64.exe,text')]
    [TestCase('win32 binary', 'dcc32.exe,binary')]
    [TestCase('win64 binary', 'dcc64.exe,binary')]
    procedure H3_CompilesAndLoads(const pCompiler, pFormat: string);
    /// <summary>H4: a handler a person wrote stays, also when every row is chosen that can be.</summary>
    [Test] procedure H4_HandWritten;
    /// <summary>H5: changed code: the region in a target is an unchecked row; chosen, it is replaced.</summary>
    [Test] procedure H5_ChangedCode;
    /// <summary>H6: a dataset event given to the client stays out of the server module.</summary>
    [Test] procedure H6_SideSet;
    /// <summary>H7: a dataset without a table: kept with the reason; only the dataset of the same name and fields gets it.</summary>
    [Test] procedure H7_NoTable;
    /// <summary>H8: a query over two tables: kept with the reason; only the one dataset that reads the same tables gets it.</summary>
    [Test]
    [TestCase('one', '1')]
    [TestCase('two', '2')]
    procedure H8_Join(pCount: Integer);
    /// <summary>H9: two datasets on one table with different code: both offered, none checked, no target gets either;
    /// once one is chosen for the repository, the targets are offered that one.</summary>
    [Test] procedure H9_TwoCodes;
    /// <summary>H10: a field the code names by text and that has no component stays by name, on the DataSet parameter.</summary>
    [Test] procedure H10_FieldByName;
    /// <summary>H11: a schema 13 repository: the dry run writes nothing, the migration keeps the rows, then the events are read;
    /// before it the read says what is missing.</summary>
    [Test] procedure H11_Migration;
    /// <summary>H12: the text backup holds the rows and restores them.</summary>
    [Test] procedure H12_Backup;
    /// <summary>H13: an OnCalcFields handler that cannot be cut into its fields is kept whole and written whole.</summary>
    [Test] procedure H13_WholeCalcHandler;
    /// <summary>H14: an inherited dataset gets no handler: its ancestor may have one.</summary>
    [Test] procedure H14_InheritedDataset;
    /// <summary>R1 (2.16): --from-repository writes handler, declaration, event and code in one run; the program compiles and has them; a
    /// second run has no change and writes no byte.</summary>
    [Test]
    [TestCase('win32 text', 'dcc32.exe,text')]
    [TestCase('win64 binary', 'dcc64.exe,binary')]
    procedure R1_SecondRunChangesNothing(const pCompiler, pFormat: string);
    /// <summary>R2: code changed in the repository: only that region is a change; after it a run has none.</summary>
    [Test] procedure R2_ChangedInRepository;
    /// <summary>R3: a handler written by hand is named and stays.</summary>
    [Test] procedure R3_HandWritten;
    /// <summary>R4: --undo gives the form and its unit their old bytes; a second --undo and a changed form are refused.</summary>
    [Test] procedure R4_Undo;
    /// <summary>R5: code that names a component of another form is unchecked with the index of the project, and written where the form
    /// has it.</summary>
    [Test] procedure R5_NameOfAnotherForm;
    /// <summary>R6: --dataset takes one dataset of the target; one it does not have is an error.</summary>
    [Test] procedure R6_OneDataset;
    /// <summary>R7: --from-repository with --from, or none of them, is a usage error; an event of the server is named, not written.</summary>
    [Test] procedure R7_UsageAndSide;
    /// <summary>H15: repo gen-handlers and repo write-dfm never add dataset code to a form by themselves.</summary>
    [Test] procedure H15_OtherWriters;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Compiler,
  DLT.Process,
  DLT.WorkDir;

const
  BIN = STUDIO_BIN64;
  BINARY_MARK = $FF;
  EXIT_USAGE_2 = 2;
  FIELDS_HEAD =
    '    SQL.Strings = ('#13#10 +
    '      ''SELECT ID, QTY, CODE FROM DEMO_ORDER'')'#13#10 +
    '    object Query1ID: TIntegerField'#13#10 +
    '      FieldName = ''ID'''#13#10 +
    '    end'#13#10 +
    '    object Query1QTY: TIntegerField'#13#10 +
    '      FieldName = ''QTY'''#13#10;
  FIELDS_CODE =
    '    end'#13#10 +
    '    object Query1CODE: TStringField'#13#10 +
    '      FieldName = ''CODE'''#13#10;
  FIELDS_CALC =
    '    end'#13#10 +
    '    object Query1DOUBLEQTY: TIntegerField'#13#10 +
    '      FieldKind = fkCalculated'#13#10 +
    '      FieldName = ''DOUBLEQTY'''#13#10 +
    '      Calculated = True'#13#10 +
    '    end'#13#10 +
    '  end'#13#10;
  EDIT_QTY =
    '  object edtQty: TEdit'#13#10 +
    '    Left = 8'#13#10 +
    '    Top = 8'#13#10 +
    '    Width = 121'#13#10 +
    '    Height = 21'#13#10 +
    '    TabOrder = 0'#13#10 +
    '  end'#13#10;
  SOURCE_DFM = 'object ClientForm: TClientForm'#13#10 + EDIT_QTY + '  object Query1: TFDQuery'#13#10 +
    '    OnCalcFields = Query1CalcFields'#13#10 + FIELDS_HEAD + '      OnValidate = Query1QTYValidate'#13#10 + FIELDS_CODE +
    '      OnGetText = Query1CODEGetText'#13#10'      OnSetText = Query1CODESetText'#13#10 + FIELDS_CALC + 'end'#13#10;
  TARGET_DFM = 'object %0:s: T%0:s'#13#10'  object Query1: TFDQuery'#13#10 + FIELDS_HEAD + FIELDS_CODE + FIELDS_CALC + 'end'#13#10;
  USES_LIST = 'uses'#13#10'  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet, FireDAC.Stan.Param, ' +
    'FireDAC.Stan.Option, FireDAC.Stan.Intf, FireDAC.Phys.Intf, FireDAC.DatS, FireDAC.DApt.Intf, FireDAC.Stan.Error, Vcl.Forms, ' +
    'Vcl.StdCtrls, Vcl.Controls, Vcl.Dialogs, Winapi.Windows;'#13#10#13#10;
  FIELD_LIST = '    Query1: TFDQuery;'#13#10'    Query1ID: TIntegerField;'#13#10'    Query1QTY: TIntegerField;'#13#10 +
    '    Query1CODE: TStringField;'#13#10'    Query1DOUBLEQTY: TIntegerField;'#13#10;
  VALIDATE_CODE = 'if Query1QTY.AsInteger < 0 then'#13#10'    raise Exception.Create(''EVMARK_VALIDATE'');';
  SOURCE_PAS = 'unit ClientForm;'#13#10#13#10'interface'#13#10#13#10 + USES_LIST + 'type'#13#10'  TClientForm = class(TForm)'#13#10 +
    '    edtQty: TEdit;'#13#10 + FIELD_LIST +
    '    procedure Query1CalcFields(DataSet: TDataSet);'#13#10 +
    '    procedure Query1QTYValidate(Sender: TField);'#13#10 +
    '    procedure Query1CODEGetText(Sender: TField; var Text: string; DisplayText: Boolean);'#13#10 +
    '    procedure Query1CODESetText(Sender: TField; const Text: string);'#13#10 +
    '  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10 +
    'procedure AskUser; begin MessageBeep(0); end;'#13#10#13#10 +
    'procedure TClientForm.Query1CalcFields(DataSet: TDataSet);'#13#10'begin'#13#10 +
    '  Query1DOUBLEQTY.AsInteger := Query1QTY.AsInteger * 2; // EVMARK_CALC'#13#10'end;'#13#10#13#10 +
    'procedure TClientForm.Query1QTYValidate(Sender: TField);'#13#10'begin'#13#10'  ' + VALIDATE_CODE + #13#10'end;'#13#10#13#10 +
    'procedure TClientForm.Query1CODEGetText(Sender: TField; var Text: string; DisplayText: Boolean);'#13#10'begin'#13#10 +
    '  Text := Query1CODE.AsString + ''EVMARK_GETTEXT'';'#13#10'end;'#13#10#13#10 +
    'procedure TClientForm.Query1CODESetText(Sender: TField; const Text: string);'#13#10'begin'#13#10 +
    '  Query1CODE.AsString := UpperCase(Text); // EVMARK_SETTEXT'#13#10'end;'#13#10#13#10'end.'#13#10;
  TARGET_PAS = 'unit %0:s;'#13#10#13#10'interface'#13#10#13#10 + USES_LIST + 'type'#13#10'  T%0:s = class(%1:s)'#13#10 + FIELD_LIST +
    '  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  SAMPLE_DPR = 'program Sample;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  System.SysUtils, FireDAC.DApt, ClientForm in ''ClientForm.pas'', ' +
    'SecondForm in ''SecondForm.pas'', ServerDm in ''ServerDm.pas'';'#13#10'var'#13#10'  VForm: TSecondForm;'#13#10'  VDm: TServerDm;'#13#10 +
    'begin'#13#10'  VForm := TSecondForm.Create(nil);'#13#10'  VDm := TServerDm.Create(nil);'#13#10 +
    '  Writeln(''form '', Assigned(VForm.Query1.OnCalcFields), Assigned(VForm.Query1QTY.OnValidate), Assigned(VForm.Query1CODE.OnGetText), ' +
    'Assigned(VForm.Query1CODE.OnSetText));'#13#10 +
    '  Writeln(''server '', Assigned(VDm.Query1.OnCalcFields), Assigned(VDm.Query1QTY.OnValidate), Assigned(VDm.Query1CODE.OnGetText), ' +
    'Assigned(VDm.Query1CODE.OnSetText));'#13#10'  VDm.Free;'#13#10'  VForm.Free;'#13#10'end.'#13#10;
  ORM_PAS = 'unit Orm;'#13#10#13#10'interface'#13#10#13#10'uses Data.DB, FireDAC.Comp.Client;'#13#10#13#10'type'#13#10 +
    '  TDEMO_ORDER = class'#13#10'  private'#13#10'    FQTY: Integer;'#13#10'  public'#13#10 +
    '    property QTY: Integer read FQTY write FQTY;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  PROJECT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>%s.dpr</MainSource>' +
    '</PropertyGroup><ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>%s</ItemGroup></Project>';
  VALIDATE_EVENT = 'DEMO_ORDER.QTY.OnValidate';
  DATASET_PARAM = 'DataSet: TDataSet';
  POST_CODE = 'if Query1QTY.AsInteger > 100 then'#13#10'    raise Exception.Create(''EVMARK_POST'');';
  SQL_LINES = '    SQL.Strings = ('#13#10'      ''SELECT ID, QTY, CODE FROM DEMO_ORDER'')'#13#10;
  SQL_FIELD_ROWS = 'SELECT GROUP_CONCAT("TABLE_NAME" || "FIELD_NAME" || COALESCE("ONVALIDATE_BODY", ''''), ''|'') FROM "DL_FIELDS_INFO"';

{ ---- helpers ---- }

function TDLV290Fev29cTest.PathOf(const pName: string): string;
begin
  Result := TPath.Combine(FDir, pName);
end;

function TDLV290Fev29cTest.Text(const pName: string): string;
begin
  Result := TFile.ReadAllText(PathOf(pName), TEncoding.ANSI);
end;

procedure TDLV290Fev29cTest.Put(const pName, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(PathOf(pName)));
  TFile.WriteAllBytes(PathOf(pName), TEncoding.ANSI.GetBytes(pText));
end;

{ Fails when pOld is not there exactly once: a fixture change that does nothing would prove nothing. }
procedure TDLV290Fev29cTest.Change(const pName, pOld, pNew: string);
begin
  Assert.AreEqual<Integer>(1, CountOf(pOld, Text(pName)), 'fixture ' + pName + ': ' + pOld);
  Put(pName, Text(pName).Replace(pOld, pNew));
end;

procedure TDLV290Fev29cTest.ToBinary(const pName: string);
var
  VText, VBinary: TMemoryStream;
begin
  VText := TMemoryStream.Create;
  VBinary := TMemoryStream.Create;
  try
    VText.LoadFromFile(PathOf(pName));  // dl:ok default-encoding-io@5f2b -- REVIEWED 2026-12-25 FEV29-C: a TMemoryStream loads bytes, there is no encoding
    ObjectTextToResource(VText, VBinary);
    VBinary.SaveToFile(PathOf(pName));
  finally
    VBinary.Free;
    VText.Free;
  end;
end;

function TDLV290Fev29cTest.TextOfBinary(const pName: string): string;
var
  VBinary: TMemoryStream;
  VText: TStringStream;
begin
  VBinary := TMemoryStream.Create;
  VText := TStringStream.Create('', TEncoding.ANSI);
  try
    VBinary.LoadFromFile(PathOf(pName));
    ObjectResourceToText(VBinary, VText);
    Result := VText.DataString;
  finally
    VText.Free;
    VBinary.Free;
  end;
end;

function TDLV290Fev29cTest.Engine(const pArgs: TArray<string>): TDLRunResult;
begin
  Result := TDLEngine.Run(pArgs, FDir);
end;

function TDLV290Fev29cTest.Repo(const pArgs: TArray<string>): TDLRunResult;
begin
  Result := Engine(TArray<string>.Create('repo') + pArgs + TArray<string>.Create('--repo', PathOf('demo.dlrepo')));
end;

function TDLV290Fev29cTest.Sync(const pArgs: TArray<string>): TDLRunResult;
begin
  Result := Repo(TArray<string>.Create('sync-events') + pArgs);
end;

function TDLV290Fev29cTest.SyncOk(const pArgs: TArray<string>): string;
var
  VRun: TDLRunResult;
begin
  VRun := Sync(pArgs);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  Result := VRun.StdOut;
end;

{ The sample call: the second form and the server module. }
function TDLV290Fev29cTest.SyncBoth(const pArgs: TArray<string>): string;
begin
  Result := SyncOk(TArray<string>.Create('--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm', '--to-server', 'ServerDm.dfm') + pArgs);
end;

class function TDLV290Fev29cTest.CountOf(const pPart, pText: string): Integer;
begin
  Result := (Length(pText) - Length(pText.Replace(pPart, ''))) div Length(pPart);
end;

procedure TDLV290Fev29cTest.WriteSelection(const pOutput: string; const pIds: array of Integer);
var
  VPlan: TMatch;
  VLines: TArray<string>;
  VId: Integer;
begin
  VPlan := TRegEx.Match(pOutput, '(?m)^# plan \w+');
  Assert.IsTrue(VPlan.Success, pOutput);
  VLines := [VPlan.Value];
  for VId in pIds do
    VLines := VLines + [VId.ToString];
  Put('ids.txt', string.Join(#13#10, VLines));
end;

{ A project of units in the work folder, with an index. }
procedure TDLV290Fev29cTest.MakeProject(const pName: string; const pUnits: array of string);
var
  VUnit: string;
  VUses, VItems: TArray<string>;
  VRun: TDLRunResult;
begin
  VUses := nil;
  VItems := nil;
  for VUnit in pUnits do
  begin
    VUses := VUses + [VUnit + ' in ''' + VUnit + '.pas'''];
    VItems := VItems + ['<DCCReference Include="' + VUnit + '.pas"/>'];
  end;
  Put(pName + '.dpr', 'program ' + pName + ';'#13#10'uses ' + string.Join(', ', VUses) + ';'#13#10'begin'#13#10'end.'#13#10);
  Put(pName + '.dproj', Format(PROJECT, [pName, string.Join('', VItems)]));
  TDirectory.CreateDirectory(PathOf('_D-RAG'));
  VRun := Engine(['index', '--project', PathOf(pName + '.dproj'), '--db', PathOf('_D-RAG\' + pName + '.sqlite'), '--rebuild']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
end;

{ A server unit with one routine whose body starts at line 13. }
procedure TDLV290Fev29cTest.ServerUnit(const pName, pBody: string);
begin
  Put(pName + '.pas', 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'uses Data.DB, FireDAC.Comp.Client, Orm, ServerDm;'#13#10#13#10 +
    'procedure Fill(pQuery: TFDQuery; pOrder: TDEMO_ORDER; pDm: TServerDm);'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Fill(pQuery: TFDQuery; pOrder: TDEMO_ORDER; pDm: TServerDm);'#13#10'begin'#13#10 + pBody + #13#10'end;'#13#10#13#10'end.'#13#10);
end;

procedure TDLV290Fev29cTest.Build(const pCompiler: string);
var
  VRun: TDLProcResult;
  VPlatform: string;
begin
  VPlatform := if pCompiler = 'dcc32.exe' then 'win32' else 'win64';
  VRun := TDLProcess.Run(BIN + pCompiler, ['-Q', '-B', '-NSSystem;Vcl;Data;Winapi;System.Win', '-U' + ExpandFileName(BIN + '..\lib\' + VPlatform + '\release'),
    'Sample.dpr'], FDir);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.StdOut + VRun.StdErr);
end;

procedure TDLV290Fev29cTest.Setup;
var
  VRun: TDLRunResult;
begin
  FDir := TDLWorkDir.New('fev29c');
  Put('ClientForm.dfm', SOURCE_DFM);
  Put('ClientForm.pas', SOURCE_PAS);
  Put('SecondForm.dfm', Format(TARGET_DFM, ['SecondForm']));
  Put('SecondForm.pas', Format(TARGET_PAS, ['SecondForm', 'TForm']));
  Put('ServerDm.dfm', Format(TARGET_DFM, ['ServerDm']));
  Put('ServerDm.pas', Format(TARGET_PAS, ['ServerDm', 'TDataModule']));
  VRun := Repo(['init']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
end;

procedure TDLV290Fev29cTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

{ ---- A: the command ---- }

procedure TDLV290Fev29cTest.A1_OneCommand;
var
  VOut, VDfm, VPas: string;
begin
  VDfm := Text('ClientForm.dfm');
  VPas := Text('ClientForm.pas');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'applied: 9 changes');
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_GETTEXT', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_SETTEXT', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_CALC', Text('SecondForm.pas')));
  Assert.Contains(Text('SecondForm.dfm'), 'OnCalcFields = Query1CalcFields');
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_VALIDATE', Text('ServerDm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_CALC', Text('ServerDm.pas')));
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_GETTEXT', Text('ServerDm.pas')), 'a client event in the server module');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_SETTEXT', Text('ServerDm.pas')), 'a client event in the server module');
  Assert.AreEqual<Integer>(0, CountOf('Text =', Text('ServerDm.dfm')));
  Assert.AreEqual(VDfm, Text('ClientForm.dfm'));
  Assert.AreEqual(VPas, Text('ClientForm.pas'));
  Assert.AreEqual<Integer>(4, Length(TDirectory.GetFiles(FDir, '*.before-write-dfm-*')), 'one backup per changed file');
  Assert.Contains(SyncBoth([]), ' 0 changes, 0 blocked, 0 unchecked');
end;

procedure TDLV290Fev29cTest.A2_DryRun;
var
  VRepo: TBytes;
  VOut, VFile: string;
begin
  VRepo := TFile.ReadAllBytes(PathOf('demo.dlrepo'));
  VOut := SyncBoth([]);
  Assert.Contains(VOut, 'direction repo-to-dfm, 9 changes, 0 blocked, 0 unchecked');
  Assert.Contains(VOut, VALIDATE_EVENT + ' = both (derived: events that calculate or check run on both sides)');
  Assert.Contains(VOut, 'dry run: nothing written');
  Assert.IsTrue(CompareMem(VRepo, TFile.ReadAllBytes(PathOf('demo.dlrepo')), Length(VRepo)), 'the repository');
  for VFile in ['SecondForm', 'ServerDm'] do
    Assert.AreEqual(Format(TARGET_DFM, [VFile]), Text(VFile + '.dfm'));
  Assert.AreEqual<Integer>(0, Length(TDirectory.GetFiles(FDir, '*.before-*')));
end;

procedure TDLV290Fev29cTest.A3_CompilesAndLoads(const pCompiler, pFormat: string);
var
  VRun: TDLProcResult;
  VFile: string;
begin
  Put('Sample.dpr', SAMPLE_DPR);
  if pFormat = 'binary' then
    for VFile in ['ClientForm.dfm', 'SecondForm.dfm', 'ServerDm.dfm'] do
      ToBinary(VFile);
  SyncBoth(['--apply']);
  Build(pCompiler);
  VRun := TDLProcess.Run(PathOf('Sample.exe'), [], FDir);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.StdOut + VRun.StdErr);
  Assert.Contains(VRun.StdOut, 'form TRUETRUETRUETRUE');
  Assert.Contains(VRun.StdOut, 'server TRUETRUEFALSEFALSE');
end;

procedure TDLV290Fev29cTest.A4_ChangedFile(const pFile: string);
var
  VRun: TDLRunResult;
  VOld: string;
begin
  WriteSelection(SyncBoth([]), [1, 2, 3, 4]);
  Put(pFile, Text(pFile) + #13#10);
  VOld := Text('SecondForm.dfm') + Text('SecondForm.pas');
  VRun := Sync(['--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm', '--to-server', 'ServerDm.dfm', '--select', 'ids.txt']);
  Assert.AreEqual<Integer>(1, VRun.ExitCode, VRun.Both);
  Assert.Contains(VRun.StdErr, 'changed since the dry run');
  Assert.AreEqual(VOld, Text('SecondForm.dfm') + Text('SecondForm.pas'));
end;

procedure TDLV290Fev29cTest.A5_Selection;
var
  VRun: TDLRunResult;
  VArgs: TArray<string>;
begin
  VArgs := ['--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm', '--to-server', 'ServerDm.dfm', '--select', 'ids.txt'];
  WriteSelection(SyncBoth([]), [4]);
  VRun := Sync(VArgs);
  Assert.AreEqual<Integer>(2, VRun.ExitCode, VRun.Both);
  Assert.Contains(VRun.StdErr, 'change 4 needs change 1');
  WriteSelection(SyncBoth([]), [1, 4]);
  Assert.Contains(SyncOk(VArgs), 'applied: 2 changes');
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_', Text('ServerDm.pas')));
end;

procedure TDLV290Fev29cTest.A6_NoPlanLine;
var
  VRun: TDLRunResult;
begin
  Put('ids.txt', '1'#13#10);
  VRun := Sync(['--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm', '--select', 'ids.txt']);
  Assert.AreEqual<Integer>(2, VRun.ExitCode, VRun.Both);
  Assert.Contains(VRun.StdErr, '# plan');
end;

{ ---- B: bytes ---- }

{ pNew without the lines pOld does not have, in order; a line pOld has and pNew lost shows as a difference. }
function WithoutNewLines(const pOld, pNew: string): string;
var
  VOld, VLine: string;
  VLines: TArray<string>;
  VAt: Integer;
begin
  Result := '';
  VLines := pOld.Split([#10]);
  VAt := 0;
  for VLine in pNew.Split([#10]) do
  begin
    VOld := if VAt < Length(VLines) then VLines[VAt] else #0;
    if VLine = VOld then
    begin
      Result := Result + (if VAt = 0 then '' else #10) + VLine;
      Inc(VAt);
    end;
  end;
end;

procedure TDLV290Fev29cTest.B1_BinaryForm;
var
  VOld, VAsText: string;
  VBytes: TBytes;
begin
  SyncBoth(['--apply']);
  VAsText := Text('SecondForm.dfm');
  Put('SecondForm.dfm', Format(TARGET_DFM, ['SecondForm']));
  Put('SecondForm.pas', Format(TARGET_PAS, ['SecondForm', 'TForm']));
  ToBinary('SecondForm.dfm');
  VOld := TextOfBinary('SecondForm.dfm');
  Assert.Contains(SyncBoth(['--apply']), 'applied: 4 changes');
  VBytes := TFile.ReadAllBytes(PathOf('SecondForm.dfm'));
  Assert.AreEqual<Byte>(BINARY_MARK, VBytes[0], 'still a binary form');
  Assert.AreEqual(VAsText, TextOfBinary('SecondForm.dfm'));
  Assert.AreEqual(VOld, WithoutNewLines(VOld, TextOfBinary('SecondForm.dfm')));
end;

procedure TDLV290Fev29cTest.B2_OtherBytes;
var
  VOldDfm, VOldPas: string;
begin
  { blanks at a line end, a value of two lines, a #-character and an LF line end }
  Change('SecondForm.dfm', '  object Query1: TFDQuery'#13#10, '  Hint = '#13#10'    ''one'' +'#13#10'    #233''two''   '#13#10'  Tag = 7'#10'  object Query1: TFDQuery'#13#10);
  VOldDfm := Text('SecondForm.dfm');
  VOldPas := Text('SecondForm.pas');
  SyncBoth(['--apply']);
  Assert.AreEqual<Integer>(4, CountOf(' = Query1', Text('SecondForm.dfm')));
  Assert.AreEqual(VOldDfm, WithoutNewLines(VOldDfm, Text('SecondForm.dfm')));
  Assert.AreEqual(VOldPas, WithoutNewLines(VOldPas, Text('SecondForm.pas')));
end;

{ ---- C: what stays ---- }

procedure TDLV290Fev29cTest.C1_HandWritten;
const
  HAND = 'procedure TSecondForm.Query1QTYValidate(Sender: TField);'#13#10'begin'#13#10'  Tag := 1; // mine'#13#10'end;'#13#10;
var
  VOut: string;
begin
  Change('SecondForm.dfm', '      FieldName = ''QTY'''#13#10, '      FieldName = ''QTY'''#13#10'      OnValidate = Query1QTYValidate'#13#10);
  Change('SecondForm.pas', '    Query1DOUBLEQTY: TIntegerField;'#13#10, '    Query1DOUBLEQTY: TIntegerField;'#13#10'    procedure Query1QTYValidate(Sender: TField);'#13#10);
  Change('SecondForm.pas', '{$R *.dfm}'#13#10#13#10, '{$R *.dfm}'#13#10#13#10 + HAND + #13#10);
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'BLOCKED: the handler is written by hand');
  Assert.Contains(VOut, ' 9 changes, 1 blocked, 0 unchecked');
  Assert.Contains(Text('SecondForm.pas'), HAND);
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_GETTEXT', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_VALIDATE', Text('ServerDm.pas')));
end;

procedure TDLV290Fev29cTest.C2_EmptyHandler;
begin
  Change('SecondForm.dfm', '      FieldName = ''QTY'''#13#10, '      FieldName = ''QTY'''#13#10'      OnValidate = Query1QTYValidate'#13#10);
  Change('SecondForm.pas', '    Query1DOUBLEQTY: TIntegerField;'#13#10, '    Query1DOUBLEQTY: TIntegerField;'#13#10'    procedure Query1QTYValidate(Sender: TField);'#13#10);
  Change('SecondForm.pas', '{$R *.dfm}'#13#10#13#10, '{$R *.dfm}'#13#10#13#10'procedure TSecondForm.Query1QTYValidate(Sender: TField);'#13#10'begin'#13#10'end;'#13#10#13#10);
  SyncBoth(['--apply']);
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('procedure TSecondForm.Query1QTYValidate', Text('SecondForm.pas')));
  Assert.Contains(SyncBoth([]), ' 0 changes, 0 blocked, 0 unchecked');
end;

procedure TDLV290Fev29cTest.C3_ChangedCode;
var
  VOut, VDfm, VPas: string;
begin
  SyncBoth(['--apply']);
  VDfm := Text('SecondForm.dfm');
  VPas := Text('SecondForm.pas');
  Change('ClientForm.pas', 'AsInteger < 0 then', 'AsInteger < 10 then');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, ' 3 changes, 0 blocked, 0 unchecked');
  Assert.AreEqual(VDfm, Text('SecondForm.dfm'));
  Assert.AreEqual(TRegEx.Replace(VPas.Replace('AsInteger < 0 then', 'AsInteger < 10 then'), 'QTY.OnValidate hash=\w+', ''),
    TRegEx.Replace(Text('SecondForm.pas'), 'QTY.OnValidate hash=\w+', ''));
  Assert.Contains(Text('ServerDm.pas'), 'AsInteger < 10 then');
  Assert.Contains(SyncBoth([]), ' 0 changes, 0 blocked, 0 unchecked');
end;

procedure TDLV290Fev29cTest.C4_EditedRegion;
var
  VOut, VPas: string;
begin
  SyncBoth(['--apply']);
  Change('SecondForm.pas', 'EVMARK_VALIDATE', 'my own text');
  Change('ClientForm.pas', 'AsInteger < 0 then', 'AsInteger < 10 then');
  VPas := Text('SecondForm.pas');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, ' 3 changes, 1 blocked, 0 unchecked');
  Assert.AreEqual(VPas, Text('SecondForm.pas'));
  Assert.Contains(Text('ServerDm.pas'), 'AsInteger < 10 then');
end;

procedure TDLV290Fev29cTest.C5_InheritedDataset;
var
  VOut: string;
begin
  Change('SecondForm.dfm', '  object Query1: TFDQuery', '  inherited Query1: TFDQuery');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'BLOCKED: the dataset is inherited');
  Assert.AreEqual<Integer>(0, CountOf('OnCalcFields', Text('SecondForm.dfm')));
  Assert.Contains(Text('ServerDm.dfm'), 'OnCalcFields');
end;

procedure TDLV290Fev29cTest.C6_AssignedInCode;
var
  VOut: string;
begin
  Change('SecondForm.pas', '{$R *.dfm}'#13#10#13#10, '{$R *.dfm}'#13#10#13#10'procedure Wire(pForm: TSecondForm; pEvent: TFieldNotifyEvent);'#13#10'begin'#13#10 +
    '  pForm.Query1QTY.OnValidate := pEvent;'#13#10'  // pForm.Query1CODE.OnGetText := nil;'#13#10'end;'#13#10#13#10);
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'BLOCKED: the unit assigns Query1QTY.OnValidate in code');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_GETTEXT', Text('SecondForm.pas')), 'an assignment in a comment is none');
end;

procedure TDLV290Fev29cTest.C7_NoPersistentFields;
begin
  Put('SecondForm.dfm', 'object SecondForm: TSecondForm'#13#10'  object Query1: TFDQuery'#13#10'    SQL.Strings = ('#13#10 +
    '      ''SELECT ID, QTY, CODE FROM DEMO_ORDER'')'#13#10'  end'#13#10'end'#13#10);
  Assert.Contains(SyncBoth(['--apply']), 'BLOCKED: the dataset has no persistent fields');
  Assert.Contains(Text('ServerDm.pas'), 'EVMARK_VALIDATE');
end;

procedure TDLV290Fev29cTest.C8_DamagedTarget;
var
  VOut: string;
begin
  Put('SecondForm.dfm', 'object SecondForm: TSecondForm'#13#10'  object Query1');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'BLOCKED: ');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_', Text('SecondForm.pas')));
  Assert.Contains(Text('ServerDm.pas'), 'EVMARK_VALIDATE');
end;

procedure TDLV290Fev29cTest.C9_AnsiUnit;
var
  VOld, VOut: string;
begin
  Change('SecondForm.pas', '{$R *.dfm}'#13#10#13#10, '{$R *.dfm}'#13#10#13#10'// caf'#233#13#10#13#10);
  VOld := Text('SecondForm.pas');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'the handlers it has are not compared');
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')));
  Assert.AreEqual(VOld, WithoutNewLines(VOld, Text('SecondForm.pas')));
end;

procedure TDLV290Fev29cTest.C10_EventNotInSource;
var
  VOut: string;
begin
  SyncBoth(['--apply']); // the repository has every event now
  Put('SecondForm.dfm', Format(TARGET_DFM, ['SecondForm']));
  Put('SecondForm.pas', Format(TARGET_PAS, ['SecondForm', 'TForm']));
  Change('ClientForm.dfm', '      OnGetText = Query1CODEGetText'#13#10, '');
  VOut := SyncBoth(['--apply']);
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_GETTEXT', Text('SecondForm.pas')), VOut);
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_SETTEXT', Text('SecondForm.pas')), VOut);
end;

procedure TDLV290Fev29cTest.C11_DatasetWithoutTable;
const
  SQL_PART = '    SQL.Strings = ('#13#10'      ''SELECT ID, QTY, CODE FROM DEMO_ORDER'')'#13#10;
var
  VOut: string;
begin
  Assert.AreEqual<Integer>(0, CountOf('without a table', SyncBoth([])), 'a dataset on a table');
  Change('ClientForm.dfm', SQL_PART, '');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'warning: 4 events are of datasets without a table');
  Assert.Contains(VOut, '@ClientForm.Query1');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_', Text('SecondForm.pas') + Text('ServerDm.pas')));
end;

{ ---- D: sides ---- }

procedure TDLV290Fev29cTest.D1_DisplayEventOnServer;
begin
  SyncBoth(['--apply']);
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_GETTEXT', Text('ServerDm.pas')));
  Assert.AreEqual<Integer>(0, Repo(['event-side', '--set', 'DEMO_ORDER.CODE.OnGetText=both']).ExitCode);
  Assert.Contains(SyncBoth(['--apply']), 'DEMO_ORDER.CODE.OnGetText = both (set');
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_GETTEXT', Text('ServerDm.pas')));
end;

procedure TDLV290Fev29cTest.D2_OneSide(const pSide, pWith, pWithout: string);
begin
  SyncOk(['--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm', '--apply']);
  Put('SecondForm.dfm', Format(TARGET_DFM, ['SecondForm']));
  Put('SecondForm.pas', Format(TARGET_PAS, ['SecondForm', 'TForm']));
  Assert.AreEqual<Integer>(0, Repo(['event-side', '--set', VALIDATE_EVENT + '=' + pSide]).ExitCode);
  SyncBoth(['--apply']);
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_VALIDATE', Text(pWith)), pWith);
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_VALIDATE', Text(pWithout)), pWithout);
end;

procedure TDLV290Fev29cTest.D3_SideChangedLater;
var
  VOut, VPas: string;
begin
  SyncBoth(['--apply']);
  VPas := Text('ServerDm.pas');
  Assert.AreEqual<Integer>(0, Repo(['event-side', '--set', VALIDATE_EVENT + '=client']).ExitCode);
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'ServerDm.dfm Query1QTY.OnValidate: this event does not belong here');
  Assert.AreEqual(VPas, Text('ServerDm.pas'));
end;

procedure TDLV290Fev29cTest.D4_ServerProjectKnowsTheSide;
var
  VOut: string;
begin
  Put('Orm.pas', ORM_PAS);
  MakeProject('Server', ['Orm', 'ServerDm']);
  VOut := SyncOk(['--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm;ServerDm.dfm', '--server-project', 'Server.dproj', '--apply']);
  Assert.Contains(VOut, 'target server ServerDm.dfm');
  Assert.Contains(VOut, 'target client SecondForm.dfm');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_GETTEXT', Text('ServerDm.pas')));
end;

procedure TDLV290Fev29cTest.D5_TargetsFile;
var
  VOut: string;
  VRun: TDLRunResult;
begin
  Put('lists\targets.txt', '# the forms of the order table'#13#10'client ..\SecondForm.dfm'#13#10#13#10'server ..\ServerDm.dfm'#13#10);
  VOut := SyncOk(['--from', 'ClientForm.dfm', '--targets', 'lists\targets.txt', '--apply']);
  Assert.Contains(VOut, 'applied: 9 changes');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_GETTEXT', Text('ServerDm.pas')));
  Put('lists\targets.txt', 'somewhere ..\SecondForm.dfm'#13#10);
  VRun := Sync(['--from', 'ClientForm.dfm', '--targets', 'lists\targets.txt']);
  Assert.AreEqual<Integer>(2, VRun.ExitCode, VRun.Both);
end;

{ ---- E: user interface behind the form ---- }

procedure TDLV290Fev29cTest.E1_ComponentByName;
const
  WARNING = 'warning: the code uses the component edtQty (TEdit) of ClientForm';
var
  VOut: string;
begin
  Change('ClientForm.pas', VALIDATE_CODE, VALIDATE_CODE + #13#10'  edtQty.Text := ''EVMARK_EDIT'';');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, VALIDATE_EVENT + ' = both (derived: events that calculate or check run on both sides); ' + WARNING);
  Assert.Contains(VOut, 'it does not compile there: the target does not declare edtQty');
  Assert.Contains(VOut, ' 9 changes, 0 blocked, 2 unchecked');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_EDIT', Text('ServerDm.pas') + Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_CALC', Text('ServerDm.pas')));
  Assert.Contains(Repo(['event-side', '--list', '--dfm', 'ClientForm.dfm']).StdOut, WARNING);
  Assert.AreEqual<Integer>(0, CountOf('warning', Repo(['event-side', '--list']).StdOut), 'without the form nobody knows');
end;

procedure TDLV290Fev29cTest.E2_OwnDialogRoutine(const pRoutine, pUse: string);
var
  VOut: string;
begin
  Change('ClientForm.pas', 'procedure AskUser; begin MessageBeep(0); end;', pRoutine);
  Change('ClientForm.pas', VALIDATE_CODE, VALIDATE_CODE + #13#10'  AskUser;');
  VOut := SyncBoth([]);
  Assert.Contains(VOut, 'warning: the code uses ' + pUse);
  Assert.Contains(VOut, 'the target does not declare AskUser');
end;

procedure TDLV290Fev29cTest.E3_NoWarning(const pCode: string);
var
  VOut: string;
begin
  Change('ClientForm.pas', VALIDATE_CODE, pCode);
  SyncOk(['--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm', '--apply']);
  VOut := Repo(['event-side', '--list', '--dfm', 'ClientForm.dfm']).StdOut;
  Assert.Contains(VOut, VALIDATE_EVENT);
  Assert.AreEqual<Integer>(0, CountOf('warning', VOut), VOut);
end;

procedure TDLV290Fev29cTest.E4_RoutineOfAnotherUnit;
const
  ASK = 'unit Ask;'#13#10'interface'#13#10'procedure AskOrder;'#13#10'implementation'#13#10'uses Vcl.Dialogs;'#13#10'procedure AskOrder;'#13#10 +
    'begin'#13#10'  ShowMessage(''?'');'#13#10'end;'#13#10'end.'#13#10;
  ARGS: array [0..3] of string = ('--from', 'ClientForm.dfm', '--to-server', 'ServerDm.dfm');
  WARNING = 'warning: the code uses AskOrder, which uses ShowMessage';
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := nil;
  for VArg in ARGS do
    VArgs := VArgs + [VArg];
  Put('Ask.pas', ASK);
  Change('ClientForm.pas', VALIDATE_CODE, VALIDATE_CODE + #13#10'  AskOrder;');
  Put('Client.dproj', Format(PROJECT, ['Client', '']));
  Assert.Contains(SyncOk(VArgs + ['--project', 'Client.dproj']), 'warning: Client.dproj has no index');
  MakeProject('Client', ['Ask', 'ClientForm']);
  Assert.AreEqual<Integer>(0, CountOf(WARNING, SyncOk(VArgs + ['--project', 'Client.dproj'])), 'the form does not use the unit');
  Change('ClientForm.pas', 'Winapi.Windows;', 'Winapi.Windows, Ask;');
  Assert.Contains(SyncOk(VArgs + ['--project', 'Client.dproj']), WARNING);
  Assert.Contains(SyncOk(VArgs + ['--project', 'Client.dproj']), 'the target does not declare AskOrder');
  Change('ServerDm.pas', 'Winapi.Windows;', 'Winapi.Windows, Ask;');
  Assert.AreEqual<Integer>(0, CountOf('does not declare', SyncOk(VArgs + ['--project', 'Client.dproj'])), 'the target uses the unit');
  Assert.AreEqual<Integer>(0, CountOf(WARNING, SyncOk(VArgs)), 'without an index only the unit of the form is known');
end;

{ ---- F: the server sets a field past the event ---- }

procedure TDLV290Fev29cTest.F1_ServerWrites;
var
  VOut: string;
begin
  Put('Orm.pas', ORM_PAS);
  ServerUnit('Filler', '  pQuery.FieldByName(''QTY'').AsInteger := 5;'#13#10'  pDm.Query1QTY.AsInteger := 6;'#13#10 +
    '  pDm.Query1.FieldByName(''QTY'').AsInteger := 7;'#13#10'  pOrder.QTY := 8;'#13#10'  pDm.Query1CODE.AsString := ''A'';'#13#10 +
    '  if pDm.Query1QTY.AsInteger = pOrder.QTY then Exit;');
  MakeProject('Server', ['Orm', 'ServerDm', 'Filler']);
  SyncBoth(['--apply']);
  Assert.AreEqual<Integer>(0, Repo(['event-side', '--set', VALIDATE_EVENT + '=client']).ExitCode);
  VOut := SyncBoth(['--server-project', 'Server.dproj']);
  Assert.Contains(VOut, 'rule does not run: Filler.pas:13: pQuery.FieldByName(''QTY'') sets DEMO_ORDER.QTY, OnValidate runs in the client only (the table of the dataset is not known');
  Assert.Contains(VOut, 'rule does not run: Filler.pas:14: pDm.Query1QTY sets DEMO_ORDER.QTY, OnValidate runs in the client only'#13#10);
  Assert.Contains(VOut, 'rule does not run: Filler.pas:15: pDm.Query1.FieldByName(''QTY'') sets DEMO_ORDER.QTY, OnValidate runs in the client only'#13#10);
  Assert.Contains(VOut, 'rule does not run: Filler.pas:16: TDEMO_ORDER.QTY sets DEMO_ORDER.QTY, OnValidate runs in the client only'#13#10);
  Assert.AreEqual<Integer>(4, CountOf('rule does not run', VOut), VOut);
end;

procedure TDLV290Fev29cTest.F2_BothSides;
begin
  Put('Orm.pas', ORM_PAS);
  ServerUnit('Filler', '  pQuery.FieldByName(''QTY'').AsInteger := 5;');
  MakeProject('Server', ['Orm', 'ServerDm', 'Filler']);
  Assert.AreEqual<Integer>(0, CountOf('rule does not run', SyncBoth(['--server-project', 'Server.dproj'])));
end;

procedure TDLV290Fev29cTest.F3_OtherTable;
var
  VOut: string;
begin
  Put('Orm.pas', ORM_PAS);
  Change('ServerDm.dfm', 'FROM DEMO_ORDER', 'FROM DEMO_STOCK');
  ServerUnit('Filler', '  pDm.Query1.FieldByName(''QTY'').AsInteger := 5;'#13#10'  pDm.Query1QTY.AsInteger := 6;'#13#10'  pOrder.QTY := 7;');
  MakeProject('Server', ['Orm', 'ServerDm', 'Filler']);
  SyncBoth(['--apply']);
  Assert.AreEqual<Integer>(0, Repo(['event-side', '--set', VALIDATE_EVENT + '=client']).ExitCode);
  VOut := SyncBoth(['--server-project', 'Server.dproj']);
  Assert.AreEqual<Integer>(1, CountOf('rule does not run', VOut), VOut);
  Assert.Contains(VOut, 'Filler.pas:15');
end;

procedure TDLV290Fev29cTest.F4_ClientUnit;
begin
  Put('Orm.pas', ORM_PAS);
  ServerUnit('Filler', '  pQuery.FieldByName(''QTY'').AsInteger := 5;');
  MakeProject('Server', ['Orm', 'ServerDm']);
  MakeProject('Client', ['Orm', 'ServerDm', 'Filler']);
  SyncBoth(['--apply']);
  Assert.AreEqual<Integer>(0, Repo(['event-side', '--set', VALIDATE_EVENT + '=client']).ExitCode);
  Assert.AreEqual<Integer>(0, CountOf('rule does not run', SyncBoth(['--server-project', 'Server.dproj'])));
  Assert.AreEqual<Integer>(1, CountOf('rule does not run', SyncBoth(['--server-project', 'Client.dproj'])), 'the same unit in the project that is asked');
end;

procedure TDLV290Fev29cTest.F5_NoIndex;
begin
  Put('Server.dproj', Format(PROJECT, ['Server', '']));
  Put('Server.dpr', 'program Server;'#13#10'begin'#13#10'end.'#13#10);
  Assert.Contains(SyncBoth(['--server-project', 'Server.dproj']), 'warning: the server code was not checked');
end;

{ ---- G: usage and JSON ---- }

procedure TDLV290Fev29cTest.G1_Usage(const pLine: string);
var
  VRun: TDLRunResult;
begin
  VRun := Sync(pLine.Split(['|'])[0].Split([' ']));
  Assert.AreEqual<Integer>(2, VRun.ExitCode, VRun.Both);
  Assert.Contains(VRun.StdErr, pLine.Split(['|'])[1]);
end;

procedure TDLV290Fev29cTest.G2_Json;
var
  VRoot: TJSONObject;
begin
  VRoot := TJSONObject.ParseJSONValue(SyncBoth(['--apply', '--json'])) as TJSONObject;
  Assert.IsNotNull(VRoot);
  try
    Assert.AreEqual('server', VRoot.GetValue<string>('targets[1].side'));
    Assert.AreEqual<Integer>(9, VRoot.GetValue<Integer>('applied'));
    Assert.AreEqual<Integer>(9, VRoot.GetValue<TJSONArray>('rows').Count);
    Assert.AreEqual('both', VRoot.GetValue<string>('rows[3].events[0].side'));
    Assert.AreEqual<Integer>(1, VRoot.GetValue<Integer>('rows[3].needs[0]'));
    Assert.AreEqual<Integer>(9, VRoot.GetValue<Integer>('changeSet.count'));
    Assert.AreEqual<Integer>(0, VRoot.GetValue<TJSONArray>('errors').Count);
  finally
    VRoot.Free;
  end;
end;

{ ---- W: write-dfm ---- }

procedure TDLV290Fev29cTest.W1_WriteDfmOffersCalc;
var
  VRun: TDLRunResult;
  VMatch: TMatch;
begin
  VRun := Repo(['read-dfm', '--dfm', 'ClientForm.dfm', '--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  VRun := Repo(['write-dfm', '--dfm', 'ServerDm.dfm', '--direction', 'repo-to-dfm']);
  VMatch := TRegEx.Match(VRun.StdOut, '\[(\d+)\] insert ServerDm.dfm Query1 OnCalcFields:  -> Query1CalcFields\r\n  \(unchecked\)');
  Assert.IsTrue(VMatch.Success, VRun.Both);
  WriteSelection(VRun.StdOut, [VMatch.Groups[1].Value.ToInteger]);
  VRun := Repo(['write-dfm', '--dfm', 'ServerDm.dfm', '--direction', 'repo-to-dfm', '--select', 'ids.txt']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_', Text('ServerDm.pas')));
  Assert.Contains(Text('ServerDm.dfm'), 'OnCalcFields = Query1CalcFields');
  VRun := Repo(['write-dfm', '--dfm', 'ServerDm.dfm', '--direction', 'repo-to-dfm']);
  Assert.AreEqual<Integer>(0, CountOf('OnCalcFields', VRun.StdOut), 'a dataset that has one gets no offer');
end;

procedure TDLV290Fev29cTest.W2_WriteDfmRefusesBinary;
var
  VRun: TDLRunResult;
begin
  ToBinary('ServerDm.dfm');
  VRun := Repo(['write-dfm', '--dfm', 'ServerDm.dfm', '--direction', 'repo-to-dfm']);
  Assert.AreEqual<Integer>(1, VRun.ExitCode, VRun.Both);
  Assert.Contains(VRun.StdErr, 'binary');
end;

{ ---- H: events of the dataset itself ---- }

{ An event of a dataset of a form: the assignment, the declaration and the handler. }
procedure TDLV290Fev29cTest.AddEvent(const pForm, pDataset, pEvent, pParams, pCode: string);
var
  VHead, VName, VObject: string;
begin
  VName := pDataset + (if pEvent.StartsWith('On') then pEvent.Substring(2) else pEvent);
  VHead := VName + '(' + pParams + ');'#13#10;
  VObject := '  object ' + pDataset + ': TFDQuery'#13#10;
  Change(pForm + '.dfm', VObject, VObject + '    ' + pEvent + ' = ' + VName + #13#10);
  Change(pForm + '.pas', '  end;'#13#10#13#10'implementation', '    procedure ' + VHead + '  end;'#13#10#13#10'implementation');
  Change(pForm + '.pas', #13#10'end.'#13#10, #13#10'procedure T' + pForm + '.' + VHead + 'begin'#13#10'  ' + pCode + #13#10'end;'#13#10#13#10'end.'#13#10);
end;

procedure TDLV290Fev29cTest.AddThreeEvents;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  AddEvent('ClientForm', 'Query1', 'OnNewRecord', DATASET_PARAM, 'Query1CODE.AsString := ''EVMARK_NEW'';');
  AddEvent('ClientForm', 'Query1', 'OnFilterRecord', DATASET_PARAM + '; var Accept: Boolean', 'Accept := Query1QTY.AsInteger > 0; // EVMARK_FILTER');
end;

{ Applies every row of a plan that is not blocked. }
function TDLV290Fev29cTest.ApplyAll(const pArgs: TArray<string>): string;
var
  VMatch: TMatch;
  VLines: TArray<string>;
  VOut: string;
begin
  VOut := SyncOk(pArgs);
  VLines := [TRegEx.Match(VOut, '(?m)^# plan \w+').Value];
  for VMatch in TRegEx.Matches(VOut, '(?m)^\[(\d+)\] .*\r\n(?!.*BLOCKED)') do
    VLines := VLines + [VMatch.Groups[1].Value];
  Put('ids.txt', string.Join(#13#10, VLines));
  Result := SyncOk(pArgs + ['--select', 'ids.txt']);
end;

function TDLV290Fev29cTest.BothArgs: TArray<string>;
begin
  Result := ['--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm', '--to-server', 'ServerDm.dfm'];
end;

function TDLV290Fev29cTest.Scalar(const pRepo, pSql: string): string;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(PathOf(pRepo), True);
  try
    Result := string(VConn.ExecSQLScalar(pSql));
  finally
    VConn.Free;
  end;
end;

procedure TDLV290Fev29cTest.ReadForm;
var
  VRun: TDLRunResult;
begin
  VRun := Repo(['read-dfm', '--dfm', 'ClientForm.dfm', '--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
end;

procedure TDLV290Fev29cTest.H1_ReadAndReport;
var
  VOut: string;
  VRow: TJSONValue;
  VRoot: TJSONValue;
begin
  AddThreeEvents;
  ReadForm;
  Assert.AreEqual('if {{QTY}} > 100 then'#13#10'  raise Exception.Create(''EVMARK_POST'');',
    Scalar('demo.dlrepo', 'SELECT "EVENT_CODE" FROM "DL_DATASET_EVENTS" WHERE "OWNER_NAME" = ''DEMO_ORDER'' AND "EVENT_NAME" = ''BeforePost''')
      .Replace('{{QTY}}.AsInteger', '{{QTY}}'));
  VOut := Repo(['event-side', '--list']).StdOut;
  Assert.Contains(VOut, 'DEMO_ORDER.BeforePost = both (derived: dataset events run on both sides); fields: QTY'#13#10);
  Assert.Contains(VOut, 'DEMO_ORDER.OnNewRecord = both (derived: dataset events run on both sides); fields: CODE'#13#10);
  Assert.Contains(VOut, 'DEMO_ORDER.OnFilterRecord = ');
  VOut := Repo(['describe', '--table', 'DEMO_ORDER']).StdOut;
  Assert.Contains(VOut, 'EVENT BeforePost side=both');
  Assert.Contains(VOut, 'fields="QTY"');
  VRoot := TJSONObject.ParseJSONValue(Repo(['event-side', '--list', '--json']).StdOut);
  try
    Assert.IsNotNull(VRoot);
    VOut := '';
    for VRow in VRoot.GetValue<TJSONArray>('events') do
      if VRow.GetValue<string>('event') = 'BeforePost' then
        VOut := VRow.GetValue<string>('scope') + '|' + VRow.GetValue<string>('table') + '|' + VRow.GetValue<string>('field') + '|' +
          VRow.GetValue<string>('fields');
    Assert.AreEqual('Dataset|DEMO_ORDER||QTY', VOut);
  finally
    VRoot.Free;
  end;
  Assert.Contains(Repo(['read-dfm', '--dfm', 'ClientForm.dfm', '--direction', 'dfm-to-repo']).StdOut, ' 0 changes');
end;

procedure TDLV290Fev29cTest.H2_OfferedUnchecked;
var
  VOut: string;
begin
  AddThreeEvents;
  VOut := SyncBoth([]);
  Assert.Contains(VOut, ' 18 changes, 0 blocked, 6 unchecked');
  Assert.Contains(SyncBoth(['--apply']), 'applied: 12 changes');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_POST', Text('SecondForm.pas') + Text('ServerDm.pas')));
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_NEW', Text('SecondForm.pas') + Text('ServerDm.pas')));
  Assert.Contains(SyncBoth([]), ' 6 changes, 0 blocked, 6 unchecked');
end;

{ ---- R: the repository is the source ---- }

const
  NO_CHANGE = ' 0 changes, 0 blocked, 0 unchecked';

function TDLV290Fev29cTest.FromRepository(const pArgs: TArray<string>): string;
begin
  Result := SyncOk(TArray<string>.Create('--from-repository', '--to', 'SecondForm.dfm') + pArgs);
end;

procedure TDLV290Fev29cTest.R1_SecondRunChangesNothing(const pCompiler, pFormat: string);
var
  VRun: TDLProcResult;
  VDfm, VPas: TBytes;
begin
  ReadForm;
  if pFormat = 'binary' then
    ToBinary('SecondForm.dfm');
  Assert.Contains(FromRepository([]), ' 4 changes, 0 blocked, 0 unchecked');
  Assert.Contains(FromRepository(['--apply']), 'applied: 4 changes');
  VDfm := TFile.ReadAllBytes(PathOf('SecondForm.dfm'));
  VPas := TFile.ReadAllBytes(PathOf('SecondForm.pas'));
  Assert.Contains(FromRepository([]), NO_CHANGE);
  Assert.Contains(FromRepository(['--apply']), 'applied: 0 changes');
  Assert.AreEqual<TArray<Byte>>(VDfm, TFile.ReadAllBytes(PathOf('SecondForm.dfm')), 'the form');
  Assert.AreEqual<TArray<Byte>>(VPas, TFile.ReadAllBytes(PathOf('SecondForm.pas')), 'the unit');
  Assert.AreEqual<Integer>(2, Length(TDirectory.GetFiles(FDir, '*.before-write-dfm-*')), 'the second run makes no backup');
  Put('Sample.dpr', SAMPLE_DPR);
  Build(pCompiler);
  VRun := TDLProcess.Run(PathOf('Sample.exe'), [], FDir);
  Assert.Contains(VRun.StdOut, 'form TRUETRUETRUETRUE');
  Assert.Contains(VRun.StdOut, 'server FALSEFALSEFALSEFALSE', 'control: a module nobody wrote to has no handler');
end;

procedure TDLV290Fev29cTest.R2_ChangedInRepository;
var
  VConn: TFDConnection;
  VOut: string;
begin
  ReadForm;
  FromRepository(['--apply']);
  VConn := OpenRepository(PathOf('demo.dlrepo'), False);
  try
    VConn.ExecSQL('UPDATE "DL_FIELDS_INFO" SET "ONVALIDATE_BODY" = REPLACE("ONVALIDATE_BODY", ''EVMARK_VALIDATE'', ''EVMARK_SECOND'')');
  finally
    VConn.Free;
  end;
  VOut := FromRepository(['--apply']);
  Assert.Contains(VOut, ' 1 changes, 0 blocked, 0 unchecked');
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_SECOND', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')));
  Assert.Contains(FromRepository([]), NO_CHANGE);
end;

procedure TDLV290Fev29cTest.R3_HandWritten;
const
  HAND = 'procedure TSecondForm.Query1QTYValidate(Sender: TField);'#13#10'begin'#13#10'  Tag := 1; // mine'#13#10'end;'#13#10;
begin
  ReadForm;
  Change('SecondForm.dfm', '      FieldName = ''QTY'''#13#10, '      FieldName = ''QTY'''#13#10'      OnValidate = Query1QTYValidate'#13#10);
  Change('SecondForm.pas', '  end;'#13#10#13#10'implementation', '    procedure Query1QTYValidate(Sender: TField);'#13#10'  end;'#13#10#13#10'implementation');
  Change('SecondForm.pas', #13#10'end.'#13#10, #13#10 + HAND + #13#10'end.'#13#10);
  Assert.Contains(FromRepository(['--apply']), 'BLOCKED');
  Assert.Contains(Text('SecondForm.pas'), '// mine');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_GETTEXT', Text('SecondForm.pas')), 'the others are written');
end;

procedure TDLV290Fev29cTest.R4_Undo;
const
  UNDO: array[0..2] of string = ('--undo', '--to', 'SecondForm.dfm');
var
  VDfm, VPas: string;
  VRun: TDLRunResult;
begin
  VDfm := Text('SecondForm.dfm');
  VPas := Text('SecondForm.pas');
  ReadForm;
  Assert.AreEqual<Integer>(EXIT_USAGE_2, Sync([UNDO[0], UNDO[1], UNDO[2]]).ExitCode, 'no run yet');
  FromRepository(['--apply']);
  Assert.AreNotEqual(VPas, Text('SecondForm.pas'), 'control');
  Assert.Contains(SyncOk([UNDO[0], UNDO[1], UNDO[2], '--dry-run']), 'nothing written');
  Assert.AreNotEqual(VPas, Text('SecondForm.pas'), 'a dry run');
  Assert.Contains(SyncOk([UNDO[0], UNDO[1], UNDO[2]]), 'restored: ');
  Assert.AreEqual(VDfm, Text('SecondForm.dfm'));
  Assert.AreEqual(VPas, Text('SecondForm.pas'));
  Assert.AreEqual<Integer>(EXIT_USAGE_2, Sync([UNDO[0], UNDO[1], UNDO[2]]).ExitCode, 'taken back already');
  FromRepository(['--apply']);
  Put('SecondForm.pas', Text('SecondForm.pas') + '// later'#13#10);
  VRun := Sync([UNDO[0], UNDO[1], UNDO[2]]);
  Assert.AreEqual<Integer>(EXIT_USAGE_2, VRun.ExitCode, VRun.Both);
  Assert.Contains(Text('SecondForm.pas'), '// later', 'work done since stays');
end;

procedure TDLV290Fev29cTest.R5_NameOfAnotherForm;
var
  VOut: string;
begin
  Change('ClientForm.pas', VALIDATE_CODE, VALIDATE_CODE + #13#10'  edtQty.Text := UpperCase('''');');
  ReadForm;
  Put('Other.pas', 'unit Other;'#13#10'interface'#13#10'type'#13#10'  TOther = class'#13#10'    function UpperCase: string;'#13#10'  end;'#13#10'implementation'#13#10 +
    'function TOther.UpperCase: string;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
  MakeProject('Client', ['ClientForm', 'SecondForm', 'Other']);
  Assert.Contains(FromRepository([]), 'the names in the stored code are not checked');
  VOut := FromRepository(['--project', 'Client.dproj', '--apply']);
  Assert.Contains(VOut, 'the target does not declare edtQty');
  Assert.DoesNotContain(VOut, 'edtQty, UpperCase', 'a method of a class that is no form');
  Assert.DoesNotContain(VOut, 'declare UpperCase');
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_SETTEXT', Text('SecondForm.pas')), 'UpperCase is no name of the project');
  Change('SecondForm.dfm', '  object Query1: TFDQuery'#13#10, EDIT_QTY + '  object Query1: TFDQuery'#13#10);
  Change('SecondForm.pas', '    Query1: TFDQuery;', '    edtQty: TEdit;'#13#10'    Query1: TFDQuery;');
  FromRepository(['--project', 'Client.dproj', '--apply']);
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_VALIDATE', Text('SecondForm.pas')), 'the form has the control now');
end;

procedure TDLV290Fev29cTest.R6_OneDataset;
var
  VRun: TDLRunResult;
begin
  ReadForm;
  Assert.Contains(FromRepository(['--dataset', 'Query1']), ' 4 changes, 0 blocked');
  Change('SecondForm.dfm', '  object Query1: TFDQuery'#13#10, '  object Query2: TFDQuery'#13#10'  end'#13#10'  object Query1: TFDQuery'#13#10);
  Assert.Contains(FromRepository(['--dataset', 'Query2']), NO_CHANGE);
  VRun := Sync(['--from-repository', '--to', 'SecondForm.dfm', '--dataset', 'Query9']);
  Assert.AreEqual<Integer>(EXIT_USAGE_2, VRun.ExitCode, VRun.Both);
  Assert.Contains(VRun.Both, 'has no dataset Query9');
end;

procedure TDLV290Fev29cTest.R7_UsageAndSide;
begin
  ReadForm;
  Assert.AreEqual<Integer>(EXIT_USAGE_2, Sync(['--from-repository', '--from', 'ClientForm.dfm', '--to', 'SecondForm.dfm']).ExitCode);
  Assert.AreEqual<Integer>(EXIT_USAGE_2, Sync(['--to', 'SecondForm.dfm']).ExitCode);
  Assert.AreEqual<Integer>(0, Repo(['event-side', '--set', VALIDATE_EVENT + '=server']).ExitCode);
  Assert.Contains(FromRepository([]), 'does not get the events of the other side: ' + VALIDATE_EVENT);
  Assert.Contains(FromRepository([]), ' 3 changes, 0 blocked');
  Assert.DoesNotContain(FromRepository([]), 'repository: 0 events', 'the head counts the events of the repository');
end;

procedure TDLV290Fev29cTest.H3_CompilesAndLoads(const pCompiler, pFormat: string);
const
  CHECK = '  Writeln(''dataset '', Assigned(VForm.Query1.BeforePost), Assigned(VForm.Query1.OnNewRecord), Assigned(VForm.Query1.OnFilterRecord), ' +
    'Assigned(VDm.Query1.BeforePost), Assigned(VDm.Query1.OnNewRecord), Assigned(VDm.Query1.OnFilterRecord));'#13#10;
var
  VRun: TDLProcResult;
  VFile: string;
begin
  AddThreeEvents;
  Put('Sample.dpr', SAMPLE_DPR.Replace('  VDm.Free;', CHECK + '  VDm.Free;'));
  if pFormat = 'binary' then
    for VFile in ['ClientForm.dfm', 'SecondForm.dfm', 'ServerDm.dfm'] do
      ToBinary(VFile);
  Assert.Contains(ApplyAll(BothArgs), 'applied: 18 changes');
  for VFile in ['SecondForm.pas', 'ServerDm.pas'] do
  begin
    Assert.AreEqual<Integer>(1, CountOf('EVMARK_POST', Text(VFile)), VFile);
    Assert.AreEqual<Integer>(1, CountOf('EVMARK_NEW', Text(VFile)), VFile);
    Assert.AreEqual<Integer>(1, CountOf('EVMARK_FILTER', Text(VFile)), VFile);
  end;
  Build(pCompiler);
  VRun := TDLProcess.Run(PathOf('Sample.exe'), [], FDir);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.StdOut + VRun.StdErr);
  Assert.Contains(VRun.StdOut, 'dataset TRUETRUETRUETRUETRUETRUE');
  Assert.Contains(SyncBoth([]), ' 0 changes, 0 blocked, 0 unchecked');
end;

procedure TDLV290Fev29cTest.H4_HandWritten;
const
  HAND = 'procedure TSecondForm.Query1BeforePost(DataSet: TDataSet);'#13#10'begin'#13#10'  Tag := 1; // mine'#13#10'end;'#13#10;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  AddEvent('SecondForm', 'Query1', 'BeforePost', DATASET_PARAM, 'Tag := 1; // mine');
  Assert.Contains(SyncBoth([]), 'BLOCKED: the handler is written by hand');
  ApplyAll(BothArgs);
  Assert.Contains(Text('SecondForm.pas'), HAND);
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_POST', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_POST', Text('ServerDm.pas')));
end;

procedure TDLV290Fev29cTest.H5_ChangedCode;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  ApplyAll(BothArgs);
  Change('ClientForm.pas', 'AsInteger > 100', 'AsInteger > 200');
  Assert.Contains(SyncBoth([]), ' 3 changes, 0 blocked, 2 unchecked');
  ApplyAll(BothArgs);
  Assert.AreEqual<Integer>(1, CountOf('AsInteger > 200', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(1, CountOf('AsInteger > 200', Text('ServerDm.pas')));
  Assert.AreEqual<Integer>(0, CountOf('AsInteger > 100', Text('SecondForm.pas') + Text('ServerDm.pas')));
  Assert.Contains(SyncBoth([]), ' 0 changes, 0 blocked, 0 unchecked');
end;

procedure TDLV290Fev29cTest.H6_SideSet;
var
  VRun: TDLRunResult;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  ReadForm;
  VRun := Repo(['event-side', '--set', 'DEMO_ORDER.BeforePost=client']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  Assert.Contains(Repo(['event-side', '--list']).StdOut, 'DEMO_ORDER.BeforePost = client (set)');
  ApplyAll(BothArgs);
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_POST', Text('SecondForm.pas')));
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_POST', Text('ServerDm.pas')));
end;

procedure TDLV290Fev29cTest.H7_NoTable;
var
  VOut: string;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  Change('ClientForm.dfm', SQL_LINES, '');
  Change('SecondForm.dfm', SQL_LINES, '');
  VOut := ApplyAll(BothArgs);
  Assert.Contains(VOut, 'ServerDm.dfm: the events of @ClientForm.Query1 stay in the repository (');
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_POST', Text('SecondForm.pas')), VOut);
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_POST', Text('ServerDm.pas')), VOut);
  Assert.Contains(Text('SecondForm.pas'), 'if Query1QTY.AsInteger > 100 then');
  Assert.AreEqual('no TableName and no SQL in the DFM', Scalar('demo.dlrepo', 'SELECT "NOTE" FROM "DL_DATASET_EVENTS"'));
  Assert.Contains(Repo(['event-side', '--list']).StdOut, '@ClientForm.Query1.BeforePost = both (derived: dataset events run on both sides); fields: QTY; no single table: ');
  Assert.Contains(SyncBoth([]), ' 0 changes, 0 blocked, 0 unchecked');
end;

procedure TDLV290Fev29cTest.H8_Join(pCount: Integer);
const
  JOIN_SQL = '''SELECT O.ID, O.QTY, S.CODE FROM DEMO_ORDER O, DEMO_STOCK S WHERE S.ID = O.ID''';
  TWIN = '  object Query2: TFDQuery'#13#10'    SQL.Strings = ('#13#10'      ' + JOIN_SQL + ')'#13#10'  end'#13#10;
var
  VOut: string;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  Change('ClientForm.dfm', '''SELECT ID, QTY, CODE FROM DEMO_ORDER''', JOIN_SQL);
  Change('SecondForm.dfm', '''SELECT ID, QTY, CODE FROM DEMO_ORDER''', JOIN_SQL);
  if pCount > 1 then
    Change('SecondForm.dfm', '  object Query1: TFDQuery'#13#10, TWIN + '  object Query1: TFDQuery'#13#10);
  VOut := ApplyAll(BothArgs);
  Assert.Contains(VOut, 'ServerDm.dfm: the events of @ClientForm.Query1 stay in the repository (the SQL reads 2 tables');
  Assert.AreEqual<Integer>(if pCount = 1 then 1 else 0, CountOf('EVMARK_POST', Text('SecondForm.pas')), VOut);
  Assert.AreEqual<Integer>(if pCount = 1 then 0 else 1, CountOf('it is not clear which dataset is meant', VOut), VOut);
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_POST', Text('ServerDm.pas')), VOut);
end;

procedure TDLV290Fev29cTest.H9_TwoCodes;
const
  TWIN = '  object Query2: TFDQuery'#13#10'    SQL.Strings = ('#13#10'      ''SELECT ID, QTY, CODE FROM DEMO_ORDER'')'#13#10 +
    '    object Query2QTY: TIntegerField'#13#10'      FieldName = ''QTY'''#13#10'    end'#13#10'  end'#13#10;
var
  VOut: string;
  VMatch: TMatch;
begin
  Change('ClientForm.dfm', '  object Query1: TFDQuery'#13#10, TWIN + '  object Query1: TFDQuery'#13#10);
  Change('ClientForm.pas', '    Query1: TFDQuery;'#13#10, '    Query1: TFDQuery;'#13#10'    Query2: TFDQuery;'#13#10'    Query2QTY: TIntegerField;'#13#10);
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  AddEvent('ClientForm', 'Query2', 'BeforePost', DATASET_PARAM, 'Query2QTY.AsInteger := 1; // EVMARK_POST');
  VOut := SyncBoth(['--apply']);
  Assert.Contains(VOut, 'other code for DEMO_ORDER.BeforePost than ClientForm.dfm Query');
  Assert.Contains(VOut, ' 11 changes, 0 blocked, 2 unchecked');
  Assert.AreEqual('0', Scalar('demo.dlrepo', 'SELECT COUNT(*) FROM "DL_DATASET_EVENTS"'));
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_POST', Text('SecondForm.pas') + Text('ServerDm.pas')));
  VMatch := TRegEx.Match(SyncBoth([]), '(?m)^\[(\d+)\] insert DL_DATASET_EVENTS DEMO_ORDER\|BeforePost: .*> 100');
  Assert.IsTrue(VMatch.Success, 'one row per code');
  WriteSelection(SyncBoth([]), [VMatch.Groups[1].Value.ToInteger]);
  SyncBoth(['--select', 'ids.txt']);
  Assert.Contains(SyncBoth([]), ' 2 changes, 0 blocked, 2 unchecked');
  ApplyAll(BothArgs);
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_POST', Text('SecondForm.pas')), 'the chosen code');
  Assert.AreEqual<Integer>(1, CountOf('> 100', Text('SecondForm.pas')));
end;

procedure TDLV290Fev29cTest.H10_FieldByName;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, 'if Query1.FieldByName(''REMARK'').AsString = ''EVMARK_POST'' then'#13#10 +
    '    Query1.FieldByName(''QTY'').AsInteger := 1;');
  ApplyAll(BothArgs);
  Assert.AreEqual('QTY, REMARK', Scalar('demo.dlrepo', 'SELECT "FIELD_NAMES" FROM "DL_DATASET_EVENTS"'));
  Assert.Contains(Text('SecondForm.pas'), 'if DataSet.FieldByName(''REMARK'').AsString = ''EVMARK_POST'' then');
  Assert.Contains(Text('SecondForm.pas'), 'Query1QTY.AsInteger := 1;');
end;

procedure TDLV290Fev29cTest.H11_Migration;
var
  VRun: TDLRunResult;
  VArgs: TArray<string>;
  VOld: TBytes;
  VFields: string;
begin
  AddThreeEvents;
  TFile.Delete(PathOf('demo.dlrepo'));
  CreateRepository(PathOf('demo.dlrepo'), REPO_SCHEMA_VERSION_DATASET_EVENTS - 1);
  VArgs := ['read-dfm', '--dfm', 'ClientForm.dfm', '--direction', 'dfm-to-repo', '--apply'];
  VRun := Repo(VArgs);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  Assert.Contains(VRun.Both, 'the repository is schema 13: the events of 1 datasets (BeforePost, ...) are not read (run repo migrate --apply)');
  VFields := Scalar('demo.dlrepo', SQL_FIELD_ROWS);
  VOld := TFile.ReadAllBytes(PathOf('demo.dlrepo'));
  Assert.Contains(Repo(['migrate']).StdOut, 'v13 -> v15: add DL_FIELDS_INFO.LONG_LABEL, SENSITIVE, create DL_DATASET_EVENTS, ');
  Assert.AreEqual(TEncoding.ANSI.GetString(VOld), TEncoding.ANSI.GetString(TFile.ReadAllBytes(PathOf('demo.dlrepo'))), 'the dry run');
  VRun := Repo(['migrate', '--apply']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  Assert.AreEqual('15', Scalar('demo.dlrepo', 'PRAGMA user_version'));
  Assert.AreEqual(VFields, Scalar('demo.dlrepo', SQL_FIELD_ROWS));
  Assert.Contains(VFields, 'EVMARK_VALIDATE');
  Assert.AreEqual<Integer>(0, Repo(['check']).ExitCode);
  Assert.AreEqual<Integer>(0, Repo(VArgs).ExitCode);
  Assert.AreEqual('3', Scalar('demo.dlrepo', 'SELECT COUNT(*) FROM "DL_DATASET_EVENTS"'));
end;

procedure TDLV290Fev29cTest.H12_Backup;
const
  ROWS = 'SELECT GROUP_CONCAT("OWNER_NAME" || "EVENT_NAME" || "EVENT_CODE" || "FIELD_NAMES", ''|'') FROM "DL_DATASET_EVENTS"';
var
  VRun: TDLRunResult;
begin
  AddThreeEvents;
  ReadForm;
  VRun := Repo(['backup', '--output', PathOf('b.txt')]);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  CreateRepository(PathOf('new.dlrepo'));
  VRun := Engine(['repo', 'restore', '--repo', PathOf('new.dlrepo'), '--in', PathOf('b.txt'), '--replace']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  Assert.Contains(Scalar('new.dlrepo', ROWS), 'EVMARK_POST');
  Assert.AreEqual(Scalar('demo.dlrepo', ROWS), Scalar('new.dlrepo', ROWS));
end;

procedure TDLV290Fev29cTest.H13_WholeCalcHandler;
const
  SECOND_CALC = '    object Query1NEXTQTY: TIntegerField'#13#10'      FieldKind = fkCalculated'#13#10'      FieldName = ''NEXTQTY'''#13#10 +
    '      Calculated = True'#13#10'    end'#13#10;
  FIRST_CALC = '    object Query1DOUBLEQTY: TIntegerField'#13#10;
  FIRST_DECL = '    Query1DOUBLEQTY: TIntegerField;'#13#10;
var
  VOut, VForm: string;
begin
  for VForm in ['ClientForm', 'SecondForm', 'ServerDm'] do
  begin
    Change(VForm + '.dfm', FIRST_CALC, SECOND_CALC + FIRST_CALC);
    Change(VForm + '.pas', FIRST_DECL, FIRST_DECL + '    Query1NEXTQTY: TIntegerField;'#13#10);
  end;
  Change('ClientForm.pas', '  Query1DOUBLEQTY.AsInteger := Query1QTY.AsInteger * 2;', '  if Query1QTY.IsNull then'#13#10'  begin'#13#10'    Query1NEXTQTY.AsInteger := 0;'#13#10'    Exit;'#13#10'  end;'#13#10 +
    '  Query1NEXTQTY.AsInteger := Query1QTY.AsInteger + 1;'#13#10'  Query1DOUBLEQTY.AsInteger := Query1QTY.AsInteger * 2;');
  ApplyAll(BothArgs);
  Assert.AreEqual('QTY, NEXTQTY, DOUBLEQTY', Scalar('demo.dlrepo', 'SELECT "FIELD_NAMES" FROM "DL_DATASET_EVENTS" WHERE "EVENT_NAME" = ''OnCalcFields'''));
  VOut := Text('SecondForm.pas');
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_CALC', VOut));
  Assert.AreEqual<Integer>(1, CountOf('Query1QTY.IsNull', VOut));
  Assert.AreEqual<Integer>(1, CountOf('EVMARK_CALC', Text('ServerDm.pas')));
  Assert.Contains(Text('SecondForm.dfm'), 'OnCalcFields = Query1CalcFields');
  VOut := SyncBoth([]);
  Assert.Contains(VOut, ' 0 unchecked');
  Assert.AreEqual<Integer>(0, CountOf('SecondForm.dfm Query1', VOut), VOut);
end;

procedure TDLV290Fev29cTest.H14_InheritedDataset;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  Change('SecondForm.dfm', '  object Query1: TFDQuery', '  inherited Query1: TFDQuery');
  Assert.Contains(SyncBoth([]), 'BLOCKED: the dataset is inherited: its ancestor may assign BeforePost');
  ApplyAll(BothArgs);
  Assert.AreEqual<Integer>(0, CountOf('EVMARK_POST', Text('SecondForm.pas')));
end;

procedure TDLV290Fev29cTest.H15_OtherWriters;
var
  VOld: string;
begin
  AddEvent('ClientForm', 'Query1', 'BeforePost', DATASET_PARAM, POST_CODE);
  AddEvent('SecondForm', 'Query1', 'BeforePost', DATASET_PARAM, 'Tag := 1; // mine');
  ReadForm;
  VOld := Text('SecondForm.pas');
  Assert.AreEqual<Integer>(0, Repo(['gen-handlers', '--dfm', 'SecondForm.dfm', '--apply']).ExitCode);
  Assert.AreEqual(VOld, Text('SecondForm.pas'));
  Assert.AreEqual<Integer>(0, CountOf('BeforePost', Repo(['write-dfm', '--dfm', 'ServerDm.dfm', '--direction', 'repo-to-dfm']).StdOut));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Fev29cTest);

end.