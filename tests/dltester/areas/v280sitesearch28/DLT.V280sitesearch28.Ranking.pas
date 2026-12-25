unit DLT.V280sitesearch28.Ranking;

/// <summary>What the search of the documentation site finds and in which order: the search data is built here and the script of
/// the pages runs over it in cscript, the script engine that every Windows has.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Site.Search;

type
  /// <summary>DL_SEARCH over data of TSiteSearchBuilder.</summary>
  [TestFixture]
  [Category('v280sitesearch28')]
  TDLSiteSearchRankingTest = class
  strict private
    FFx: TT4e7Fx;
    FBuilder: TSiteSearchBuilder;
    FLoads: Integer;
    FTotal: Integer;
    procedure Page(const pName, pKind: string; const pSummary: string = '');
    procedure Member(const pName: string; const pSummary: string = ''; const pRemarks: string = '');
    function WriteData: Integer;
    function Ask(const pQuery: string): TArray<string>;
    function Names(const pQuery: string): string;
  public
    /// <summary>Makes the scratch folder and an empty builder with the page of the unit Shop.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes both.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The name itself, the name without its T, the start of a name, a later part of it, the inside of a part, the text.</summary>
    [Test] procedure BestMatchComesFirst;
    /// <summary>The first letters of the parts find a name, in any case, also without its T and over an underscore.</summary>
    [Test] procedure PartsOfAName;
    /// <summary>A class in front of the dot chooses among equal names; a dot at the end lists its members.</summary>
    [Test] procedure QualifiedNames;
    /// <summary>Every word of the query must stand in the text, as a word or the start of one; lines the engine generated do not count.</summary>
    [Test] procedure WordsOfTheText;
    /// <summary>Texts with a word in the summary come before those with it in the remarks, and the line shown holds the word.</summary>
    [Test] procedure ContextHoldsTheWord;
    /// <summary>Many names do not hide the hits in the texts, and one name that is there often does not hide the others.</summary>
    [Test] procedure NoKindOfHitHidesAnother;
    /// <summary>Markup, quotes, separators, backslashes and letters outside ASCII come back as they went in; the files are ASCII.</summary>
    [Test] procedure AnyTextSurvives;
    /// <summary>A large site has many files; the first search reads few of them, and each file has a limit.</summary>
    [Test] procedure PartsAreReadOnDemand;
    /// <summary>The same entries give the same files, byte for byte.</summary>
    [Test] procedure SameEntriesSameFiles;
    /// <summary>A site without a page or a text gives data the script accepts.</summary>
    [Test] procedure EmptySite;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.Process,
  DRagLint.Site.Html,
  DRagLint.Site.Model,
  DRagLint.Site.SearchScript;

const
  { answers one query: a line with the number of files read and of matches, then name|kind|unit|url|name or text|more|context }
  HARNESS =
    'var fso = new ActiveXObject("Scripting.FileSystemObject"), dir = WScript.Arguments(0), asked = "", loads = 0;' + #10 +
    'function text(p) { var f = fso.OpenTextFile(p, 1), s = f.ReadAll(); f.Close(); return s; }' + #10 +
    'function ascii(s) { var o = "", i, c; for (i = 0; i < s.length; i++) { c = s.charCodeAt(i); o += c > 126 ? "{" + c + "}" : s.charAt(i); } return o; }' + #10 +
    'eval(text(dir + "\\search.js"));' + #10 +
    'eval("asked = " + text(dir + "\\query.txt"));' + #10 +
    'function load(list) { for (var i = 0; i < list.length; i++) { loads++; eval(text(dir + "\\search-data\\" + list[i] + ".js")); } }' + #10 +
    'load(["index"]); load(DL_SEARCH.basics()); DL_SEARCH.basics();' + #10 +
    'var res, round = 0, i, h;' + #10 +
    'do { res = DL_SEARCH.find(asked); load(res.need); } while (res.need.length && ++round < 5);' + #10 +
    'WScript.Echo(loads + "|" + res.total);' + #10 +
    'for (i = 0; i < res.hits.length; i++) { h = res.hits[i];' + #10 +
    '  WScript.Echo(ascii([h.name, h.kind, h.unit, h.url, h.inText ? "text" : "name", h.more, h.text].join("|"))); }' + #10;
  { the field of a printed hit that says name or text }
  FOUND_BY = 4;
  HEX_DIGITS = 4;
  FILLERS = 60;
  LONGEST_HIT = 240;
  EACH_KIND = 80;
  SHOWN = 50;
  MANY = 30000;
  FEWEST_FILES = 25;
  SOME = 300;
  DIFFERENT = 90;
  BIGGEST_FILE = 700 * 1024;

procedure TDLSiteSearchRankingTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v280sitesearch28');
  FBuilder:= TSiteSearchBuilder.Create;
  FBuilder.AddPage('Shop', 'Shop', 'unit', 'units/Shop.html', -1, Default(TSiteDoc));
end;

procedure TDLSiteSearchRankingTest.TearDown;
begin
  FBuilder.Free;
  FFx.Free;
end;

procedure TDLSiteSearchRankingTest.Page(const pName, pKind, pSummary: string);
begin
  var Doc:= Default(TSiteDoc);
  Doc.Summary:= pSummary;
  FBuilder.AddPage(pName, 'Shop.' + pName, pKind, 'types/Shop.' + pName + '.html', 0, Doc);
end;

procedure TDLSiteSearchRankingTest.Member(const pName, pSummary, pRemarks: string);
begin
  var M:= Default(TSiteMember);
  M.Name:= pName;
  M.QName:= 'Shop.' + pName;
  M.Kind:= 'function';
  M.Signature:= ': Boolean';
  M.Anchor:= SITE_ANCHOR_PREFIX + SiteSlug(pName);
  M.Doc.Summary:= pSummary;
  M.Doc.Remarks:= pRemarks;
  FBuilder.AddMember(0, 'Shop', M);
end;

{ writes the data and the script; returns the number of data files }
function TDLSiteSearchRankingTest.WriteData: Integer;
begin
  TDirectory.CreateDirectory(FFx.P(SITE_SEARCH_DIR));
  TFile.WriteAllText(FFx.P(SITE_SEARCH_FILE), SEARCH_JS, TEncoding.ASCII);
  TFile.WriteAllText(FFx.P('ask.js'), HARNESS, TEncoding.ASCII);
  Result:= 0;
  for var F in FBuilder.Files do
  begin
    for var C in F.Text do
      if C > #126 then
        Assert.Fail(F.Name + ' is not ASCII');
    Assert.IsTrue(IsSearchFile(F.Name), F.Name);
    TFile.WriteAllText(FFx.P(SITE_SEARCH_DIR + '\' + F.Name), F.Text, TEncoding.ASCII);
    Inc(Result);
  end;
end;

{ the lines the harness printed for pQuery, best first }
function TDLSiteSearchRankingTest.Ask(const pQuery: string): TArray<string>;
begin
  if not FileExists(FFx.P('ask.js')) then
    WriteData;
  var Codes: TArray<string>:= nil;
  for var C in pQuery do
    Codes:= Codes + ['\u' + IntToHex(Ord(C), HEX_DIGITS)];
  TFile.WriteAllText(FFx.P('query.txt'), '"' + string.Join('', Codes) + '"', TEncoding.ASCII);
  var Res:= TDLProcess.Run('cscript.exe', ['//nologo', '//E:JScript', FFx.P('ask.js'), FFx.P('')], FFx.P(''));
  Assert.AreEqual(0, Res.ExitCode, Res.Both);
  var Lines:= Res.StdOut.TrimRight.Split([sLineBreak]);
  Assert.IsTrue(Lines[0].Contains('|'), Res.Both);
  FLoads:= StrToInt(Lines[0].Split(['|'])[0]);
  FTotal:= StrToInt(Lines[0].Split(['|'])[1]);
  Result:= Copy(Lines, 1);
end;

{ the names of the hits, '~' before one found by its text }
function TDLSiteSearchRankingTest.Names(const pQuery: string): string;
begin
  var Found:= Ask(pQuery);
  for var I:= 0 to High(Found) do
  begin
    var F:= Found[I].Split(['|']);
    Found[I]:= (if F[FOUND_BY] = 'text' then '~' else '') + F[0];
  end;
  Result:= string.Join(' ', Found);
end;

procedure TDLSiteSearchRankingTest.BestMatchComesFirst;
begin
  Member('Recallers');
  Member('Weigh', 'Asks the caller first.');
  Member('GetCaller');
  Member('CallerCount');
  Page('TCallerList', 'class');
  Page('TCaller', 'class');
  Member('Caller');
  Assert.AreEqual('Caller TCaller CallerCount TCallerList GetCaller Recallers ~Weigh', Names('caller'));
  Assert.AreEqual(7, FTotal);
  Assert.AreEqual('Caller TCaller CallerCount TCallerList GetCaller Recallers ~Weigh', Names('  CALLER '), 'case and blanks do not count');
  Assert.AreEqual('', Names('callerx'));
end;

procedure TDLSiteSearchRankingTest.PartsOfAName;
begin
  Member('GetCallerBundle');
  Member('GridColumn');
  Member('CreateOrderLine');
  Member('MAX_CALLERS');
  Member('XMLNode');
  Page('TCallerBundle', 'class');
  Assert.AreEqual('GetCallerBundle', Names('gcb'));
  Assert.AreEqual('GetCallerBundle', Names('GeCaBu'));
  Assert.AreEqual('CreateOrderLine GridColumn', Names('cOL'), 'capitals say where the parts start');
  Assert.AreEqual('GridColumn CreateOrderLine', Names('col'));
  Assert.AreEqual('TCallerBundle', Names('cb'), 'the T does not count; two letters leave no part out');
  Assert.AreEqual('MAX_CALLERS', Names('mc'));
  Assert.AreEqual('XMLNode', Names('xn'));
  Assert.AreEqual('GetCallerBundle', Names('gbun'), 'a part left out');
  Assert.AreEqual('TCallerBundle GetCallerBundle', Names('bundle caller'), 'two words, any order');
  Assert.AreEqual('', Names('bcg'), 'the parts in the wrong order');
end;

procedure TDLSiteSearchRankingTest.QualifiedNames;
begin
  for var Name in ['TCrate', 'TBarrel'] do
  begin
    Page(Name, 'class');
    for var Own in ['Load', 'LoadAll', 'Weigh'] do
    begin
      var M:= Default(TSiteMember);
      M.Name:= Own;
      M.QName:= 'Shop.' + Name + '.' + Own;
      M.Kind:= 'method';
      M.Anchor:= SITE_ANCHOR_PREFIX + Own;
      FBuilder.AddMember(if Name = 'TCrate' then 1 else 2, 'Shop.' + Name, M);
      if Own = 'Load' then
      begin
        M.Anchor:= M.Anchor + '-2';
        FBuilder.AddMember(if Name = 'TCrate' then 1 else 2, 'Shop.' + Name, M);
      end;
    end;
  end;
  var Hits:= Ask('tcrate.load');
  Assert.AreEqual<Integer>(3, Length(Hits), string.Join(#10, Hits));
  Assert.StartsWith('Load|method|Shop|types/Shop.TCrate.html#m-Load|name', Hits[0]);
  Assert.StartsWith('Load|method|Shop|types/Shop.TCrate.html#m-Load-2|name', Hits[1], 'the overload has its own anchor');
  Assert.StartsWith('LoadAll|method|Shop|types/Shop.TCrate.html#m-LoadAll|name', Hits[2]);
  Assert.AreEqual('Load Load LoadAll Weigh', Names('shop.tbarrel.'));
  Assert.AreEqual('Load Load LoadAll', Names('crate.lo'), 'without the T');
  Assert.AreEqual('TCrate TBarrel', Names('shop.t'), 'the shorter name first');
  Assert.AreEqual('', Names('tbox.load'));
end;

procedure TDLSiteSearchRankingTest.WordsOfTheText;
begin
  Member('A1', 'Keeps the harvest dry.');
  Member('A2', 'Sorts it.', 'The dry harvests are kept in <see cref="Shop.TBarn"/>.');
  Member('A3', 'Is dry.');
  Member('A4', 'Holds.', '<!-- drag-lint:auto BEGIN -->' + #10 + '<para>Used by: Zanzibar</para>' + #10 + '<!-- drag-lint:auto END -->');
  Assert.AreEqual('~A1 ~A2', Names('harvest dry'));
  Assert.AreEqual('~A1 ~A2', Names('dry harv'), 'the start of a word');
  Assert.AreEqual('', Names('arvest'), 'not the inside of a word');
  Assert.AreEqual('', Names('harvest wet'));
  Assert.AreEqual('~A2', Names('tbarn'), 'a name the text refers to');
  Assert.AreEqual('', Names('zanzibar'), 'a generated line');
end;

procedure TDLSiteSearchRankingTest.ContextHoldsTheWord;
begin
  var Long:= DupeString(' filler', FILLERS);
  Member('B1', 'Short.', Long + ' then the lantern hangs here' + Long);
  Member('B2', 'Lights the lantern.');
  Member('B3');
  var Hits:= Ask('lantern');
  Assert.AreEqual<Integer>(2, Length(Hits), string.Join(#10, Hits));
  Assert.AreEqual('B2|function|Shop|units/Shop.html#m-B2|text|0|Lights the lantern.', Hits[0]);
  Assert.StartsWith('B1|', Hits[1]);
  Assert.Contains(Hits[1], '|...');
  Assert.Contains(Hits[1], 'then the lantern hangs here');
  Assert.IsTrue(Length(Hits[1]) < LONGEST_HIT, 'one line: ' + Hits[1]);
  Assert.EndsWith('|function B3: Boolean', Ask('b3')[0], 'without a text the declaration');
end;

procedure TDLSiteSearchRankingTest.NoKindOfHitHidesAnother;
begin
  for var I:= 1 to EACH_KIND do
  begin
    Member('Open');
    Member('OpenDoor' + IntToStr(I));
    Member('Text' + IntToStr(I), 'Leaves it open.');
  end;
  var Hits:= Ask('open');
  Assert.AreEqual<Integer>(SHOWN, Length(Hits));
  Assert.AreEqual(3 * EACH_KIND, FTotal);
  var Same:= 0;
  var InText:= 0;
  for var H in Hits do
  begin
    Inc(Same, Ord(H.StartsWith('Open|')));
    Inc(InText, Ord(H.Contains('|text|')));
  end;
  Assert.AreEqual(12, Same);
  Assert.AreEqual(10, InText);
  Assert.Contains(Hits[11], '|name|68|', 'the last one says how many are left');
end;

procedure TDLSiteSearchRankingTest.AnyTextSurvives;
begin
  var Doc:= Default(TSiteDoc);
  Doc.Summary:= 'Shows &lt;/script&gt;&lt;script&gt;alert("x")&lt;/script&gt; &amp; ''y'' c:\new\table | ' + #$00FC + 'ber ' + #$2028 + ' end';
  FBuilder.AddPage('R<&"''D', 'R<&"''D', 'area', 'areas/R_D.html', -1, Doc);
  FBuilder.AddPage('a|b', 'a|b', 'area', 'areas/a_b.html', -1, Default(TSiteDoc));
  Member('&Begin');
  var Hits:= Ask('alert');
  Assert.AreEqual<Integer>(1, Length(Hits));
  Assert.StartsWith('R<&"''D|area||areas/R_D.html|text|0|Shows </script><script>alert("x")</script> & ''y'' c:\new\table | {252}ber', Hits[0]);
  Assert.AreEqual('R<&"''D', Names('r<&"'), 'by its name');
  Assert.AreEqual('~R<&"''D', Names(#$00DC + 'BER'), 'a letter outside ASCII, in capitals');
  Assert.AreEqual('a/b', Names('a/b'), 'the separator of the files is replaced');
  Assert.StartsWith('&Begin|function|Shop|units/Shop.html#m-_Begin|', Ask('&begin')[0]);
end;

procedure TDLSiteSearchRankingTest.PartsAreReadOnDemand;
begin
  for var I:= 1 to MANY do
    Member('Item' + IntToStr(I), 'Entry w' + IntToStr(I) + ' of a long list that every reader of the shop knows by heart.');
  var Files:= WriteData;
  Assert.IsTrue(Files > FEWEST_FILES, IntToStr(Files) + ' files');
  for var F in TDirectory.GetFiles(FFx.P(SITE_SEARCH_DIR)) do
    Assert.IsTrue(TFile.GetSize(F) < BIGGEST_FILE, F);
  Assert.AreEqual('~Item29999', Names('w29999'));
  Assert.IsTrue(FLoads < 8, IntToStr(FLoads) + ' files read');
  Assert.AreEqual('Item777', Ask('item777')[0].Split(['|'])[0]);
  Assert.AreEqual('~Item29999', Names('reader w29999'), 'a word that stands everywhere is left out of the question');
end;

procedure TDLSiteSearchRankingTest.SameEntriesSameFiles;
begin
  for var I:= 1 to SOME do
    Member('Item' + IntToStr(I mod DIFFERENT), 'Text ' + IntToStr(I), 'More ' + IntToStr(I * 7));
  var First:= FBuilder.Files;
  var Second:= FBuilder.Files;
  Assert.AreEqual<Integer>(Length(First), Length(Second));
  for var I:= 0 to High(First) do
    Assert.IsTrue((First[I].Name = Second[I].Name) and (First[I].Text = Second[I].Text), First[I].Name);
  Member('Another');
  Assert.AreNotEqual(First[0].Text, FBuilder.Files[0].Text, 'other entries, another version');
end;

procedure TDLSiteSearchRankingTest.EmptySite;
begin
  Assert.AreEqual('Shop', Names('shop'));
  Assert.AreEqual('', Names('anything'));
  FBuilder.Free;
  FBuilder:= TSiteSearchBuilder.Create;
  FFx.Put('old', 'x');
  TDirectory.Delete(FFx.P(SITE_SEARCH_DIR), True);
  WriteData;
  Assert.AreEqual('', Names('shop'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLSiteSearchRankingTest);

end.
