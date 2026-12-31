unit DLT.V315preview.Command;

/// <summary>2.14 PREVIEW315: `repo preview-change` on the small shop of tests\fixtures\v315preview: two forms, an ORM unit, a data
/// service, SQL in forms and in code.</summary>
/// <remarks>Spec: docs\wiki\repo-preview-change.md. Category v315preview. No database.</remarks>

interface

uses
  System.JSON, DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>The command as a user calls it.</summary>
  [TestFixture]
  [Category('v315preview')]
  TDLV315CommandTest = class
  strict private
    FWork: string;
    FAnswer: TJSONObject;
    function P(const pName: string): string;
    function Preview(const pChange: string; const pMore: TArray<string> = nil): TDLRunResult;
    procedure Ask(const pChange: string; const pMore: TArray<string> = nil);
    function Verdict(const pGroup, pName: string; const pDetail: string = ''): string;
    procedure Refused(const pArgs: TArray<string>; const pPart: string);
  public
    /// <summary>Copies the shop, indexes it, fills a repository from its DDL and its forms.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frees the last answer.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A new name: what names the field breaks, what goes through the component does not, what may mean another table is not
    /// clear, and what means another table is not there.</summary>
    [Test] procedure Rename;
    /// <summary>A shorter type: the writers break, the readers do not.</summary>
    [Test] procedure ShorterType;
    /// <summary>A longer type: the field object and the index are to check.</summary>
    [Test] procedure LongerType;
    /// <summary>NOT NULL: the INSERT without the field breaks.</summary>
    [Test] procedure NewNotNull;
    /// <summary>A caption: forms and columns with their own text, SQL and code only counted.</summary>
    [Test] procedure Caption;
    /// <summary>A CHECK that goes and one that comes.</summary>
    [Test] procedure Checks;
    /// <summary>The text has the verdict, the counts and the places in this order, and says what was not looked at.</summary>
    [Test] procedure TextForm;
    /// <summary>Without an index forms and code are "not looked at" and the answer is not "harmless".</summary>
    [Test] procedure WithoutIndex;
    /// <summary>The page is one file with links to the source and nothing from outside.</summary>
    [Test] procedure Page;
    /// <summary>Neither the repository nor the index is changed.</summary>
    [Test] procedure NothingIsWritten;
    /// <summary>Every refusal exits 2 and names the reason.</summary>
    [Test] procedure Refusals;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Hash, System.RegularExpressions, DLT.Paths, DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v315preview';
  FIELD = 'ORDERS.TITLE';
  R_FILE = 'shop.dlrepo';
  X_FILE = 'shop.sqlite';

function TDLV315CommandTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLV315CommandTest.SetupFixture;

  procedure Must(const pArgs: TArray<string>);
  begin
    var R: TDLRunResult:= TDLEngine.Run(pArgs, FWork);
    Assert.AreEqual(0, R.ExitCode, string.Join(' ', pArgs) + ': ' + R.StdOut + R.StdErr);
  end;

begin
  FWork:= TDLWorkDir.New('v315preview');
  TDirectory.CreateDirectory(P('src'));
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
    TFile.Copy(FileName, TPath.Combine(P('src'), ExtractFileName(FileName)), True);
  Must(['index', P('src'), '--db', P(X_FILE)]);
  Must(['repo', 'init', '--repo', P(R_FILE)]);
  Must(['repo', 'seed-fb', '--repo', P(R_FILE), '--ddl', P('src\shop.sql'), '--apply']);
  Must(['repo', 'read-dfm', '--repo', P(R_FILE), '--dfm', P('src\uShopData.dfm'), '--dataset', 'qryOrders', '--direction', 'dfm-to-repo', '--apply']);
end;

procedure TDLV315CommandTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV315CommandTest.TearDown;
begin
  FreeAndNil(FAnswer);
end;

function TDLV315CommandTest.Preview(const pChange: string; const pMore: TArray<string>): TDLRunResult;
var
  Args: TArray<string>;
begin
  Args:= ['repo', 'preview-change', '--repo', P(R_FILE), '--db', P(X_FILE), '--field', FIELD, '--change', pChange];
  Args:= Args + pMore;
  Result:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(0, Result.ExitCode, Result.StdErr);
