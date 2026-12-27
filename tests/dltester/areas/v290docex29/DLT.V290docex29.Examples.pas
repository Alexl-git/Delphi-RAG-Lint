unit DLT.V290docex29.Examples;

/// <summary>Rule doc-example-does-not-compile and document --check-examples: a code block marked checked is compiled against the project.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The project tests\lint-project\v290-doc-example: seven checked examples, two of them stale.</summary>
  [TestFixture]
  [Category('v290docex29')]
  TDLDocExamplesTest = class
  strict private
    FFx: TT4e7Fx;
    function Lint(const pMore: TArray<string>): TC4Res;
    function Check(const pMore: TArray<string>): TC4Res;
    function LineOf(const pUnit, pText: string): Integer;
    function RuleRows(const pOut: string): TArray<string>;
    function FirstExampleOnly(const pCode: string): TC4Res;
    procedure Reindex;
    function OldTempFolders: Integer;
  public
    /// <summary>Copies and indexes the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>One finding per stale example, on the line of the comment that does not compile, with the message of the compiler.</summary>
    [Test] procedure StaleExamplesOnly;
    /// <summary>OFF: a plain run neither reports nor compiles; lint of one file does not compile either; --enable and a rule list switch it on.</summary>
    [Test] procedure OnlyWhenAsked;
    /// <summary>Without a compiler, and without a project: no finding, and the run says why.</summary>
    [Test] procedure SkippedWithTheReason;
    /// <summary>A unit that does not compile itself is no fault of its examples; the examples of the other units are checked.</summary>
    [Test] procedure BrokenUnitIsNamed;
    /// <summary>A unit that changed after it was indexed is not checked against old line numbers.</summary>
    [Test] procedure ChangedUnitIsNamed;
    /// <summary>document --check-examples: rows, counts, exit code, scope, JSON; no source file is written.</summary>
    [Test] procedure DocumentFlag;
    /// <summary>document --check-examples with a flag that writes, or without a scope: exit 2.</summary>
    [Test] procedure DocumentRefusals;
    /// <summary>The ways an example can be written: each compiles in the way it is meant.</summary>
    [Test] procedure Forms;
    /// <summary>What does not compile in any way is reported where it stands: missing end, unknown unit, ellipsis.</summary>
    [Test] procedure WrongForms;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows;

const
  RULE = 'doc-example-does-not-compile';
  SHELF = 'parts\uShelf.pas';
  STALE_ADD = 'Shelf.Add(''box'', 2); // STALE';
  STALE_SHOW = 'Show(Names); // STALE';

procedure TDLDocExamplesTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v290docex29');
  FFx.CopyFixture('tests\lint-project\v290-doc-example');
  Reindex;
end;

procedure TDLDocExamplesTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLDocExamplesTest.Reindex;
begin
  var Res:= FFx.IndexProj(FFx.P('Stock.dproj'), FFx.P('s.sqlite'), []);
  Assert.AreEqual(0, Res.Code, Res.Out);
end;

function TDLDocExamplesTest.Lint(const pMore: TArray<string>): TC4Res;
begin
  Result:= FFx.Run(TArray<string>.Create('lint-all', '--db', FFx.P('s.sqlite')) + pMore);
end;

function TDLDocExamplesTest.Check(const pMore: TArray<string>): TC4Res;
begin
  Result:= FFx.Run(TArray<string>.Create('document', '--check-examples', '--db', FFx.P('s.sqlite')) + pMore);
end;

