unit DLT.V270docsite27.DocCoverage;

/// <summary>`doc-coverage`: the numbers per unit and in total, the baseline, the revision gate and the refusals.</summary>
/// <remarks>The project is written by the test into a scratch folder with a real git repository.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The verb over a project of two units.</summary>
  [TestFixture]
  [Category('v270docsite27')]
  TDLDocCoverageTest = class
  strict private
    FFx: TT4e7Fx;
    procedure Reindex;
    function Coverage(const pArgs: array of string): TC4Res;
    function Json(const pArgs: array of string): TJSONObject;
    procedure Commit;
    procedure AddMethod(const pName, pDoc: string);
  public
    /// <summary>Writes and indexes the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Per unit and total: own text, generated text only, no comment. A private method, an override, a routine of the
    /// implementation section and the getter of a documented property are not asked for; an override that has a comment
    /// counts.</summary>
    [Test] procedure CountsPerUnitAndInTotal;
    /// <summary>--missing lists the declarations; the untouched template and a facts block are no documentation.</summary>
    [Test] procedure MissingListsNames;
    /// <summary>--unit narrows, an unknown unit is refused with exit 2.</summary>
    [Test] procedure OneUnit;
    /// <summary>Only the project's own code counts: a unit outside the folder of the project is left out, and a note says
    /// so.</summary>
    [Test] procedure ForeignUnitsAreNotCounted;
    /// <summary>--fail-under: at the limit passes, just under it exits 1.</summary>
    [Test] procedure FailUnder;
    /// <summary>With a baseline old debt passes; a new method without a comment fails and is named; with a comment it
    /// passes. A second overload of an old name is new too.</summary>
    [Test] procedure BaselineFailsOnNewOnly;
    /// <summary>With a revision only declarations on changed lines count.</summary>
    [Test] procedure RevisionFailsOnNewOnly;
    /// <summary>No index, a missing baseline, a file that is none, an unknown revision, a bad number: exit 2; an unknown flag:
    /// exit 3.</summary>
    [Test] procedure Refusals;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit;

const
  VERB = 'doc-coverage';
  UNIT_A = 'src\uAlpha.pas';
  EXIT_GATE = 1;
  EXIT_REFUSED = 2;
  EXIT_UNKNOWN_FLAG = 3;
  ALPHA =
    'unit uAlpha;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  /// <summary>An order.</summary>'#13#10 +
    '  TAlpha = class'#13#10 +
    '  private'#13#10 +
    '    FTotal: Integer;'#13#10 +
    '    procedure Hidden;'#13#10 +
    '  public'#13#10 +
    '    /// <summary>Posts it.</summary>'#13#10 +
    '    procedure Post;'#13#10 +
    '    procedure Bare;'#13#10 +
    '    /// <summary>Summary here ...</summary>'#13#10 +
    '    procedure Template;'#13#10 +
    '    /// <remarks>'#13#10 +
    '    /// <!-- drag-lint:auto BEGIN -->'#13#10 +
    '    /// <para>Called from: nobody</para>'#13#10 +
    '    /// <!-- drag-lint:auto END -->'#13#10 +
    '    /// </remarks>'#13#10 +
    '    procedure Facts;'#13#10 +
    '    function GetTotal: Integer;'#13#10 +
    '    function ToString: string; override;'#13#10 +
    '    /// <summary>Compares the numbers.</summary>'#13#10 +
    '    function Equals(Obj: TObject): Boolean; override;'#13#10 +
    '    /// <summary>The sum.</summary>'#13#10 +
    '    property Total: Integer read GetTotal;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure Helper;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TAlpha.Hidden;'#13#10'begin'#13#10'  Helper;'#13#10'end;'#13#10 +
    'procedure TAlpha.Post;'#13#10'begin'#13#10'  Hidden;'#13#10'end;'#13#10 +
    'procedure TAlpha.Bare;'#13#10'begin'#13#10'  FTotal:= 0;'#13#10'end;'#13#10 +
    'procedure TAlpha.Template;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TAlpha.Facts;'#13#10'begin'#13#10'end;'#13#10 +
    'function TAlpha.GetTotal: Integer;'#13#10'begin'#13#10'  Result:= FTotal;'#13#10'end;'#13#10 +
    'function TAlpha.ToString: string;'#13#10'begin'#13#10'  Result:= '''';'#13#10'end;'#13#10 +
    'function TAlpha.Equals(Obj: TObject): Boolean;'#13#10'begin'#13#10'  Result:= Obj = Self;'#13#10'end;'#13#10 +
    'end.'#13#10;
  BETA =
    'unit uBeta;'#13#10 +
    'interface'#13#10 +
    '/// <summary>Adds.</summary>'#13#10 +
    'function Add(A, B: Integer): Integer;'#13#10 +
    'implementation'#13#10 +
    'function Add(A, B: Integer): Integer;'#13#10'begin'#13#10'  Result:= A + B;'#13#10'end;'#13#10 +
    'end.'#13#10;

