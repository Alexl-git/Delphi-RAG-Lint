unit DLT.V210g10.Interactive;

/// <summary>`graph --format html --interactive`: one self-contained page of the project's own units, coloured by community,
/// with search, a side panel (path, uses, used by) and zoom / pan; above --node-limit the page shows communities instead.</summary>
/// <remarks>The project: two groups of five units (A1..A5, B1..B5) where every unit uses the later ones of its group, and
/// one bridge (A5 uses B1): 10 units, 21 links, 2 communities. Category v210g10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The --interactive flag of the graph verb.</summary>
  [TestFixture]
  [Category('v210g10')]
  TDLV210G10Test = class
  strict private
    FFx: TT4e7Fx;
    function Page(const pFile: string; const pExtra: array of string): string;
  public
    /// <summary>Writes the project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The page holds every unit id with its file, the link count and the two community colours.</summary>
    [Test] procedure PageHoldsEveryUnitAndTheCommunities;
    /// <summary>No network: no http(s) address, no external script or style sheet; the script is inline.</summary>
    [Test] procedure PageNeedsNoNetwork;
    /// <summary>Two runs write the same bytes.</summary>
    [Test] procedure RerunsAreByteEqual;
    /// <summary>Above --node-limit the page is community level and says so; under it, unit level without the notice.</summary>
    [Test] procedure OverTheNodeLimitShowsCommunities;
    /// <summary>--name keeps the units whose path matches and their neighbours.</summary>
    [Test] procedure NameScopesThePage;
    /// <summary>--community keeps the members of one community, without their neighbours; an unknown id is refused.</summary>
    [Test] procedure CommunityScopesThePage;
    /// <summary>--interactive needs --format html, --node-limit a positive number; --help lists both.</summary>
    [Test] procedure UsageErrorsAndHelp;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c4.Common;

const
  GROUP_SIZE = 5;
  SMALL_LIMIT = '5';

