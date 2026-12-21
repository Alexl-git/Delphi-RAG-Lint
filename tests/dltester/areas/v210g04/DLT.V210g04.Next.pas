unit DLT.V210g04.Next;

/// <summary>`drag-lint report`: "questions to ask next" (runnable drag-lint commands, no AI) and the key paths of the top
/// surprising pairs.</summary>
/// <remarks>The project: groups A and B of five units each (every unit uses the later ones) joined by one uses link
/// (A5 uses B1); Core with the routine Hub, called from twelve units C01..C12 (a god node); X and Y that use each other
/// (one cycle). pEmpty = two units that link to nothing. Category v210g04.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The G04 additions to the report.</summary>
  [TestFixture]
  [Category('v210g04')]
  TDLV210G04NextTest = class
  strict private
    FFx: TT4e7Fx;
    function Indexed(const pFolder: string; pEmpty: Boolean): string;
    function ReportText(const pDb: string; const pExtra: array of string): string;
    function ReportJson(const pDb: string): TJSONObject;
    function Tokens(const pCommand: string): TArray<string>;
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The text names the four kinds of question for this project, as drag-lint command lines.</summary>
    [Test] procedure TextListsTheQuestions;
    /// <summary>Every command of the JSON runs: ask with --resolve-only, the others as written (exit 0, or 1 for no path).</summary>
    [Test] procedure EveryCommandRuns;
    /// <summary>The key path of the one bridge is the link itself, text and JSON agree.</summary>
    [Test] procedure KeyPathOfTheBridge;
    /// <summary>Positive control: a project with nothing to ask has neither section, text or JSON.</summary>
    [Test] procedure NothingToAskNoSection;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  GROUP_SIZE = 5;
  CALLERS = 12;

