unit DLT.V210g03.Report;

/// <summary>`drag-lint report`: the graph header line, the cross-community kind of "surprising connections" and the
/// "isolated units" section.</summary>
/// <remarks>The project: two groups of five units (A1..A5, B1..B5) where every unit uses the later units of its group,
/// pBridges extra uses between the groups (A5 uses B1; A4 uses B2) and four units that link to nothing. Category
/// v210g03.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The G03 additions to the report.</summary>
  [TestFixture]
  [Category('v210g03')]
  TDLV210G03ReportTest = class
  strict private
    FFx: TT4e7Fx;
    function Indexed(const pFolder: string; pBridges: Integer): string;
    function ReportJson(const pDb: string; const pExtra: array of string): TJSONObject;
    function ReportText(const pDb: string; const pExtra: array of string): string;
    function CrossRows(const pDoc: TJSONObject): TJSONArray;
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>One bridge edge between two communities is exactly one cross-community row, text and JSON.</summary>
    [Test] procedure OneBridgeOneCrossCommunityRow;
    /// <summary>Positive control: no bridge, no row; two bridges are not "the only link", no row.</summary>
    [Test] procedure NoRowWithoutABridgeOrWithTwo;
    /// <summary>The four units that link to nothing are listed, text and JSON agree, a cut list says what it omitted.</summary>
    [Test] procedure IsolatedUnitsAreListed;
    /// <summary>The header line counts nodes, edges, communities and library files left out; JSON has the same numbers.</summary>
    [Test] procedure StatsHeaderMatchesInTextAndJson;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c4.Common;

const
  GROUP_SIZE = 5;
  FILLERS = 4;
  CROSS = 'cross-community';

function UnitText(const pName: string; const pUses: TArray<string>): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10;
  if pUses <> nil then
    Result:= Result + 'uses ' + string.Join(', ', pUses) + ';'#10;
  Result:= Result + 'procedure P' + pName + ';'#10'implementation'#10'procedure P' + pName + ';'#10'begin'#10'end;'#10'end.'#10;
end;

