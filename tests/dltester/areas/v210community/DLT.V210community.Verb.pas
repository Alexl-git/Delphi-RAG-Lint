unit DLT.V210community.Verb;

/// <summary>`drag-lint communities` and the communities section of `report`: groups of units (or routines) that use and
/// call each other, found by the Louvain method of DRagLint.Graph.Community.</summary>
/// <remarks>The project: two groups of five units (A1..A5 and B1..B5) where every unit uses the later units of its group,
/// one bridge (A5 uses B1), one call from B1 to B2, and nineteen units that link to nothing. The hub test adds a unit
/// that uses five units of A and two of B. Category v210community.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The communities verb and the report section.</summary>
  [TestFixture]
  [Category('v210community')]
  TDLV210CommunityTest = class
  strict private
    FFx: TT4e7Fx;
    procedure WriteProject(const pFolder: string; pReversed, pWithHub: Boolean);
    procedure IndexTo(const pFolder, pDb: string);
    function Communities(const pDb: string; const pExtra: array of string): string;
    function ArrayOf(const pJson, pName: string): string;
  public
    /// <summary>Writes the project and indexes it.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Two dense groups joined by one edge are two communities, each with cohesion above 0.8.</summary>
    [Test] procedure TwoGroupsTwoCommunities;
    /// <summary>Two runs, and an index whose files were written and listed in the reverse order, give the same bytes.</summary>
    [Test] procedure SameBytesAnyInsertOrder;
    /// <summary>A hub joins one group; with --exclude-hubs it is left out and the groups are as without it.</summary>
    [Test] procedure HubJoinsUnlessExcluded;
    /// <summary>A resolution near 0 merges the two groups; the routine level groups the two routines that call.</summary>
    [Test] procedure ResolutionAndRoutineLevel;
    /// <summary>The text names each community with its cohesion, label and members; the member cap says what it cut.</summary>
    [Test] procedure TextShowsTheCommunities;
    /// <summary>report and report --format json carry the same communities as the verb.</summary>
    [Test] procedure ReportCarriesTheCommunities;
    /// <summary>A wrong level, a resolution that is no positive number and an unknown flag are refused.</summary>
    [Test] procedure WrongUsageIsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  GROUP_SIZE = 5;
  FILLERS = 19;
  HUB_IN_B = 2;