function TDLDocExamplesTest.LineOf(const pUnit, pText: string): Integer;
begin
  var Lines:= FFx.Text(pUnit).Replace(#13, '').Split([#10]);
  for var I:= 0 to High(Lines) do
    if Lines[I].Contains(pText) then
      Exit(I + 1);
  Result:= 0;
end;

function TDLDocExamplesTest.RuleRows(const pOut: string): TArray<string>;
begin
  Result:= [];
  for var Line in pOut.Replace(#13, '').Split([#10]) do
    if Line.Contains('] ' + RULE + ': ') then
      Result:= Result + [Line];
end;

{ the work folders of a check that this machine still holds }
function TDLDocExamplesTest.OldTempFolders: Integer;
begin
  Result:= Length(TDirectory.GetDirectories(TPath.GetTempPath, 'draglint_example_*'));  // dl-hyg:ok reads the folder names only; the engine makes and deletes them there
end;

procedure TDLDocExamplesTest.StaleExamplesOnly;
begin
  var Folders:= OldTempFolders;
  var Res:= Lint(['--project', FFx.P('Stock.dproj'), '--rule', RULE]);
  var Rows:= RuleRows(Res.Out);
  Assert.AreEqual<Integer>(2, Length(Rows), Res.Out);
  var Both:= string.Join(#10, Rows);
  Assert.Contains(Both, Format('uShelf.pas:%d:', [LineOf(SHELF, STALE_ADD)]));
  Assert.Contains(Both, 'E2003 Undeclared identifier: ''Add''');
  Assert.Contains(Both, '''Put''');
  Assert.Contains(Both, Format('uShelf.pas:%d:', [LineOf(SHELF, STALE_SHOW)]));
  Assert.Contains(Both, 'E2010 Incompatible types');
  Assert.Contains(Both, '[warning]');
  Assert.IsTrue(OldTempFolders <= Folders, 'the work folder stays');
  { the index is enough to find the project }
  Assert.AreEqual<Integer>(2, Length(RuleRows(Lint(['--rule', RULE]).Out)), 'without --project');
end;

procedure TDLDocExamplesTest.OnlyWhenAsked;
begin
  var Res:= Lint(['--project', FFx.P('Stock.dproj')]);
  Assert.AreEqual<Integer>(0, Length(RuleRows(Res.Out)), Res.Out);
  Assert.DoesNotContain(Res.Out, RULE);
  Res:= FFx.Run(['lint', FFx.P(SHELF), '--db', FFx.P('s.sqlite'), '--rule', RULE]);
  Assert.AreEqual<Integer>(0, Length(RuleRows(Res.Out)), Res.Out);
  Assert.Contains(Res.Out, 'lint-all', 'lint of one file says where the rule runs');
  Res:= Lint(['--project', FFx.P('Stock.dproj'), '--enable', RULE]);
  Assert.AreEqual<Integer>(2, Length(RuleRows(Res.Out)), Res.Out);
  Res:= Lint(['--project', FFx.P('Stock.dproj'), '--rule', 'bare-except,' + RULE]);
  Assert.AreEqual<Integer>(2, Length(RuleRows(Res.Out)), Res.Out);
end;

procedure TDLDocExamplesTest.SkippedWithTheReason;
begin
  var Saved:= GetEnvironmentVariable('BDS');
  SetEnvironmentVariable('BDS', PChar(FFx.P('no studio')));
  try
    var Res:= Lint(['--project', FFx.P('Stock.dproj'), '--rule', RULE]);
    Assert.AreEqual<Integer>(0, Length(RuleRows(Res.Out)), Res.Out);
    Assert.Contains(Res.Out, RULE + ' not run');
    Assert.Contains(Res.Out, 'no Delphi compiler');
    Res:= Check(['--project', FFx.P('Stock.dproj')]);
    Assert.AreEqual(2, Res.Code, Res.Out);
    Assert.Contains(Res.Out, 'no Delphi compiler');
  finally
    if Saved = '' then
      SetEnvironmentVariable('BDS', nil)
    else
      SetEnvironmentVariable('BDS', PChar(Saved));
  end;
  { a folder index belongs to no project }
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('parts'), '--db', FFx.P('f.sqlite')]).Code);
  var Res:= FFx.Run(['lint-all', '--db', FFx.P('f.sqlite'), '--rule', RULE]);
  Assert.AreEqual<Integer>(0, Length(RuleRows(Res.Out)), Res.Out);
  Assert.Contains(Res.Out, RULE + ' not run');
  Assert.Contains(Res.Out, '--project');
end;

procedure TDLDocExamplesTest.BrokenUnitIsNamed;
begin
  FFx.Put(SHELF, FFx.Text(SHELF).Replace('Inc(FCount, APieces);', 'Inc(FCoumt, APieces);'));
  FFx.Put('parts\uCount.pas', FFx.Text('parts\uCount.pas').Replace('NextNumber(1)', 'NextNumbr(1)'));
  Reindex;
  var Res:= Lint(['--project', FFx.P('Stock.dproj'), '--rule', RULE]);
  var Rows:= RuleRows(Res.Out);
  Assert.AreEqual<Integer>(1, Length(Rows), Res.Out);
  Assert.Contains(Rows[0], 'uCount.pas');
  Assert.Contains(Res.Out, 'uShelf.pas');
  Assert.Contains(Res.Out, 'FCoumt');
end;