function UnitText(const pName: string; const pUses: TArray<string>; const pBody: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10;
  if pUses <> nil then
    Result:= Result + 'uses ' + string.Join(', ', pUses) + ';'#10;
  Result:= Result + 'procedure P' + pName + ';'#10'implementation'#10'procedure P' + pName + ';'#10'begin'#10 + pBody +
    'end;'#10'end.'#10;
end;

{ writes the project under pFolder, indexes it, returns the DB path }
function TDLV210G04NextTest.Indexed(const pFolder: string; pEmpty: Boolean): string;
begin
  var Names: TArray<string>;
  var Texts: TArray<string>;
  if pEmpty then
  begin
    Names:= ['F01', 'F02'];
    Texts:= [UnitText('F01', nil, ''), UnitText('F02', nil, '')];
  end
  else
  begin
    for var Group in ['A', 'B'] do
      for var I:= 1 to GROUP_SIZE do
      begin
        var Deps: TArray<string>;
        for var J:= I + 1 to GROUP_SIZE do
          Deps:= Deps + [Group + IntToStr(J)];
        if (Group = 'A') and (I = GROUP_SIZE) then
          Deps:= Deps + ['B1'];
        Names:= Names + [Group + IntToStr(I)];
        Texts:= Texts + [UnitText(Group + IntToStr(I), Deps, '')];
      end;
    Names:= Names + ['Core'];
    Texts:= Texts + ['unit Core;'#10'interface'#10'procedure Hub;'#10'implementation'#10'procedure Hub;'#10'begin'#10'end;'#10'end.'#10];
    for var I:= 1 to CALLERS do
    begin
      Names:= Names + [Format('C%.2d', [I])];
      Texts:= Texts + [UnitText(Format('C%.2d', [I]), ['Core'], '  Hub;'#10)];
    end;
    Names:= Names + ['X', 'Y'];
    Texts:= Texts + [UnitText('X', ['Y'], ''), UnitText('Y', ['X'], '')];
  end;
  var Listed: TArray<string>;
  for var I:= 0 to High(Names) do
  begin
    FFx.Put(pFolder + '\' + Names[I] + '.pas', Texts[I]);
    Listed:= Listed + ['  ' + Names[I] + ' in ''' + Names[I] + '.pas'''];
  end;
  FFx.Put(pFolder + '\App.dpr', 'program App;'#10'uses'#10 + string.Join(','#10, Listed) + ';'#10'begin'#10'end.'#10);
  Result:= FFx.P(pFolder + '\db\app.sqlite');
  ForceDirectories(ExtractFilePath(Result));
  var R: TC4Res:= FFx.IndexProj(FFx.P(pFolder + '\App.dpr'), Result, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

function TDLV210G04NextTest.ReportText(const pDb: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['report', '--db', pDb];
  for var Extra in pExtra do
    Args:= Args + [Extra];
  FFx.OutOnly:= True;
  var R: TC4Res:= FFx.Run(Args);
  FFx.OutOnly:= False;
  Assert.AreEqual(0, R.Code, string.Join(' ', Args) + ': ' + R.Out);
  Result:= R.Out;
end;

function TDLV210G04NextTest.ReportJson(const pDb: string): TJSONObject;
begin
  var Text:= ReportText(pDb, ['--format', 'json']);
  Result:= TJSONObject.ParseJSONValue(Text.Substring(Text.IndexOf('{'))) as TJSONObject;
  Assert.IsNotNull(Result, 'no JSON: ' + Text);
end;

{ the words of a command line; a word in double quotes keeps its blanks, the quotes are dropped }
function TDLV210G04NextTest.Tokens(const pCommand: string): TArray<string>;
begin
  var Word:= '';
  var Quoted:= False;
  var Started:= False;
  for var Ch in pCommand do
    if Ch = '"' then
    begin
      Quoted:= not Quoted;
      Started:= True;
    end
    else if (Ch = ' ') and not Quoted then
    begin
      if Started then
        Result:= Result + [Word];
      Word:= '';
      Started:= False;
    end
    else
    begin
      Word:= Word + Ch;
      Started:= True;
    end;
  if Started then
    Result:= Result + [Word];
end;

procedure TDLV210G04NextTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210g04');
end;

procedure TDLV210G04NextTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLV210G04NextTest.TextListsTheQuestions;
begin
  var Db:= Indexed('full', False);
  var Text:= ReportText(Db, []);
  Assert.Contains(Text, 'questions to ask next');
  Assert.Contains(Text, 'drag-lint ask butterfly --target Core.Hub');
  Assert.Contains(Text, 'drag-lint call-path --from A5 --to B1 --max-depth 8');
  Assert.Contains(Text, 'drag-lint cycles --plan');
  Assert.Contains(Text, 'drag-lint ask architecture --target Core');
  Assert.Contains(Text, 'key paths');
end;

procedure TDLV210G04NextTest.EveryCommandRuns;
begin
  var Db:= Indexed('run', False);
  var Doc:= ReportJson(Db);
  try
    var Rows:= Doc.GetValue<TJSONArray>('next_questions');
    var Kinds: TArray<string>;
    for var Row in Rows do
    begin
      var Words:= Tokens(Row.GetValue<string>('command'));
      Assert.AreEqual('drag-lint', Words[0]);
      Kinds:= Kinds + [Row.GetValue<string>('kind')];
      var Args:= Copy(Words, 1);
      if Words[1] = 'ask' then
        Args:= Args + ['--resolve-only'];
      var R: TC4Res:= FFx.Run(Args);
      Assert.IsTrue(R.Code in [0, 1], Row.GetValue<string>('command') + ' exit ' + IntToStr(R.Code) + ': ' + R.Out);
      if Words[1] <> 'call-path' then
        Assert.AreEqual(0, R.Code, Row.GetValue<string>('command') + ': ' + R.Out);
    end;
    TArray.Sort<string>(Kinds);
    Assert.AreEqual('architecture butterfly call-path cycles', string.Join(' ', Kinds), Doc.ToJSON);
  finally
    Doc.Free;
  end;
end;

procedure TDLV210G04NextTest.KeyPathOfTheBridge;
begin
  var Db:= Indexed('key', False);
  var Doc:= ReportJson(Db);
  try
    var Rows:= Doc.GetValue<TJSONArray>('key_paths');
    Assert.AreEqual(1, Rows.Count, Doc.ToJSON);
    Assert.AreEqual('A5', Rows.Items[0].GetValue<string>('from'));
    Assert.AreEqual('B1', Rows.Items[0].GetValue<string>('to'));
    Assert.AreEqual(1, Rows.Items[0].GetValue<Integer>('hops'));
    Assert.AreEqual('uses', Rows.Items[0].GetValue<string>('via'));
    Assert.AreEqual('["A5","B1"]', Rows.Items[0].GetValue<TJSONArray>('path').ToJSON);
  finally
    Doc.Free;
  end;
  Assert.Contains(ReportText(Db, []), 'A5 -> B1  (1 hop, uses)');
end;

procedure TDLV210G04NextTest.NothingToAskNoSection;
begin
  var Db:= Indexed('empty', True);
  var Text:= ReportText(Db, []);
  Assert.Contains(Text, 'graph: nodes 2', 'control: the communities part of the report is there');
  Assert.DoesNotContain(Text, 'questions to ask next');
  Assert.DoesNotContain(Text, 'key paths');
  var Doc:= ReportJson(Db);
  try
    Assert.IsNotNull(Doc.GetValue<TJSONObject>('stats'), 'control: stats are there');
    Assert.IsNull(Doc.FindValue('next_questions'));
    Assert.IsNull(Doc.FindValue('key_paths'));
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210G04NextTest);

end.