end;

procedure TDLV315CommandTest.Ask(const pChange: string; const pMore: TArray<string>);
begin
  FreeAndNil(FAnswer);
  var R: TDLRunResult:= Preview(pChange, ['--json'] + pMore);
  FAnswer:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
  Assert.IsNotNull(FAnswer, 'no JSON: ' + R.StdOut);
end;

{ The verdicts of the places of a group with this name, joined; '' = there is none. }
function TDLV315CommandTest.Verdict(const pGroup, pName, pDetail: string): string;
begin
  var Verdicts: TArray<string>:= nil;
  for var Item: TJSONValue in FAnswer.GetValue<TJSONArray>('places') do
  begin
    if (Item.GetValue<string>('group') <> pGroup) or not Item.GetValue<string>('name').EndsWith(pName) then Continue;
    if (pDetail <> '') and not Item.GetValue<string>('detail').Contains(pDetail) then Continue;
    Verdicts:= Verdicts + [Item.GetValue<string>('verdict')];
  end;
  Result:= string.Join(',', Verdicts);
end;

procedure TDLV315CommandTest.Rename;
begin
  Ask('rename=HEADING');
  Assert.AreEqual('breaking', FAnswer.GetValue<string>('verdict'));
  Assert.AreEqual('breaking', Verdict('fields', 'qryOrdersTITLE'));
  Assert.AreEqual('breaking', Verdict('controls', 'edTitle'));
  Assert.AreEqual('', Verdict('controls', 'edCustomerTitle'), 'a TITLE of CUSTOMERS');
  Assert.AreEqual('not_clear', Verdict('controls', 'edMystery'));
  Assert.AreEqual('breaking', Verdict('grid_columns', 'tvOrdersTITLE'));
  Assert.AreEqual('breaking', Verdict('code', '.TitleByName'));
  Assert.AreEqual('harmless', Verdict('code', '.TitleByField'));
  Assert.AreEqual('not_clear', Verdict('code', '.TitleOf'));
  Assert.AreEqual('breaking', Verdict('code', '.ShowOrder'), 'use of the ORM property');
  Assert.AreEqual('check', Verdict('events', 'qryOrdersTITLEGetText'));
  Assert.AreEqual('breaking', Verdict('sql', '.LoadTitles'));
  Assert.AreEqual('', Verdict('sql', '.LoadBoth'), 'NAME AS TITLE is another column');
  Assert.AreEqual('check', Verdict('sql', 'qryOrders.SQL'), 'SELECT *');
  Assert.AreEqual('breaking', Verdict('sql', 'updOrders.ModifySQL'));
  Assert.AreEqual('not_touched', Verdict('sql', 'updOrders.InsertSQL'));
  Assert.AreEqual('breaking', Verdict('sql', '.SaveSql'));
  Assert.AreEqual('breaking', Verdict('orm', 'TmcORDERS.TITLE'));
  Assert.AreEqual('breaking', Verdict('orm', 'ImcORDERS.TITLE'));
  Assert.AreEqual('check', Verdict('data_services', 'uORDERS_SERVER'));
  Assert.AreEqual('harmless', Verdict('database', 'IX_ORDERS_TITLE'));
  var Limits: string:= FAnswer.GetValue<TJSONArray>('limits').ToJSON;
  Assert.Contains(Limits, '1 access(es) of the project compute the name of the field');
  Assert.Contains(Limits, '1 more text(s) in the code hold the word TITLE');
end;

procedure TDLV315CommandTest.ShorterType;
begin
  Ask('type=VARCHAR(10)');
  Assert.AreEqual('breaking', FAnswer.GetValue<string>('verdict'));
  Assert.AreEqual('type VARCHAR(20) -> VARCHAR(10)', FAnswer.GetValue<string>('change.text'));
  Assert.AreEqual('breaking', Verdict('fields', 'qryOrdersTITLE'));
  Assert.AreEqual('breaking', Verdict('sql', '.AddOrder'));
  Assert.AreEqual('harmless', Verdict('sql', '.LoadTitles'));
  Assert.AreEqual('breaking', Verdict('database', 'IX_ORDERS_TITLE'));
  Assert.Contains(FAnswer.GetValue<TJSONArray>('not_looked_at').ToJSON, '"rows"');