{ writes the project under pFolder, indexes it, returns the DB path }
function TDLV210G03ReportTest.Indexed(const pFolder: string; pBridges: Integer): string;
begin
  var Listed: TArray<string>;
  var Names: TArray<string>;
  for var Group in ['A', 'B'] do
    for var I:= 1 to GROUP_SIZE do
    begin
      var Deps: TArray<string>;
      for var J:= I + 1 to GROUP_SIZE do
        Deps:= Deps + [Group + IntToStr(J)];
      if (Group = 'A') and (I = GROUP_SIZE) and (pBridges >= 1) then
        Deps:= Deps + ['B1'];
      if (Group = 'A') and (I = GROUP_SIZE - 1) and (pBridges >= 2) then
        Deps:= Deps + ['B2'];
      Names:= Names + [Group + IntToStr(I)];
      FFx.Put(pFolder + '\' + Group + IntToStr(I) + '.pas', UnitText(Group + IntToStr(I), Deps));
    end;
  for var I:= 1 to FILLERS do
  begin
    Names:= Names + [Format('F%.2d', [I])];
    FFx.Put(pFolder + '\' + Names[High(Names)] + '.pas', UnitText(Names[High(Names)], nil));
  end;
  for var N in Names do
    Listed:= Listed + ['  ' + N + ' in ''' + N + '.pas'''];
  FFx.Put(pFolder + '\App.dpr', 'program App;'#10'uses'#10 + string.Join(','#10, Listed) + ';'#10'begin'#10'end.'#10);
  Result:= FFx.P(pFolder + '\db\app.sqlite');
  ForceDirectories(ExtractFilePath(Result));
  var R: TC4Res:= FFx.IndexProj(FFx.P(pFolder + '\App.dpr'), Result, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

function TDLV210G03ReportTest.ReportText(const pDb: string; const pExtra: array of string): string;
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

function TDLV210G03ReportTest.ReportJson(const pDb: string; const pExtra: array of string): TJSONObject;
begin
  var Args: TArray<string>:= ['--format', 'json'];
  for var Extra in pExtra do
    Args:= Args + [Extra];
  var Text:= ReportText(pDb, Args);
  Result:= TJSONObject.ParseJSONValue(Text.Substring(Text.IndexOf('{'))) as TJSONObject;
  Assert.IsNotNull(Result, 'no JSON: ' + Text);
end;

{ the rows of surprising.rows whose reason is cross-community; a new array the caller owns }
function TDLV210G03ReportTest.CrossRows(const pDoc: TJSONObject): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Row in pDoc.GetValue<TJSONObject>('surprising').GetValue<TJSONArray>('rows') do
    if Row.GetValue<string>('reason') = CROSS then
      Result.AddElement(Row.Clone as TJSONValue);
end;

procedure TDLV210G03ReportTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210g03');
end;

procedure TDLV210G03ReportTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLV210G03ReportTest.OneBridgeOneCrossCommunityRow;
begin
  var Db:= Indexed('one', 1);
  var Doc:= ReportJson(Db, []);
  try
    var Rows:= CrossRows(Doc);
    try
      Assert.AreEqual(1, Rows.Count, 'cross-community rows: ' + Doc.ToJSON);
      Assert.AreEqual('A5', Rows.Items[0].GetValue<string>('caller'));
      Assert.AreEqual('B1', Rows.Items[0].GetValue<string>('callee'));
      Assert.AreEqual(0, Rows.Items[0].GetValue<Integer>('from_community'));
      Assert.AreEqual(1, Rows.Items[0].GetValue<Integer>('to_community'));
    finally
      Rows.Free;
    end;
  finally
    Doc.Free;
  end;
  var Text:= ReportText(Db, []);
  Assert.Contains(Text, 'cross-community  #0');
  Assert.Contains(Text, '1 cross-community)', 'the count line names the kind');
end;

procedure TDLV210G03ReportTest.NoRowWithoutABridgeOrWithTwo;
begin
  for var Bridges in [0, 2] do
  begin
    var Db:= Indexed('b' + IntToStr(Bridges), Bridges);
    var Doc:= ReportJson(Db, []);
    try
      var Rows:= CrossRows(Doc);
      try
        Assert.AreEqual(0, Rows.Count, Format('%d bridges: %s', [Bridges, Doc.ToJSON]));
      finally
        Rows.Free;
      end;
      Assert.AreEqual(2, Doc.GetValue<TJSONArray>('communities').Count, 'control: both groups are communities');
    finally
      Doc.Free;
    end;
    Assert.Contains(ReportText(Db, []), '0 cross-community)');
  end;
end;

procedure TDLV210G03ReportTest.IsolatedUnitsAreListed;
begin
  var Db:= Indexed('iso', 1);
  var Doc:= ReportJson(Db, []);
  try
    var Iso:= Doc.GetValue<TJSONObject>('isolated');
    Assert.AreEqual(FILLERS, Iso.GetValue<Integer>('total'));
    Assert.AreEqual('["F01","F02","F03","F04"]', Iso.GetValue<TJSONArray>('rows').ToJSON);
  finally
    Doc.Free;
  end;
  var Text:= ReportText(Db, []);
  Assert.Contains(Text, 'isolated units: 4 (no own unit uses them and they use none; not dead code');
  Assert.Contains(Text, 'F01, F02, F03, F04');
  var Cut:= ReportText(Db, ['--limit', '2']);
  Assert.Contains(Cut, 'F01, F02');
  Assert.Contains(Cut, '-- 2 omitted by cap 2; rerun with --limit 4');
  var CutDoc:= ReportJson(Db, ['--limit', '2']);
  try
    Assert.AreEqual(2, CutDoc.GetValue<TJSONObject>('isolated').GetValue<Integer>('omitted'));
  finally
    CutDoc.Free;
  end;
end;

procedure TDLV210G03ReportTest.StatsHeaderMatchesInTextAndJson;
begin
  var Db:= Indexed('stats', 1);
  var Text:= ReportText(Db, []);
  { 10 + 4 units; 10 + 10 links inside the groups and one between them }
  Assert.Contains(Text, 'graph: nodes 14, edges 21, communities 2, library excluded 0');
  var Doc:= ReportJson(Db, []);
  try
    var S:= Doc.GetValue<TJSONObject>('stats');
    Assert.AreEqual(14, S.GetValue<Integer>('nodes'));
    Assert.AreEqual(21, S.GetValue<Integer>('edges'));
    Assert.AreEqual(2, S.GetValue<Integer>('communities'));
    Assert.AreEqual(0, S.GetValue<Integer>('library_excluded'));
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210G03ReportTest);

end.