procedure TDLV210G10Test.Setup;
begin
  FFx:= TT4e7Fx.Create('v210g10');
  var Listed: TArray<string>;
  for var Group in ['A', 'B'] do
    for var I:= 1 to GROUP_SIZE do
    begin
      var Deps: string:= '';
      var Calls: string:= '';
      for var J:= I + 1 to GROUP_SIZE do
      begin
        Deps:= Deps + (if Deps = '' then '' else ', ') + Group + IntToStr(J);
        Calls:= Calls + '  P' + Group + IntToStr(J) + ';'#10;
      end;
      if (Group = 'A') and (I = GROUP_SIZE) then
      begin
        Deps:= 'B1';
        Calls:= '  PB1;'#10;
      end;
      var Name: string:= Group + IntToStr(I);
      FFx.Put('src\' + Name + '.pas', 'unit ' + Name + ';'#10'interface'#10 + (if Deps = '' then '' else 'uses ' + Deps + ';'#10) +
        'procedure P' + Name + ';'#10'implementation'#10'procedure P' + Name + ';'#10'begin'#10 + Calls + 'end;'#10'end.'#10);
      Listed:= Listed + ['  ' + Name + ' in ''' + Name + '.pas'''];
    end;
  FFx.Put('src\App.dpr', 'program App;'#10'uses'#10 + string.Join(','#10, Listed) + ';'#10'begin'#10'end.'#10);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV210G10Test.TearDown;
begin
  FFx.Free;
end;

{ the page `graph --format html --interactive --output pFile` plus pExtra writes; exit code 0 expected }
function TDLV210G10Test.Page(const pFile: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', 'html', '--interactive', '--output', FFx.P(pFile)];
  for var Extra in pExtra do Args:= Args + [Extra];
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, string.Join(' ', Args) + ': ' + R.Out);
  Result:= TFile.ReadAllText(FFx.P(pFile), TEncoding.UTF8);
end;

procedure TDLV210G10Test.PageHoldsEveryUnitAndTheCommunities;
begin
  var Html: string:= Page('page.html', []);
  for var Group in ['A', 'B'] do
    for var I:= 1 to GROUP_SIZE do
    begin
      Assert.Contains(Html, '"id":"' + Group + IntToStr(I) + '"', 'unit ' + Group + IntToStr(I));
      Assert.Contains(Html, Group + IntToStr(I) + '.pas"', 'file of ' + Group + IntToStr(I));
    end;
  Assert.IsFalse(Html.Contains('"id":"App"'), 'the project file is no node');
  Assert.Contains(Html, '10 units, 21 links, 2 communities', 'header');
  Assert.Contains(Html, '"color":"#8dd3c7"', 'community 0 colour');
  Assert.Contains(Html, '"color":"#ffffb3"', 'community 1 colour');
  Assert.Contains(Html, '"level":"unit"', 'unit level');
end;

procedure TDLV210G10Test.PageNeedsNoNetwork;
begin
  var Html: string:= Page('page.html', []);
  for var Banned in ['http://', 'https://', '<script src', '<link', 'url(', '@import'] do
    Assert.IsFalse(Html.Contains(Banned), 'network reference ' + Banned);
  Assert.Contains(Html, '<script>', 'control: the script is inline');
  Assert.Contains(Html, '<canvas', 'control: the drawing surface is in the page');
end;

procedure TDLV210G10Test.RerunsAreByteEqual;
begin
  Page('one.html', []);
  Page('two.html', []);
  var One: TBytes:= TFile.ReadAllBytes(FFx.P('one.html'));
  var Two: TBytes:= TFile.ReadAllBytes(FFx.P('two.html'));
  Assert.AreEqual(Length(One), Length(Two), 'size');
  Assert.IsTrue(CompareMem(@One[0], @Two[0], Length(One)), 'bytes');
end;

procedure TDLV210G10Test.OverTheNodeLimitShowsCommunities;
begin
  var Big: string:= Page('big.html', ['--node-limit', SMALL_LIMIT]);
  Assert.Contains(Big, 'above the node limit ' + SMALL_LIMIT, 'notice');
  Assert.Contains(Big, '--community &lt;id&gt;', 'notice names the scope flags (HTML text)');
  Assert.Contains(Big, '--name', 'notice names the scope flags');
  Assert.Contains(Big, '"level":"community"', 'community level');
  Assert.IsFalse(Big.Contains('"id":"A1"'), 'no unit node');
  var Small: string:= Page('small.html', []);
  Assert.IsFalse(Small.Contains('above the node limit'), 'control: no notice under the limit');
  Assert.Contains(Small, '"id":"A1"', 'control: unit nodes under the limit');
end;

procedure TDLV210G10Test.NameScopesThePage;
begin
  var Html: string:= Page('b.html', ['--name', 'B']);
  for var Name in ['B1', 'B2', 'B3', 'B4', 'B5', 'A5'] do Assert.Contains(Html, '"id":"' + Name + '"', Name);
  Assert.IsFalse(Html.Contains('"id":"A1"'), 'A1 is neither a match nor a neighbour');
end;

procedure TDLV210G10Test.CommunityScopesThePage;
begin
  { the two groups have five units each: equal sizes number by the first node in key order, so the A group is 0 }
  var Html: string:= Page('c0.html', ['--community', '0']);
  for var Name in ['A1', 'A2', 'A3', 'A4', 'A5'] do Assert.Contains(Html, '"id":"' + Name + '"', Name);
  Assert.IsFalse(Html.Contains('"id":"B1"'), 'B1 links to A5 but is in the other community');
  Assert.Contains(Html, '5 units, 10 links, 1 communities', 'header');
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'html', '--interactive', '--community', '7']).Code, 'no community 7');
end;

procedure TDLV210G10Test.UsageErrorsAndHelp;
begin
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'json', '--interactive']).Code, 'json');
  Assert.AreEqual(2, FFx.Run(['graph', '--db', FFx.Db, '--format', 'html', '--interactive', '--node-limit', '0']).Code, 'limit 0');
  var Help: string:= FFx.Run(['--help']).Out;
  Assert.Contains(Help, '--interactive');
  Assert.Contains(Help, '--node-limit');
  Assert.Contains(Help, '--community <id>');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210G10Test);

end.