end;

procedure TDLV315CommandTest.LongerType;
begin
  Ask('type=VARCHAR(40)');
  Assert.AreEqual('check', FAnswer.GetValue<string>('verdict'));
  Assert.AreEqual('check', Verdict('fields', 'qryOrdersTITLE'));
  Assert.AreEqual('harmless', Verdict('sql', '.AddOrder'));
  Assert.AreEqual('check', Verdict('database', 'IX_ORDERS_TITLE'));
  Ask('type=INTEGER');
  Assert.AreEqual('breaking', Verdict('code', '.TitleByName'));
end;

procedure TDLV315CommandTest.NewNotNull;
begin
  Ask('not-null=yes');
  Assert.AreEqual('breaking', FAnswer.GetValue<string>('verdict'));
  Assert.AreEqual('breaking', Verdict('sql', 'updOrders.InsertSQL'));
  Assert.AreEqual('check', Verdict('sql', 'updOrders.ModifySQL'));
  Assert.AreEqual('harmless', Verdict('sql', '.LoadTitles'));
  Assert.AreEqual('check', Verdict('events', 'qryOrdersBeforePost'));
end;

procedure TDLV315CommandTest.Caption;
begin
  Ask('caption=Heading');
  Assert.AreEqual('Title of the order', FAnswer.GetValue<string>('change.old'));
  Assert.AreEqual('check', Verdict('fields', 'qryOrdersTITLE'));
  Assert.AreEqual('check', Verdict('grid_columns', 'tvOrdersTITLE'));
  Assert.AreEqual('not_touched', Verdict('sql', '.LoadTitles'));
  Assert.AreEqual('not_touched', Verdict('controls', 'edTitle'));
  Ask('caption=Order');
  Assert.AreEqual('harmless', Verdict('grid_columns', 'tvOrdersTITLE'), 'the column says so already');
  Ask('width=120');
  Assert.AreEqual('check', Verdict('fields', 'qryOrdersTITLE'));
  Assert.AreEqual('harmless', Verdict('grid_columns', 'tvOrdersTITLE'));
end;

