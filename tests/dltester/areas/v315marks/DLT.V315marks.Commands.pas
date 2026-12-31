unit DLT.V315marks.Commands;

/// <summary>2.15 lane SCHEMA315: repo long-label, repo sensitive, repo describe --field-marks and the warnings of the ORM verbs.</summary>
/// <remarks>Spec: docs\wiki\repo-field-marks.md. The sample tables are invented. Category v315marks.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311orm.Common;

type
  /// <summary>The two texts of schema 15 in the commands.</summary>
  [TestFixture]
  [Category('v315marks')]
  TDLV315MarksCommandTest = class
  strict private
    FRig: TOrmRig;
    function Said(const pArgs: TArray<string>; pExitCode: Integer = 0): string;
    function Services(const pDir: string; const pMore: TArray<string>): string;
    function Units(const pDir: string): string;
    procedure PutForm;
  public
    /// <summary>A new repository with the tables CUSTOMER, ORDERS and more.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>C1: set, list, JSON and take away again; names in any case, the text as given, also outside ANSI.</summary>
    [Test] procedure SetAndList;
    /// <summary>C2: a wrong name, kind or text is exit 2 and none of the assignments of the run is written.</summary>
    [Test]
    [TestCase('unknown field', 'sensitive|CUSTOMER.NOPE=personal|no field CUSTOMER.NOPE', '|')]
    [TestCase('unknown kind', 'sensitive|CUSTOMER.CITY=private|unknown kind', '|')]
    [TestCase('no value', 'sensitive|CUSTOMER.CITY|is not TABLE.FIELD=value', '|')]
    [TestCase('no table', 'sensitive|CITY=personal|is not TABLE.FIELD=value', '|')]
    [TestCase('long label of an unknown field', 'long-label|CUSTOMER.NOPE=x|no field CUSTOMER.NOPE', '|')]
    procedure AllOrNone(const pSub, pAssignment, pMessage: string);
    /// <summary>C3: a text longer than the column is refused, never cut.</summary>
    [Test] procedure TooLong;
    /// <summary>C4: a schema 14 repository is not upgraded: --set is exit 1 with the command, --list says why it is empty.</summary>
    [Test] procedure OldRepository;
    /// <summary>C5: describe names both only with --field-marks; without it the output is that of an unmarked field.</summary>
    [Test] procedure Describe;
    /// <summary>H1: write-grid puts the long label into HeaderHint of a new column and of a named old one, only with --header-hints; the
    /// caption stays the short one; a second run has nothing to do.</summary>
    [Test] procedure GridHints;
    /// <summary>H2: --header-hints is refused for a TDBGrid (exit 2) and for a repository before schema 15 (exit 1); no byte changes.</summary>
    [Test] procedure GridHintsRefused;
    /// <summary>C6: the schema read of the database keeps both.</summary>
    [Test] procedure SchemaReadKeepsThem;
    /// <summary>G1: List with a sensitive field and a logged sensitive key are named; the units are the same byte for byte.</summary>
    [Test] procedure ServicesWarn;
    /// <summary>G2: without List a field that is no key gives no warning.</summary>
    [Test] procedure NoListNoWarning;
    /// <summary>G3: update-orm warns too, and --json holds the lines.</summary>
    [Test] procedure UpdateWarns;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.V314datasvc.Rows;

const
  REPO = 'm.dlrepo';
  SCRIPT = 'rows.sql';
  LONG_TEXT = 'Name of the customer as it is printed on every invoice';
  LIST_WARNING = 'uCUSTOMER_SERVER.PAS: WARNING, List returns sensitive fields in every row: CREDIT (financial), NAME (personal)';
  LOG_WARNING = 'uITEM_CLIENT.PAS: WARNING, sensitive fields are written to the log: ORDER_ID (other)';

procedure TDLV315MarksCommandTest.Setup;
begin
  FRig := TOrmRig.Create('v315cmd', FIXTURE_314);
  FRig.NewRepository(REPO, SCRIPT);
end;

procedure TDLV315MarksCommandTest.TearDown;
begin
  FreeAndNil(FRig);