procedure TDLDocExamplesTest.ChangedUnitIsNamed;
begin
  FFx.Put(SHELF, '// a new first line'#13#10 + FFx.Text(SHELF));
  var Res:= Check(['--project', FFx.P('Stock.dproj')]);
  Assert.AreEqual<Integer>(0, Length(RuleRows(Res.Out)), Res.Out);
  Assert.Contains(Res.Out, 'uShelf.pas');
  Assert.Contains(Res.Out, 'changed after it was indexed');
  Assert.AreEqual(1, Res.Code, 'not everything was checked');
end;

procedure TDLDocExamplesTest.DocumentFlag;
begin
  var Before:= FFx.Text(SHELF);
  var Res:= Check(['--project', FFx.P('Stock.dproj')]);
  Assert.AreEqual(1, Res.Code, Res.Out);
  Assert.AreEqual<Integer>(2, Length(RuleRows(Res.Out)), Res.Out);
  Assert.Contains(Res.Out, '7 example(s) checked, 2 do not compile');
  Res:= Check(['--unit', FFx.P('parts\uCount.pas')]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(Res.Out, '1 example(s) checked, 0 do not compile');
  Res:= Check(['--qname', 'uShelf.TShelf.Put']);
  Assert.AreEqual(1, Res.Code, Res.Out);
  Assert.Contains(Res.Out, '1 example(s) checked, 1 do not compile');
  Res:= Check(['--unit', FFx.P(SHELF), '--json']);
  Assert.AreEqual(1, Res.Code, Res.Out);
  var Doc:= TJSONObject.ParseJSONValue(Res.Out.Substring(Res.Out.IndexOf('{'))) as TJSONObject;
  try
    Assert.AreEqual(6, Doc.GetValue<Integer>('checked'));
    Assert.AreEqual(2, (Doc.GetValue('findings') as TJSONArray).Count);
    Assert.AreEqual(LineOf(SHELF, STALE_ADD), Doc.GetValue<Integer>('findings[0].start_line'));
    Assert.AreEqual(0, (Doc.GetValue('not_checked') as TJSONArray).Count);
  finally
    Doc.Free;
  end;
  Assert.AreEqual(Before, FFx.Text(SHELF));
end;

procedure TDLDocExamplesTest.DocumentRefusals;
begin
  for var Bad in TArray<string>.Create('--apply', '--strip', '--stubs', '--only-stale') do
  begin
    var Res:= Check(['--unit', FFx.P(SHELF), Bad]);
    Assert.AreEqual(2, Res.Code, Bad + ': ' + Res.Out);
    Assert.Contains(Res.Out, Bad);
  end;
  Assert.AreEqual(2, Check([]).Code, 'no scope');
  Assert.AreEqual(1, Check(['--qname', 'uShelf.TShelf.Gone']).Code, 'no such symbol');
  Assert.AreEqual(2, Check(['--unit', FFx.P('parts\uNone.pas')]).Code, 'no such unit');
end;

{ uCount with one example of that text }
function TDLDocExamplesTest.FirstExampleOnly(const pCode: string): TC4Res;
begin
  FFx.Put('parts\uCount.pas', 'unit uCount;'#13#10#13#10'interface'#13#10#13#10'/// <summary>One.</summary>'#13#10'/// <code checked="true">'#13#10'/// ' +
    pCode.Replace(#10, #13#10'/// ') + #13#10'/// </code>'#13#10'function NextNumber(AValue: Integer): Integer;'#13#10#13#10 +
    'implementation'#13#10#13#10'function NextNumber(AValue: Integer): Integer;'#13#10'begin'#13#10'  Result := AValue + 1;'#13#10'end;'#13#10#13#10'end.'#13#10);
  Reindex;
  Result:= Check(['--unit', FFx.P('parts\uCount.pas')]);
end;

procedure TDLDocExamplesTest.Forms;
begin
  for var Code in TArray<string>.Create(
    'NextNumber(1)',
    '(TObject.Create).Free;', { no word stands first }
    '; { nothing but an empty statement }',
    'begin'#10'  NextNumber(1)'#10'end',
    'const'#10'  TWO = 2;'#10'begin'#10'  NextNumber(TWO);'#10'end;',
    'const TWO = 2;'#10'NextNumber(TWO);',
    'procedure Once;'#10'begin'#10'  NextNumber(1);'#10'end;',
    'procedure Once;'#10'begin'#10'  NextNumber(1);'#10'end;'#10#10'begin'#10'  Once;'#10'end.',
    'type'#10'  TPair = record A, B: Integer; end;'#10'var'#10'  P: TPair;'#10'begin'#10'  P.A := NextNumber(1);'#10'end;',
    'uses System.SysUtils;'#10'var F: TFunc&lt;Integer&gt; := function: Integer begin Result := NextNumber(1); end;',
    'uses uCount, System.SysUtils; // both'#10'Writeln(IntToStr(uCount.NextNumber(1)));',
    '<![CDATA[if NextNumber(1) < 3 then Writeln(''<b>'');]]>') do
  begin
    var Res:= FirstExampleOnly(Code);
    Assert.AreEqual(0, Res.Code, Code + #13#10 + Res.Out);
    Assert.Contains(Res.Out, '1 example(s) checked, 0 do not compile', Code);
  end;
end;

procedure TDLDocExamplesTest.WrongForms;
begin
  var Res:= FirstExampleOnly('begin'#10'  NextNumber(1);');
  Assert.AreEqual(1, Res.Code, Res.Out);
  Assert.AreEqual<Integer>(1, Length(RuleRows(Res.Out)), Res.Out);
  Res:= FirstExampleOnly('uses No.Such.Place;'#10'NextNumber(1);');
  Assert.AreEqual(1, Res.Code, Res.Out);
  Assert.Contains(Res.Out, 'uCount.pas:7:');
  Assert.Contains(Res.Out, 'No.Such.Place');
  Res:= FirstExampleOnly('NextNumber(...);');
  Assert.AreEqual(1, Res.Code, Res.Out);
  Assert.Contains(Res.Out, 'uCount.pas:7:');
  { a whole program is said, not judged }
  Res:= FirstExampleOnly('program Demo;'#10'begin'#10'end.');
  Assert.AreEqual<Integer>(0, Length(RuleRows(Res.Out)), Res.Out);
  Assert.Contains(Res.Out, 'whole program');
end;

// positive-control: doc-example-does-not-compile
initialization
  TDUnitX.RegisterTestFixture(TDLDocExamplesTest);

end.