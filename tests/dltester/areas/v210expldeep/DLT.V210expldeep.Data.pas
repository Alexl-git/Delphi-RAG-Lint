unit DLT.V210expldeep.Data;

/// <summary>What the explorer reads for the routine level and for the colours: --json of the small shop project.</summary>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Routines, calls and measures in the data of the explorer verb.</summary>
  [TestFixture]
  [Category('v210expldeep')]
  TDLExplorerDeepDataTest = class
  strict private
    FFx: TT4e7Fx;
    FDoc: TJSONValue;
    procedure Read(const pExtra: array of string);
    function Place(const pName: string): Integer;
    function Routine(const pName: string): TJSONValue;
    function CallsOf(const pName: string): string;
    function Measure(const pUnit, pName: string): Integer;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A routine names its class, line, body and decision points, and the own routines it certainly calls; routines that only share
    /// the name Create are not linked.</summary>
    [Test] procedure RoutinesHoldCertainCalls;
    /// <summary>An inner routine and one of a record keep the outer name; a declaration without body has no decision points.</summary>
    [Test] procedure NamesOutsideClasses;
    /// <summary>Lines, routines and complex routines (more than ten decision points) of a unit.</summary>
    [Test] procedure SizeAndComplexity;
    /// <summary>--findings counts by path, then by a file name that is the only one; notes of the run and foreign files do not count; without
    /// the flag there is no number.</summary>
    [Test] procedure FindingsAreCounted;
    /// <summary>A missing or a wrong findings file and a wrong revision end with exit 2 and no page.</summary>
    [Test] procedure WrongInputIsRefused;
    /// <summary>Imported coverage is added up for each unit; a unit that the report does not know has 0 counted lines.</summary>
    [Test] procedure CoverageIsAddedUp;
    /// <summary>--changes-since counts the commits that touched a unit.</summary>
    [Test] procedure ChangesAreCounted;
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.Explframe.Fixture;

const
  GIT_LIMIT_MS = 60000;

procedure TDLExplorerDeepDataTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210expldeep');
  FFx.CopyFixture('tests\fixtures\explorer', 'src');
end;

procedure TDLExplorerDeepDataTest.TearDown;
begin
  FreeAndNil(FDoc);
  FFx.Free;
end;

procedure TDLExplorerDeepDataTest.Read(const pExtra: array of string);
begin
  TExplorerFixture.Reindex(FFx, FFx.Db);
  var Args: TArray<string>:= ['explorer', '--db', FFx.Db, '--json', '--output', FFx.P('shop.json')];
  for var Extra in pExtra do
    Args:= Args + [Extra];
  var Res:= FFx.Run(Args);
  Assert.AreEqual(0, Res.Code, 'explorer: ' + Res.Out);
  FreeAndNil(FDoc);
  FDoc:= TJSONObject.ParseJSONValue(FFx.Text('shop.json'));
  Assert.IsNotNull(FDoc.FindValue('routines'), 'the data has routines');
end;

{ 'Unit.Class.Name', or 'Unit.Name' outside classes }
function TDLExplorerDeepDataTest.Place(const pName: string): Integer;
begin
  var All:= FDoc.GetValue<TJSONArray>('routines');
  for var I:= 0 to All.Count - 1 do
  begin
    var Owner:= FDoc.FindValue('units[' + All[I].GetValue<string>('unit') + ']');
    var Name:= Owner.GetValue<string>('name') + '.';
    if All[I].GetValue<Integer>('class') >= 0 then
      Name:= Name + Owner.GetValue<string>('classes[' + All[I].GetValue<string>('class') + '].name') + '.';
    if Name + All[I].GetValue<string>('name') = pName then
      Exit(I);
  end;
  Assert.Fail('no routine ' + pName);
  Result:= -1;
end;

function TDLExplorerDeepDataTest.Routine(const pName: string): TJSONValue;
begin
  Result:= FDoc.FindValue('routines[' + IntToStr(Place(pName)) + ']');
end;

function TDLExplorerDeepDataTest.CallsOf(const pName: string): string;
begin
  Result:= Routine(pName).FindValue('calls').ToJSON;
end;