end;

function TDLV315MarksCommandTest.Said(const pArgs: TArray<string>; pExitCode: Integer): string;
begin
  Result := FRig.Verb(REPO, pArgs, pExitCode).Both;
end;

function TDLV315MarksCommandTest.Services(const pDir: string; const pMore: TArray<string>): string;
var
  VDir: string;
begin
  VDir := FRig.Fx.P(pDir);
  TDirectory.CreateDirectory(VDir);
  Said(['gen-orm', '--code-dir', VDir, '--base-units', 'on', '--no-manifest', '--no-backup', '--apply']);
  Result := Said(['gen-dataservice', '--code-dir', VDir, '--server-dir', VDir, '--client-dir', VDir, '--no-manifest', '--no-backup', '--apply'] + pMore);
end;

function TDLV315MarksCommandTest.Units(const pDir: string): string;
var
  VFile: string;
  VTexts: TArray<string>;
begin
  VTexts := nil;
  for VFile in TDirectory.GetFiles(FRig.Fx.P(pDir), '*.pas') do
    VTexts := VTexts + [ExtractFileName(VFile), FRig.Fx.Text(pDir + '\' + ExtractFileName(VFile))];
  Result := TRegEx.Replace(string.Join(#13#10, VTexts), '\{[0-9A-F-]{36}\}', 'guid'); // a new interface gets a new one
end;

procedure TDLV315MarksCommandTest.SetAndList;
var
  VRoot: TJSONValue;
begin
  Assert.Contains(Said(['long-label', '--set', 'customer.name=' + LONG_TEXT, '--set', 'CUSTOMER.CITY=Ort'#$00E4#$0416]), 'CUSTOMER.NAME = ' + LONG_TEXT);
  Said(['sensitive', '--set', 'CUSTOMER.NAME=Personal', '--set', 'CUSTOMER.CREDIT=financial', '--set', 'NOTE.LINE=health']);
  Assert.Contains(Said(['long-label', '--list']), '2 fields with a long label');
  Assert.Contains(Said(['sensitive', '--list']), '3 sensitive fields');
  Assert.Contains(Said(['sensitive', '--list', '--table', 'customer']), 'CUSTOMER.NAME = personal');
  Assert.Contains(Said(['sensitive', '--list', '--table', 'customer']), '2 sensitive fields');
  VRoot := TJSONObject.ParseJSONValue(FRig.Verb(REPO, ['long-label', '--list', '--json']).StdOut);
  try
    Assert.AreEqual(15, VRoot.GetValue<Integer>('schema'));
    Assert.AreEqual('Ort'#$00E4#$0416, VRoot.GetValue<string>('fields[0].longLabel'));
    Assert.AreEqual(LONG_TEXT, VRoot.GetValue<string>('fields[1].longLabel'));
  finally
    VRoot.Free;
  end;
  Said(['long-label', '--set', 'CUSTOMER.NAME=', '--set', 'CUSTOMER.CITY=']);
  Said(['sensitive', '--set', 'CUSTOMER.NAME=none']);
  Assert.Contains(Said(['long-label', '--list']), '0 fields with a long label');
  Assert.Contains(Said(['sensitive', '--list']), '2 sensitive fields');
end;

procedure TDLV315MarksCommandTest.AllOrNone(const pSub, pAssignment, pMessage: string);
begin
  Assert.Contains(Said([pSub, '--set', 'CUSTOMER.NAME=personal', '--set', pAssignment], 2), pMessage);
  Assert.IsTrue(Said([pSub, '--list']).Trim.StartsWith('0 '), 'the good one of the two is not written either');
end;

procedure TDLV315MarksCommandTest.TooLong;
begin
  Said(['long-label', '--set', 'CUSTOMER.NAME=' + StringOfChar('x', 220)]);
  Assert.Contains(Said(['long-label', '--set', 'CUSTOMER.CITY=' + StringOfChar('x', 221)], 2), 'the longest is 220');
  Assert.Contains(Said(['long-label', '--list']), '1 fields with a long label');
end;

procedure TDLV315MarksCommandTest.OldRepository;
var
  VSub: string;
begin
  Said(['migrate', '--undo', '--apply']);
  for VSub in ['long-label', 'sensitive'] do
  begin
    Assert.Contains(Said([VSub, '--set', 'CUSTOMER.NAME=other'], 1), 'repo migrate --apply');
    Assert.Contains(Said([VSub, '--list']), 'need schema 15');
  end;
  Assert.Contains(Said(['migrate']), 'v14 -> v15', 'the file is still schema 14');
end;

procedure TDLV315MarksCommandTest.Describe;
var
  VPlain, VJson: string;
  VAsk: TArray<string>;
begin
  VAsk := ['describe', '--table', 'CUSTOMER'];
  VPlain := Said(VAsk);
  VJson := Said(VAsk + ['--json']);
  Assert.AreEqual(VPlain, Said(VAsk + ['--field-marks']), 'nothing marked');
  Said(['long-label', '--set', 'CUSTOMER.NAME=' + LONG_TEXT]);
  Said(['sensitive', '--set', 'CUSTOMER.NAME=personal']);
  Assert.AreEqual(VPlain, Said(VAsk));
  Assert.AreEqual(VJson, Said(VAsk + ['--json']), 'readers of the frozen list see no new attribute');
  Assert.Contains(Said(VAsk + ['--field-marks']), ' long_label="' + LONG_TEXT + '" sensitive="personal"');
  VJson := Said(VAsk + ['--field-marks', '--json']);
  Assert.Contains(VJson, 'LONG_LABEL');
  Assert.Contains(VJson, LONG_TEXT);
  Assert.Contains(VJson, 'SENSITIVE');
end;

procedure TDLV315MarksCommandTest.PutForm;
begin
  FRig.Fx.Put('uList.dfm', string.Join(#13#10, ['object frmList: TfrmList', '  object grdList: TcxGrid', '    object tvList: TcxGridDBTableView',
    '      DataController.DataSource = dsList', '      object tvListNAME: TcxGridDBColumn', '        Caption = ''Name''',
    '        DataBinding.FieldName = ''NAME''', '        Width = 90', '      end', '    end', '  end', '  object dbgList: TDBGrid',
    '    DataSource = dsList', '  end', '  object qryList: TFDQuery', '    SQL.Strings = (', '      ''SELECT * FROM CUSTOMER'')', '  end',
    '  object dsList: TDataSource', '    DataSet = qryList', '  end', 'end', '']));
  FRig.Fx.Put('uList.pas', string.Join(#13#10, ['unit uList;', '', 'interface', '', 'uses', '  Vcl.Forms, cxGridDBTableView;', '', 'type',
    '  TfrmList = class(TForm)', '    grdList: TcxGrid;', '    tvList: TcxGridDBTableView;', '    tvListNAME: TcxGridDBColumn;', '    dbgList: TDBGrid;',
    '    qryList: TFDQuery;', '    dsList: TDataSource;', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.', '']));
end;

procedure TDLV315MarksCommandTest.GridHints;
const
  HINT_LINE = '        HeaderHint = ''%s'''#13#10;
var
  VArgs: TArray<string>;
  VText: string;
begin
  PutForm;
  Said(['long-label', '--set', 'CUSTOMER.NAME=' + LONG_TEXT, '--set', 'CUSTOMER.CITY=City of the customer']);
  VArgs := ['write-grid', '--dfm', FRig.Fx.P('uList.dfm'), '--to', 'tvList', '--table', 'CUSTOMER', '--columns', 'tvListNAME'];
  Assert.DoesNotContain(Said(VArgs), 'HeaderHint', 'nobody asked for it');
  Assert.Contains(Said(VArgs + ['--header-hints']), 'HeaderHint:  -> ' + LONG_TEXT);
  Said(VArgs + ['--header-hints', '--apply']);
  Assert.DoesNotContain(FRig.Fx.Text('uList.dfm'), LONG_TEXT, 'a column that stands changes only when it is chosen');
  FRig.Fx.Put('choice.txt', Said(VArgs + ['--header-hints']).Split([#10])[0].Trim + #13#10'1'#13#10);
  Said(VArgs + ['--header-hints', '--select', FRig.Fx.P('choice.txt')]);
  VText := FRig.Fx.Text('uList.dfm');
  Assert.Contains(VText, Format(HINT_LINE, [LONG_TEXT]));
  Assert.Contains(VText, Format(HINT_LINE, ['City of the customer']));
  Assert.AreEqual<Integer>(2, Length(VText.Split(['HeaderHint'])) - 1, 'the other columns have no long label');
  Assert.DoesNotContain(VText, 'Caption = ''City of');
  Assert.DoesNotContain(Said(VArgs + ['--header-hints']), 'HeaderHint', 'second run');
end;

procedure TDLV315MarksCommandTest.GridHintsRefused;
var
  VArgs: TArray<string>;
  VText: string;
begin
  PutForm;
  VText := FRig.Fx.Text('uList.dfm');
  VArgs := ['write-grid', '--dfm', FRig.Fx.P('uList.dfm'), '--table', 'CUSTOMER', '--header-hints', '--apply', '--to'];
  Assert.Contains(Said(VArgs + ['dbgList'], 2), 'has no HeaderHint');
  Said(['migrate', '--undo', '--apply']);
  Assert.Contains(Said(VArgs + ['tvList'], 1), 'repo migrate --apply');
  Assert.AreEqual(VText, FRig.Fx.Text('uList.dfm'));
end;

procedure TDLV315MarksCommandTest.SchemaReadKeepsThem;
begin
  Said(['long-label', '--set', 'CUSTOMER.NAME=' + LONG_TEXT]);
  Said(['sensitive', '--set', 'CUSTOMER.NAME=personal']);
  Said(['refresh-schema', '--ddl', FRig.Fx.P(SCRIPT), '--apply']);
  Assert.Contains(Said(['long-label', '--list']), LONG_TEXT);
  Assert.Contains(Said(['sensitive', '--list']), 'CUSTOMER.NAME = personal');
end;

procedure TDLV315MarksCommandTest.ServicesWarn;
var
  VSaid: string;
begin
  Assert.DoesNotContain(Services('plain', ['--list-delete']), 'sensitive');
  Said(['sensitive', '--set', 'CUSTOMER.NAME=personal', '--set', 'CUSTOMER.CREDIT=financial', '--set', 'ITEM.ORDER_ID=other']);
  VSaid := Services('marked', ['--list-delete']);
  Assert.Contains(VSaid, LIST_WARNING);
  Assert.Contains(VSaid, LOG_WARNING);
  Assert.DoesNotContain(VSaid, 'uCUSTOMER_CLIENT.PAS: WARNING, sensitive', 'NAME is no key and is not logged');
  Assert.AreEqual(Units('plain'), Units('marked'));
end;

procedure TDLV315MarksCommandTest.NoListNoWarning;
begin
  Said(['sensitive', '--set', 'CUSTOMER.NAME=personal']);
  Assert.DoesNotContain(Services('units', []), 'sensitive');
end;

procedure TDLV315MarksCommandTest.UpdateWarns;
var
  VDir: string;
  VArgs: TArray<string>;
  VRoot: TJSONValue;
begin
  Services('units', ['--list-delete']);
  Said(['sensitive', '--set', 'CUSTOMER.NAME=personal', '--set', 'CUSTOMER.CREDIT=financial']);
  VDir := FRig.Fx.P('units');
  VArgs := ['update-orm', '--no-manifest', '--no-backup', '--code-dir', VDir, '--server-dir', VDir, '--client-dir', VDir];
  Assert.Contains(Said(VArgs), LIST_WARNING);
  VRoot := TJSONObject.ParseJSONValue(FRig.Verb(REPO, VArgs + ['--json']).StdOut);
  try
    Assert.Contains(VRoot.ToString, LIST_WARNING);
  finally
    VRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315MarksCommandTest);

end.
