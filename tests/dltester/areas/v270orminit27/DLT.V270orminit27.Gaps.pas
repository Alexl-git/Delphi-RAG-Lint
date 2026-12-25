unit DLT.V270orminit27.Gaps;

/// <summary>2.7 lane ORMINIT27: repo update-orm completes an Initialize the old template wrote for the columns with a default only, and
/// names each field an Initialize it leaves alone does not set.</summary>
/// <remarks>Category v270orminit27. The class unit is generated from fixture\old.sql, then region 3 (the body of Initialize) is replaced
/// by an older one without a hash. add.sql adds the column EXTRA. The engine is TT3.Exe.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.V260ormbind26.Common;

type
  /// <summary>Fields an Initialize method does not set.</summary>
  [TestFixture]
  [Category('v270orminit27')]
  TDLV270OrmInitGaps = class
  strict private
    FRig: TBindRig;
    FSetupError: string;
    procedure Make(const pDir, pRegion3, pBehind: string);
    function Run(const pDir, pRepo: string; const pExtra: TArray<string>): TDLProcResult;
  public
    /// <summary>Seeds the repositories of old.sql and add.sql.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: an old region 3 with the lines of QTY and ID only gets the lines of NOTE and MEMO27; nothing is reported.</summary>
    [Test] procedure OldRegionIsCompleted;
    /// <summary>Region 3 holds a hand line: it stays byte for byte, the exit code is 4, and one line names file, line, class and exactly the
    /// two fields without a value.</summary>
    [Test] procedure KeptRegionNamesTheFields;
    /// <summary>The unit set of the table is left whole (a hand-edited region 5 lacks the new column EXTRA): the fields Initialize does not set
    /// are named; EXTRA, which the unit does not declare, is not.</summary>
    [Test] procedure SetLeftWholeNamesTheFields;
    /// <summary>Control: hand code behind region 3 sets both fields, one by assignment and one by a call: nothing is reported.</summary>
    [Test] procedure HandCodeBehindTheRegionCounts;
    /// <summary>A field that is only read, or named in a comment or a text, is not set.</summary>
    [Test] procedure ReadingIsNotSetting;
    /// <summary>--json has the line in "hand_code", not in "skipped"; a dry run ends with 0.</summary>
    [Test] procedure JsonListsTheFields;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.RegularExpressions;

const
  AREA = 'v270orminit27';
  EXIT_KEPT = 4;
  EXIT_NOT_WRITTEN = 5;
  U_PAS = '\orm\uOINIT27.PAS';
  PAT_REGION3 = '(\{\$REGION ''[\w-]+ 3)[^'']*(''\})[\s\S]*?(\{\$ENDREGION ''[\w-]+ 3''\})';
  PAT_GAP = '(?m)^hand code [^\r\n]*uOINIT27\.PAS\((\d+)\): Initialize of TmcOINIT27 does not set ([^:\r\n]*):';
  { the body as TableTools wrote it: columns with a default only }
  OLD_BODY = '  fID := 0;'#13#10'  fQTY:= 5;'#13#10;
  HAND_LINE = '  if fQTY > 9 then Beep;'#13#10;
  { in the order of the unit: the generator sorts the columns by name }
  BOTH_FIELDS = 'fMEMO27, fNOTE';

{ the fields the run reported, '' = no line }
function Gaps(const pRun: TDLProcResult): string;
begin
  var Found: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(pRun.Both, PAT_GAP) do
    Found:= Found + [M.Groups[2].Value];
  Result:= string.Join(' | ', Found);
end;

procedure TDLV270OrmInitGaps.SetupFixture;
begin
  try
    FRig:= TBindRig.Create('v270orminit', AREA, 'old.sql');
    var Added: string:= FRig.P('add.dlrepo');
    Assert.AreEqual(0, FRig.VerbOn(Added, 'init', []).ExitCode, 'init');
    Assert.AreEqual(0, FRig.VerbOn(Added, 'seed-fb', ['--ddl', FRig.P('add.sql'), '--apply']).ExitCode, 'seed-fb');
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v270 ORMINIT27: kept in FSetupError, Make asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV270OrmInitGaps.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