function TDLExplorerDeepDataTest.Measure(const pUnit, pName: string): Integer;
begin
  for var U in FDoc.GetValue<TJSONArray>('units') do
    if U.GetValue<string>('name') = pUnit then
      Exit(U.GetValue<Integer>('measures.' + pName, -1));
  Assert.Fail('no unit ' + pUnit);
  Result:= -1;
end;

procedure TDLExplorerDeepDataTest.RoutinesHoldCertainCalls;
begin
  Read([]);
  var Add:= Routine('Shop.Orders.TOrderBook.Add');
  Assert.AreEqual(3, Add.GetValue<Integer>('decisionPoints'), 'three ifs');
  Assert.AreEqual(30, Add.GetValue<Integer>('line'), 'line of the body');
  Assert.IsTrue(Add.GetValue<Integer>('bodyLines') >= 10, 'lines of the body');
  Assert.AreEqual(Format('[%d,%d]', [Place('Shop.Prices.PriceOf'), Place('Shop.Stock.TStockList.Take')]), CallsOf('Shop.Orders.TOrderBook.Add'));
  Assert.AreEqual(Format('[%d]', [Place('Shop.Tables.SavePieces')]), CallsOf('Shop.Stock.TStockList.Take'));
  Assert.AreEqual('[]', CallsOf('Shop.Orders.TOrderBook.Create'), 'Create of another class is not its call');
end;