function UnitText(const pName: string; const pUses: TArray<string>; const pBody: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10;
  if pUses <> nil then
    Result:= Result + 'uses ' + string.Join(', ', pUses) + ';'#10;
  Result:= Result + 'procedure P' + pName + ';'#10'implementation'#10'procedure P' + pName + ';'#10'begin'#10 + pBody +
    'end;'#10'end.'#10;
end;

{ every unit of the group uses the later ones; A5 also uses B1; B1 calls B2 }
procedure TDLV210CommunityTest.WriteProject(const pFolder: string; pReversed, pWithHub: Boolean);
begin
  var Names: TArray<string>;
  var Texts: TArray<string>;
  for var Group in ['A', 'B'] do
    for var I:= 1 to GROUP_SIZE do
    begin
      var Deps: TArray<string>;
      for var J:= I + 1 to GROUP_SIZE do
        Deps:= Deps + [Group + IntToStr(J)];
      var Body:= '';
      if (Group = 'A') and (I = GROUP_SIZE) then
        Deps:= Deps + ['B1'];
      if (Group = 'B') and (I = 1) then
        Body:= '  PB2;'#10;
      Names:= Names + [Group + IntToStr(I)];
      Texts:= Texts + [UnitText(Group + IntToStr(I), Deps, Body)];
    end;
  for var I:= 1 to FILLERS do
  begin
    Names:= Names + [Format('F%.2d', [I])];
    Texts:= Texts + [UnitText(Format('F%.2d', [I]), nil, '')];
  end;
  if pWithHub then
  begin
    var Deps: TArray<string>;
    for var I:= 1 to GROUP_SIZE do
      Deps:= Deps + ['A' + IntToStr(I)];
    for var I:= 1 to HUB_IN_B do
      Deps:= Deps + ['B' + IntToStr(I)];
    Names:= Names + ['Hub'];
    Texts:= Texts + [UnitText('Hub', Deps, '')];
  end;
  var Order: TArray<Integer>;
  for var I:= 0 to High(Names) do
    if pReversed then
      Insert(I, Order, 0)
    else
      Order:= Order + [I];
  var Listed: TArray<string>;
  for var I in Order do
  begin
    FFx.Put(pFolder + '\' + Names[I] + '.pas', Texts[I]);
    Listed:= Listed + ['  ' + Names[I] + ' in ''' + Names[I] + '.pas'''];
  end;
  FFx.Put(pFolder + '\App.dpr', 'program App;'#10'uses'#10 + string.Join(','#10, Listed) + ';'#10'begin'#10'end.'#10);
end;

procedure TDLV210CommunityTest.IndexTo(const pFolder, pDb: string);
begin
  ForceDirectories(ExtractFilePath(pDb));
  var R: TC4Res:= FFx.IndexProj(FFx.P(pFolder + '\App.dpr'), pDb, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV210CommunityTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210community');
  WriteProject('src', False, False);
  IndexTo('src', FFx.Db);
end;

procedure TDLV210CommunityTest.TearDown;
begin
  FFx.Free;
end;

{ stdout of `communities --db pDb --json` plus pExtra }
function TDLV210CommunityTest.Communities(const pDb: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['communities', '--db', pDb, '--json'];
  for var Extra in pExtra do
    Args:= Args + [Extra];
  FFx.OutOnly:= True;
  var R: TC4Res:= FFx.Run(Args);
  FFx.OutOnly:= False;
  Assert.AreEqual(0, R.Code, string.Join(' ', Args) + ': ' + R.Out);
  Result:= R.Out;
end;

{ the JSON text of the named member of the document's top object; '' when it is not there }
function TDLV210CommunityTest.ArrayOf(const pJson, pName: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(pJson.Substring(pJson.IndexOf('{')));
  try
    Assert.IsNotNull(Doc, 'no JSON: ' + pJson);
    var Item:= Doc.FindValue(pName);
    if Item <> nil then
      Result:= Item.ToJSON;
  finally
    Doc.Free;
  end;
end;

procedure TDLV210CommunityTest.TwoGroupsTwoCommunities;
begin
  var Json:= Communities(FFx.Db, []);
  var Doc:= TJSONObject.ParseJSONValue(Json) as TJSONObject;
  try
    Assert.AreEqual('communities/1', Doc.GetValue<string>('schema'));
    Assert.AreEqual('unit', Doc.GetValue<string>('level'));
    Assert.AreEqual(FILLERS, Doc.GetValue<Integer>('isolated'), 'units that link to nothing');
    var List:= Doc.GetValue<TJSONArray>('communities');
    Assert.AreEqual(2, List.Count, Json);
    var Members: TArray<string>;
    for var I:= 0 to List.Count - 1 do
    begin
      var C:= List.Items[I];
      Assert.AreEqual(I, C.GetValue<Integer>('id'));
      Assert.AreEqual(GROUP_SIZE, C.GetValue<Integer>('size'));
      Assert.IsTrue(C.GetValue<Double>('cohesion') > 0.8, 'cohesion of ' + C.ToJSON);
      var Names: TArray<string>;
      for var M in C.GetValue<TJSONArray>('members') do
        Names:= Names + [M.Value];
      TArray.Sort<string>(Names);
      Members:= Members + [string.Join(' ', Names)];
    end;
    Assert.AreEqual('A1 A2 A3 A4 A5|B1 B2 B3 B4 B5', string.Join('|', Members));
    Assert.StartsWith('A5', List.Items[0].GetValue<string>('label'), 'the most used unit names the community');
  finally
    Doc.Free;
  end;
end;

procedure TDLV210CommunityTest.SameBytesAnyInsertOrder;
begin
  var First:= Communities(FFx.Db, []);
  Assert.AreEqual(First, Communities(FFx.Db, []), 'a second run differs');
  WriteProject('shuffled', True, False);
  var Other:= FFx.P('shuffled\db\other.sqlite');
  IndexTo('shuffled', Other);
  Assert.AreEqual(First, Communities(Other, []), 'another insert order differs');
  { control: the order of the files did reach the index }
  FFx.OutOnly:= True;
  var Mine:= FFx.Run(['sql', '--db', FFx.Db, '--query', 'SELECT id FROM files WHERE path LIKE ''%A1.pas''']).Out;
  var Theirs:= FFx.Run(['sql', '--db', Other, '--query', 'SELECT id FROM files WHERE path LIKE ''%A1.pas''']).Out;
  FFx.OutOnly:= False;
  Assert.AreNotEqual(Mine, Theirs, 'control: the file ids are the same, the order did not change anything');
end;

procedure TDLV210CommunityTest.HubJoinsUnlessExcluded;
begin
  var Plain:= ArrayOf(Communities(FFx.Db, []), 'communities');
  WriteProject('hub', False, True);
  var Db:= FFx.P('hub\db\hub.sqlite');
  IndexTo('hub', Db);
  var Excluded:= Communities(Db, ['--exclude-hubs']);
  Assert.AreEqual(Plain, ArrayOf(Excluded, 'communities'), 'the hub changed the groups');
  Assert.AreEqual('["Hub"]', ArrayOf(Excluded, 'hubs_excluded'));
  var Joined:= ArrayOf(Communities(Db, []), 'communities');
  Assert.AreNotEqual(Plain, Joined, 'control: without --exclude-hubs the hub is in');
  Assert.Contains(Joined, '"Hub"');
  Assert.Contains(Joined, '"size":6');
end;

procedure TDLV210CommunityTest.ResolutionAndRoutineLevel;
begin
  var One:= TJSONObject.ParseJSONValue(Communities(FFx.Db, ['--resolution', '0.01']));
  try
    Assert.AreEqual(1, One.GetValue<TJSONArray>('communities').Count, 'a tiny resolution merges the groups');
    Assert.AreEqual('0.01', One.GetValue<string>('resolution'));
  finally
    One.Free;
  end;
  var Routines:= TJSONObject.ParseJSONValue(Communities(FFx.Db, ['--level', 'routine']));
  try
    Assert.AreEqual('routine', Routines.GetValue<string>('level'));
    var List:= Routines.GetValue<TJSONArray>('communities');
    Assert.AreEqual(1, List.Count, Routines.ToJSON);
    Assert.AreEqual('["B2.PB2","B1.PB1"]', List.Items[0].GetValue<TJSONArray>('members').ToJSON);
    Assert.AreEqual(1.0, List.Items[0].GetValue<Double>('cohesion'), 0.001);
  finally
    Routines.Free;
  end;
end;

procedure TDLV210CommunityTest.TextShowsTheCommunities;
begin
  FFx.OutOnly:= True;
  var R: TC4Res:= FFx.Run(['communities', '--db', FFx.Db, '--limit', '3']);
  FFx.OutOnly:= False;
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'communities: 2 (level unit, resolution 1.0');
  Assert.Contains(R.Out, '19 isolated');
  Assert.Contains(R.Out, 'cohesion 0.91');
  Assert.Contains(R.Out, '-- 2 omitted by cap 3; rerun with --limit 5');
end;

procedure TDLV210CommunityTest.ReportCarriesTheCommunities;
begin
  var Verb:= ArrayOf(Communities(FFx.Db, ['--limit', '10']), 'communities');
  FFx.OutOnly:= True;
  var R: TC4Res:= FFx.Run(['report', '--db', FFx.Db, '--format', 'json']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(Verb, ArrayOf(R.Out, 'communities'), 'report JSON and the verb differ');
  Assert.Contains(R.Out, '"schema": "report/1"');
  R:= FFx.Run(['report', '--db', FFx.Db]);
  FFx.OutOnly:= False;
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'communities: 2 (level unit, resolution 1.0');
end;

procedure TDLV210CommunityTest.WrongUsageIsRefused;
begin
  for var Bad in ['--level class', '--resolution 0', '--resolution x'] do
  begin
    var Parts:= Bad.Split([' ']);
    var R: TC4Res:= FFx.Run(['communities', '--db', FFx.Db, Parts[0], Parts[1]]);
    Assert.AreEqual(2, R.Code, Bad + ': ' + R.Out);
  end;
  Assert.AreEqual(3, FFx.Run(['communities', '--db', FFx.Db, '--colour']).Code, 'unknown flag');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210CommunityTest);

end.