procedure TDLDocCoverageTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v270doccov');
  FFx.Put(UNIT_A, ALPHA);
  FFx.Put('src\uBeta.pas', BETA);
  Reindex;
end;

procedure TDLDocCoverageTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLDocCoverageTest.Reindex;
begin
  var Res:= FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]);
  Assert.AreEqual(0, Res.Code, 'index: ' + Res.Out);
end;

function TDLDocCoverageTest.Coverage(const pArgs: array of string): TC4Res;
begin
  var Args: TArray<string>:= [VERB, '--db', FFx.Db];
  for var A in pArgs do
    Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

function TDLDocCoverageTest.Json(const pArgs: array of string): TJSONObject;
begin
  var Args: TArray<string>:= ['--json'];
  for var A in pArgs do
    Args:= Args + [A];
  var Res:= Coverage(Args);
  Result:= TJSONObject.ParseJSONValue(Res.Out) as TJSONObject;
  Assert.IsNotNull(Result, 'a JSON object: ' + Res.Out);
end;

procedure TDLDocCoverageTest.Commit;
begin
  TTwinKit.Tool(FFx.Work, 'git', ['init', '-q']);
  TTwinKit.Tool(FFx.Work, 'git', ['config', 'user.name', 'cg']);
  TTwinKit.Tool(FFx.Work, 'git', ['config', 'user.email', 'cg@example.invalid']);
  TTwinKit.Tool(FFx.Work, 'git', ['config', 'core.autocrlf', 'false']);
  TTwinKit.Tool(FFx.Work, 'git', ['config', 'commit.gpgsign', 'false']);
  TTwinKit.Tool(FFx.Work, 'git', ['add', '--', 'src']);
  TTwinKit.Tool(FFx.Work, 'git', ['commit', '-q', '-m', 'base']);
end;