{ the units of old.sql in pDir; Initialize holds pRegion3 in a region 3 without a hash and pBehind behind it }
procedure TDLV270OrmInitGaps.Make(const pDir, pRegion3, pBehind: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FRig.Generate(pDir, []);
  var Text: string:= FRig.Text(pDir + U_PAS);
  Assert.AreEqual(1, TRegEx.Matches(Text, PAT_REGION3).Count, 'region 3 of the generated unit');
  TFile.WriteAllText(FRig.P(pDir + U_PAS), TRegEx.Replace(Text, PAT_REGION3, '$1$2'#13#10 + pRegion3 + '  $3'#13#10 + pBehind),
    TEncoding.ASCII);
end;

function TDLV270OrmInitGaps.Run(const pDir, pRepo: string; const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= FRig.VerbOn(FRig.P(pRepo), 'update-orm', ['--code-dir', FRig.P(pDir + '\orm'), '--server-dir', FRig.P(pDir + '\srv'),
    '--client-dir', FRig.P(pDir + '\cli'), '--no-backup', '--no-manifest'] + pExtra);
end;

procedure TDLV270OrmInitGaps.OldRegionIsCompleted;
begin
  Make('old', OLD_BODY, '');
  var R: TDLProcResult:= Run('old', 'r.dlrepo', ['--apply']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  var Body: string:= TRegEx.Match(FRig.Text('old' + U_PAS), PAT_REGION3).Value;
  Assert.IsTrue(TRegEx.IsMatch(Body, 'fNOTE\s*:= '''';') and TRegEx.IsMatch(Body, 'fMEMO27\.Clear;'), Body);
  Assert.AreEqual('', Gaps(R));
end;

procedure TDLV270OrmInitGaps.KeptRegionNamesTheFields;
begin
  Make('kept', OLD_BODY + HAND_LINE, '');
  var Before: string:= FRig.Text('kept' + U_PAS);
  var R: TDLProcResult:= Run('kept', 'r.dlrepo', ['--apply']);
  Assert.AreEqual(BOTH_FIELDS, Gaps(R), Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(EXIT_KEPT, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  var After: string:= FRig.Text('kept' + U_PAS);
  Assert.AreEqual(TRegEx.Match(Before, PAT_REGION3).Value, TRegEx.Match(After, PAT_REGION3).Value, 'the hand code changed');
  var LineNo: Integer:= TRegEx.Match(R.Both, PAT_GAP).Groups[1].Value.ToInteger;
  Assert.AreEqual('procedure TmcOINIT27.Initialize;', After.Replace(#13#10, #10).Split([#10])[LineNo - 1].Trim);
end;

procedure TDLV270OrmInitGaps.SetLeftWholeNamesTheFields;
const
  PAT_NOTE_COPY = 'fNOTE\s*:= Value\.NOTE\s*;';
begin
  Make('whole', OLD_BODY, '');
  var Generated: string:= FRig.Text('whole' + U_PAS);
  Assert.IsTrue(TRegEx.IsMatch(Generated, PAT_NOTE_COPY), 'region 5 of the generated unit');
  var Edited: string:= TRegEx.Replace(Generated, PAT_NOTE_COPY, 'fNOTE:= Trim(Value.NOTE);');
  TFile.WriteAllText(FRig.P('whole' + U_PAS), Edited, TEncoding.ASCII);
  var R: TDLProcResult:= Run('whole', 'add.dlrepo', ['--apply']);
  Assert.AreEqual(EXIT_NOT_WRITTEN, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(Edited, FRig.Text('whole' + U_PAS), 'the unit was written');
  Assert.AreEqual(BOTH_FIELDS, Gaps(R), Copy(R.Both, 1, MSG_LEN * 2));
end;

procedure TDLV270OrmInitGaps.HandCodeBehindTheRegionCounts;
begin
  Make('hand', OLD_BODY + HAND_LINE, '  Self.fNOTE:= ''new'';'#13#10'  if fMEMO27 <> nil then fMEMO27.Clear;'#13#10);
  var R: TDLProcResult:= Run('hand', 'r.dlrepo', ['--apply']);
  Assert.IsTrue(R.Both.Contains('REFUSED region 3'), 'fixture: region 3 is kept: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual('', Gaps(R), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV270OrmInitGaps.ReadingIsNotSetting;
begin
  Make('read', OLD_BODY + HAND_LINE, '  // fMEMO27.Clear;'#13#10'  if (fNOTE = ''fNOTE:= 1'') or (fMEMO27 = nil) then Exit;'#13#10);
  var R: TDLProcResult:= Run('read', 'r.dlrepo', ['--apply']);
  Assert.AreEqual(BOTH_FIELDS, Gaps(R), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV270OrmInitGaps.JsonListsTheFields;
begin
  Make('js', OLD_BODY + HAND_LINE, '');
  var R: TDLProcResult:= Run('js', 'r.dlrepo', ['--json']);
  Assert.AreEqual(0, R.ExitCode, 'dry run');
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TRegEx.Match(R.Both, '(?m)^\{.*\}').Value);
  try
    Assert.IsNotNull(Doc, 'no JSON document: ' + Copy(R.Both, 1, MSG_LEN));
    var Rows: TJSONArray;
    Assert.IsTrue(Doc.TryGetValue<TJSONArray>('hand_code', Rows), 'no member hand_code');
    Assert.AreEqual(1, Rows.Count);
    Assert.IsTrue(Rows.Items[0].Value.Contains('does not set ' + BOTH_FIELDS), Rows.Items[0].Value);
    Assert.AreEqual(1, Doc.GetValue<Integer>('summary.skipped', -1), 'skipped holds the kept region only');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270OrmInitGaps);

end.