procedure TDLExplorerDeepDataTest.NamesOutsideClasses;
begin
  FFx.Put('src\Shop.Types.pas', 'unit Shop.Types;'#10'interface'#10'type'#10'  TPieces = type Integer;'#10'  TSpot = record'#10'    X: Integer;'#10 +
    '    procedure Shift;'#10'  end;'#10'  IBox = interface'#10'    procedure Open;'#10'  end;'#10'procedure Load;'#10'implementation'#10 +
    'procedure TSpot.Shift;'#10'begin'#10'  Inc(X);'#10'end;'#10'procedure Load;'#10'  procedure Part;'#10'  begin'#10'  end;'#10'begin'#10'  Part;'#10'end;'#10'end.'#10);
  Read([]);
  Assert.AreEqual(-1, Routine('Shop.Types.TSpot.Shift').GetValue<Integer>('class'), 'a record is not in the list of classes');
  Assert.AreEqual(Format('[%d]', [Place('Shop.Types.Load.Part')]), CallsOf('Shop.Types.Load'), 'the inner routine');
  Assert.AreEqual(0, Routine('Shop.Types.IBox.Open').GetValue<Integer>('class'), 'a method of the interface');
  Assert.AreEqual(-1, Routine('Shop.Types.IBox.Open').GetValue<Integer>('decisionPoints'), 'no body');
  Assert.AreEqual(0, Routine('Shop.Types.Load').GetValue<Integer>('decisionPoints'), 'control: a body without an if');
end;

procedure TDLExplorerDeepDataTest.SizeAndComplexity;

  function WithIfs(pCount: Integer): string;
  begin
    Result:= 'unit Shop.Types;'#10'interface'#10'type'#10'  TPieces = type Integer;'#10'procedure Sort(A: Integer);'#10'implementation'#10'procedure Sort(A: Integer);'#10'begin'#10;
    for var I:= 1 to pCount do
      Result:= Result + '  if A = ' + IntToStr(I) + ' then Exit;'#10;
    Result:= Result + 'end;'#10'end.'#10;
  end;

begin
  FFx.Put('src\Shop.Types.pas', WithIfs(10));
  Read([]);
  Assert.AreEqual(20, Measure('Shop.Types', 'lines'));
  Assert.AreEqual(1, Measure('Shop.Types', 'routines'));
  Assert.AreEqual(0, Measure('Shop.Types', 'complexRoutines'), 'ten are not many');
  FFx.Put('src\Shop.Types.pas', WithIfs(11));
  Read([]);
  Assert.AreEqual(1, Measure('Shop.Types', 'complexRoutines'), 'eleven are');
end;

procedure TDLExplorerDeepDataTest.FindingsAreCounted;

  function Finding(const pRule, pPath: string): string;
  begin
    Result:= '{"rule":"' + pRule + '","severity":"warning","file_path":"' + pPath.Replace('\', '\\') + '","start_line":3,"message":"m"}';
  end;

begin
  FFx.Put('lint.json', '[' + string.Join(',', [Finding('a', FFx.P('src\core\Shop.Stock.pas')), Finding('b', 'D:\elsewhere\shop.stock.pas'),
    Finding('a', 'D:\elsewhere\Other.pas'), Finding('library-rules-not-run', '')]) + ']');
  Read(['--findings', FFx.P('lint.json')]);
  Assert.AreEqual(2, Measure('Shop.Stock', 'findings'), 'by path and by name');
  Assert.AreEqual(0, Measure('Shop.Orders', 'findings'));
  Assert.Contains(FFx.Run(['explorer', '--db', FFx.Db, '--output', FFx.P('p.html'), '--findings', FFx.P('lint.json')]).Out, '1 findings belong to files');
  Assert.Contains(FFx.Text('p.html'), '<option value="findings">');
  Read([]);
  Assert.AreEqual(-1, Measure('Shop.Stock', 'findings'), 'not read, not shown');
end;

procedure TDLExplorerDeepDataTest.WrongInputIsRefused;

  procedure Refused(const pFlag, pValue, pWhy: string);
  begin
    var Res:= FFx.Run(['explorer', '--db', FFx.Db, '--output', FFx.P('no.html'), pFlag, pValue]);
    Assert.AreEqual(2, Res.Code, pFlag + ' ' + pValue + ': ' + Res.Out);
    Assert.Contains(Res.Out, pWhy);
    Assert.IsFalse(FileExists(FFx.P('no.html')), 'nothing is written');
  end;

begin
  Read([]);
  FFx.Put('wrong.json', '{"rule":"a"}');
  Refused('--findings', FFx.P('none.json'), 'no findings file at');
  Refused('--findings', FFx.P('wrong.json'), 'lint-all');
  TDLProcess.Run('git.exe', ['init', '-q'], FFx.P('src'), GIT_LIMIT_MS);
  Refused('--changes-since', 'no-such-revision', 'cannot count changes');
end;

procedure TDLExplorerDeepDataTest.CoverageIsAddedUp;
begin
  Read([]);
  Assert.AreEqual(-1, Measure('Shop.Orders', 'coverLines'), 'control: nothing imported');
  FFx.Put('cover.xml', '<coverage><packages><package name="p"><classes><class name="TOrderBook" filename="Shop.Orders.pas"><methods>' +
    '<method name="Add"><lines><line number="31" hits="1"/><line number="32" hits="0"/><line number="33" hits="2"/></lines></method>' +
    '<method name="Create"><lines><line number="26" hits="0"/></lines></method></methods></class></classes></package></packages></coverage>');
  var Res:= FFx.Run(['import-coverage', '--in', FFx.P('cover.xml'), '--db', FFx.Db]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Read([]);
  Assert.AreEqual(4, Measure('Shop.Orders', 'coverLines'), Res.Out);
  Assert.AreEqual(2, Measure('Shop.Orders', 'coveredLines'));
  Assert.AreEqual(0, Measure('Shop.Stock', 'coverLines'), 'not in the report');
end;

procedure TDLExplorerDeepDataTest.ChangesAreCounted;

  procedure Git(const pArgs: TArray<string>);
  begin
    var Args: TArray<string>:= ['-c', 'user.name=t', '-c', 'user.email=t@example.org', '-c', 'core.autocrlf=false'];
    Args:= Args + pArgs;
    var Res:= TDLProcess.Run('git.exe', Args, FFx.P('src'), GIT_LIMIT_MS);
    Assert.AreEqual(0, Integer(Res.ExitCode), 'git ' + string.Join(' ', pArgs) + ': ' + Res.Both);
  end;

begin
  Git(['init', '-q']);
  Git(['add', '.']);
  Git(['commit', '-q', '-m', 'first']);
  Git(['tag', 'start']);
  for var I:= 1 to 2 do
  begin
    FFx.Put('src\core\Shop.Prices.pas', FFx.Text('src\core\Shop.Prices.pas') + #10'{ ' + IntToStr(I) + ' }'#10);
    Git(['commit', '-q', '-a', '-m', 'more']);
  end;
  Read(['--changes-since', 'start']);
  Assert.AreEqual(2, Measure('Shop.Prices', 'changes'));
  Assert.AreEqual(0, Measure('Shop.Orders', 'changes'), 'the first commit is before the start');
  Assert.AreEqual('start', FDoc.GetValue<string>('changesSince'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerDeepDataTest);

end.