procedure TDLV315CommandTest.Checks;
begin
  Ask('check=TITLE <> ''''');
  Assert.AreEqual('check', FAnswer.GetValue<string>('verdict'));
  Assert.AreEqual('check', Verdict('sql', '.AddOrder'));
  FreeAndNil(FAnswer);
  var R: TDLRunResult:= TDLEngine.Run(['repo', 'preview-change', '--repo', P(R_FILE), '--db', P(X_FILE), '--field', 'orders.qty', '--change', 'check=', '--json'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  FAnswer:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
  Assert.AreEqual('breaking', FAnswer.GetValue<string>('verdict'));
  Assert.Contains(FAnswer.GetValue<string>('change.old'), 'QTY > 0');
end;

procedure TDLV315CommandTest.TextForm;
begin
  var Text: string:= Preview('rename=HEADING').StdOut;
  Assert.StartsWith('preview of a change: ORDERS.TITLE  rename TITLE -> HEADING', Text);
  Assert.IsMatch('(?m)^BREAKING: ', Text);
  Assert.IsMatch('(?m)^  controls +1 +- +1 +- +-', Text);
  Assert.IsMatch('(?m)^  \[breaking\] edTitle  .*uShopMain\.dfm\(\d+\)', Text);
  Assert.IsTrue(Pos('  controls ', Text) < Pos('[breaking]', Text), 'counts first');
  Assert.Contains(Text, 'give --connection');
  Assert.Contains(Text, 'Nothing was changed.');
  Text:= Preview('rename=HEADING', ['--max-places', '1']).StdOut;
  Assert.IsMatch('(?m)^  \.\.\. \d+ more; --max-places 0 lists all', Text);
end;

procedure TDLV315CommandTest.WithoutIndex;
begin
  var R: TDLRunResult:= TDLEngine.Run(['repo', 'preview-change', '--repo', P(R_FILE), '--field', FIELD, '--change', 'type=VARCHAR(21)'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Assert.IsMatch('(?m)^  SQL texts +not looked at', R.StdOut);
  Assert.IsFalse(TRegEx.IsMatch(R.StdOut, '(?m)^HARMLESS'));
  Assert.Contains(R.StdOut, 'give --project');
end;

procedure TDLV315CommandTest.Page;
begin
  Preview('rename=HEADING', ['--html', '--output', P('p.html')]);
  var Html: string:= TFile.ReadAllText(P('p.html'));
  Assert.StartsWith('<!DOCTYPE html>', Html);
  Assert.Contains(Html, 'href="draglint://');
  Assert.Contains(Html, '<section class="group" id="sql">');
  Assert.Contains(Html, 'SELECT TITLE FROM ORDERS WHERE QTY &gt; 1');
  Assert.IsFalse(TRegEx.IsMatch(Html, '(?i)(src|href)="https?:'));
  Assert.IsTrue(Pos('id="counts"', Html) < Pos('class="group"', Html), 'counts first');
end;

procedure TDLV315CommandTest.NothingIsWritten;
begin
  var Before: string:= THashSHA2.GetHashStringFromFile(P(R_FILE)) + THashSHA2.GetHashStringFromFile(P(X_FILE));
  Preview('rename=HEADING');
  Preview('caption=Heading');
  Assert.AreEqual<string>(Before, THashSHA2.GetHashStringFromFile(P(R_FILE)) + THashSHA2.GetHashStringFromFile(P(X_FILE)));
end;

procedure TDLV315CommandTest.Refused(const pArgs: TArray<string>; const pPart: string);
begin
  var Args: TArray<string>:= ['repo', 'preview-change'];
  Args:= Args + pArgs;
  var R: TDLRunResult:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(2, R.ExitCode, pPart + ': ' + R.StdOut + R.StdErr);
  Assert.Contains(R.StdErr, pPart);
end;

procedure TDLV315CommandTest.Refusals;
var
  Base: TArray<string>;

  procedure Change(const pText, pPart: string);
  begin
    Refused(Base + ['--field', FIELD, '--change', pText], pPart);
  end;

begin
  Base:= ['--repo', P(R_FILE)];
  Refused(['--field', FIELD, '--change', 'width=3'], 'give --repo');
  Refused(['--repo', P('none.dlrepo'), '--field', FIELD, '--change', 'width=3'], 'does not exist');
  Refused(Base + ['--change', 'width=3'], 'give one --field');
  Refused(Base + ['--field', 'TITLE', '--change', 'width=3'], 'TABLE.FIELD');
  Refused(Base + ['--field', 'ORDERS.NONE', '--change', 'width=3'], 'no field ORDERS.NONE');
  Refused(Base + ['--field', 'NONE.TITLE', '--change', 'width=3'], 'no table NONE');
  Refused(Base + ['--field', FIELD], 'give the change');
  Refused(Base + ['--field', FIELD, '--change', 'width=3', '--change', 'caption=A'], 'one --change per run');
  Refused(Base + ['--field', FIELD, '--change', 'width=3', '--json', '--html'], 'exclude each other');
  Refused(Base + ['--field', FIELD, '--change', 'width=3', '--html'], '--html needs --output');
  Refused(Base + ['--field', FIELD, '--change', 'width=3', '--db', P('none.sqlite')], 'no such index');
  Change('colour=red', 'takes kind=value');
  Change('width', 'takes kind=value');
  Change('width=wide', 'number of characters');
  Change('width=25', 'nothing changes');
  Change('caption=' + StringOfChar('x', 41), '40 characters');
  Change('type=VARCHAR(20)', 'nothing changes');
  Change('type=SOMETHING', 'no type and no domain');
  Change('type=INTEGER NOT NULL', 'NOT NULL is a change of its own');
  Change('type=INTEGER, D INTEGER', 'no type and no domain');
  Change('not-null=maybe', 'yes or no');
  Change('not-null=no', 'nothing changes');
  Change('check=', 'has no CHECK');
  Change('check=QTY > 1', 'names TITLE');
  Change('rename=QTY', 'has a field QTY already');
  Change('rename=9 X', 'no name of a field');
  Change('rename=title', 'nothing changes');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315CommandTest);

end.