{ a new public method of TAlpha, in front of Bare }
procedure TDLDocCoverageTest.AddMethod(const pName, pDoc: string);
begin
  var Text:= TFile.ReadAllText(FFx.P(UNIT_A));
  Text:= Text.Replace('    procedure Bare;'#13#10, pDoc + '    ' + pName + #13#10'    procedure Bare;'#13#10);
  Text:= Text.Replace('procedure TAlpha.Bare;', pName.Replace('procedure ', 'procedure TAlpha.').Replace(' overload;', '') +
    #13#10'begin'#13#10'end;'#13#10'procedure TAlpha.Bare;');
  TFile.WriteAllText(FFx.P(UNIT_A), Text);
  Reindex;
end;

procedure TDLDocCoverageTest.CountsPerUnitAndInTotal;
begin
  var Res:= Json([]);
  try
    Assert.AreEqual('{"documented":5,"generated_only":2,"none":1,"total":8,"percent":62.5,"units":[' +
      '{"unit":"uAlpha","documented":4,"generated_only":2,"none":1,"total":7,"percent":57.1},' +
      '{"unit":"uBeta","documented":1,"generated_only":0,"none":0,"total":1,"percent":100.0}],"files_outside_own_roots":0,"stale_files":0}', Res.ToJSON);
  finally
    Res.Free;
  end;
  var Text:= Coverage([]);
  Assert.AreEqual(0, Text.Code);
  Assert.Contains(Text.Out, 'total: 5 of 8 public declaration(s) documented, 62.5%; 2 with generated text only, 1 with no comment');
  Text:= Coverage(['--under', '60']);
  Assert.Contains(Text.Out, 'uAlpha ');
  Assert.DoesNotContain(Text.Out, 'uBeta ');
end;

procedure TDLDocCoverageTest.MissingListsNames;
begin
  var Res:= Json(['--missing']);
  try
    var Names:= '';
    for var Row in Res.GetValue<TJSONArray>('missing') do
      Names:= Names + Format('%s:%d:%s ', [Row.GetValue<string>('name'), Row.GetValue<Integer>('line'), Row.GetValue<string>('doc')]);
    Assert.AreEqual('uAlpha.TAlpha.Bare:12:none uAlpha.TAlpha.Template:14:generated uAlpha.TAlpha.Facts:20:generated ', Names);
  finally
    Res.Free;
  end;
end;

procedure TDLDocCoverageTest.OneUnit;
begin
  var Res:= Coverage(['--unit', 'ubeta']);
  Assert.AreEqual(0, Res.Code);
  Assert.Contains(Res.Out, 'total: 1 of 1 ');
  Res:= Coverage(['--unit', 'uGamma']);
  Assert.AreEqual(EXIT_REFUSED, Res.Code);
  Assert.Contains(Res.Out, 'no unit uGamma');
end;

procedure TDLDocCoverageTest.ForeignUnitsAreNotCounted;
begin
  FFx.Put('lib\uGamma.pas', BETA.Replace('uBeta', 'uGamma'));
  var Home:= FFx.P('src\_D-RAG\p.sqlite');
  ForceDirectories(ExtractFileDir(Home));
  for var Dir in ['src', 'lib'] do
  begin
    var Indexed:= FFx.Run(['index', FFx.P(Dir), '--db', Home]);
    Assert.AreEqual(0, Indexed.Code, Indexed.Out);
  end;
  var Res:= FFx.Run([VERB, '--db', Home]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(Res.Out, 'uBeta ');
  Assert.DoesNotContain(Res.Out, 'uGamma ');
  Assert.Contains(Res.Out, 'note: 1 file(s) outside the own roots');
end;

procedure TDLDocCoverageTest.FailUnder;
begin
  var Res:= Coverage(['--fail-under', '62.5']);
  Assert.AreEqual(0, Res.Code);
  Assert.Contains(Res.Out, 'gate passed');
  Res:= Coverage(['--fail-under', '62.6']);
  Assert.AreEqual(EXIT_GATE, Res.Code);
  Assert.Contains(Res.Out, 'gate FAILED: 62.5% is under 62.6%');
end;

procedure TDLDocCoverageTest.BaselineFailsOnNewOnly;
begin
  var Base:= FFx.P('doc-baseline.json');
  var Res:= Coverage(['--write-baseline', Base]);
  Assert.AreEqual(0, Res.Code);
  Assert.Contains(Res.Out, 'baseline: 3 declaration(s)');
  Assert.AreEqual(0, Coverage(['--baseline', Base]).Code, 'old debt passes');
  AddMethod('procedure Good;', '    /// <summary>Does good.</summary>'#13#10);
  Assert.AreEqual(0, Coverage(['--baseline', Base]).Code, 'a new documented method passes');
  AddMethod('procedure Fresh;', '');
  Res:= Coverage(['--baseline', Base]);
  Assert.AreEqual(EXIT_GATE, Res.Code);
  Assert.Contains(Res.Out, 'method uAlpha.TAlpha.Fresh');
  Assert.Contains(Res.Out, 'gate FAILED: 1 new declaration(s) without documentation');
  Assert.AreEqual(0, Coverage(['--write-baseline', Base]).Code);
  AddMethod('procedure Fresh(A: Integer); overload;', '');
  Assert.AreEqual(EXIT_GATE, Coverage(['--baseline', Base]).Code, 'a second Fresh is new');
end;

procedure TDLDocCoverageTest.RevisionFailsOnNewOnly;
begin
  Commit;
  var Res:= Coverage(['--changed-since', 'HEAD']);
  Assert.AreEqual(0, Res.Code, Res.Out);
  AddMethod('procedure Good;', '    /// <summary>Does good.</summary>'#13#10);
  Assert.AreEqual(0, Coverage(['--changed-since', 'HEAD']).Code, 'a new documented method passes');
  AddMethod('procedure Fresh;', '');
  var J:= Json(['--changed-since', 'HEAD']);
  try
    Assert.AreEqual('false', J.GetValue('passed').ToJSON);
    var Fresh:= J.GetValue<TJSONArray>('new_undocumented');
    Assert.AreEqual<Integer>(1, Fresh.Count, Fresh.ToJSON);
    Assert.AreEqual('uAlpha.TAlpha.Fresh', Fresh[0].GetValue<string>('name'));
  finally
    J.Free;
  end;
end;

procedure TDLDocCoverageTest.Refusals;
begin
  Assert.AreEqual(EXIT_REFUSED, FFx.Run([VERB]).Code, 'no --db');
  Assert.AreEqual(EXIT_REFUSED, FFx.Run([VERB, '--db', FFx.P('no.sqlite')]).Code, 'no index');
  Assert.IsFalse(TFile.Exists(FFx.P('no.sqlite')), 'and none is made');
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--baseline', FFx.P('no.json')]).Code, 'no baseline');
  FFx.Put('other.json', '{"a": 1}');
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--baseline', FFx.P('other.json')]).Code, 'not a baseline');
  FFx.Put('other.json', 'text');
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--baseline', FFx.P('other.json')]).Code, 'no JSON');
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--fail-under', '101']).Code, 'a bad number');
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--unit']).Code, 'a flag without its value');
  Commit;
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--changed-since', 'nosuchrev']).Code, 'no such revision');
  Assert.AreEqual(EXIT_UNKNOWN_FLAG, Coverage(['--nosuch']).Code, 'an unknown flag');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDocCoverageTest);

end.
