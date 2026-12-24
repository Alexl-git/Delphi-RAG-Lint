unit DLT.V260ormwhole26.HandCode;

/// <summary>2.6 lane ORMWHOLE26: repo update-orm names hand-written code, outside the regions, that calls a member the units do not
/// declare any more: the former AssignI and the members of a dropped column.</summary>
/// <remarks>Category v260ormwhole26. fixture\hand26.pas.txt is the hand unit; the lines to report end with the comment HIT, so the
/// expected line numbers are read from the fixture. The engine is TT3.Exe.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.V260ormbind26.Common;

type
  /// <summary>Calls of members that are no longer generated.</summary>
  [TestFixture]
  [Category('v260ormwhole26')]
  TDLV260OrmHandCode = class
  strict private
    FRig: TBindRig;
    FSetupError: string;
    procedure Make(const pDir: string);
    function Run(const pDir, pDdl: string; const pExtra: TArray<string>): TDLProcResult;
  public
    /// <summary>Seeds the repositories of old.sql and drop.sql.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>drop.sql has no column NOTE: exactly the lines marked HIT are reported, each with file and line -- AssignI on a variable of
    /// the class, NOTE through a variable, a cast and the interface. Not reported: a comment, a text, a class of its own with an AssignI or
    /// a NOTE, the NOTE of another table, Assign.</summary>
    [Test] procedure ExactlyTheMarkedLines;
    /// <summary>Hand code in the class unit itself, outside the regions, that uses the field of the dropped column is reported.</summary>
    [Test] procedure HandMethodInTheClassUnit;
    /// <summary>The report alone does not change the exit code: 0 in a dry run and with --apply; a second run reports the lines again and
    /// changes nothing.</summary>
    [Test] procedure ExitCodeStays;
    /// <summary>Control: the column is still there and the units still declare AssignI: nothing is reported.</summary>
    [Test] procedure ControlStillDeclared;
    /// <summary>--json lists the lines in "hand_code" and not in "skipped".</summary>
    [Test] procedure JsonListsHandCode;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.RegularExpressions, DLT.T3s1.Common;

const
  AREA = 'v260ormwhole26';
  HAND_PAS = '\orm\uHand26.pas';
  HAND_TXT = 'hand26.pas.txt';
  PAT_LINE = '(?m)^hand code [^\r\n]*?([\w.]+)\((\d+)\): ';

{ 'file:line' of each reported line, in order }
function Reported(const pLog: string): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pLog, PAT_LINE) do
    Result:= Result + M.Groups[1].Value + ':' + M.Groups[2].Value + ' ';
end;

{ the same list for the lines of the fixture marked HIT }
function Marked(const pText: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].EndsWith('// HIT') then
      Result:= Result + 'uHand26.pas:' + IntToStr(I + 1) + ' ';  // dl:ok concat-in-loop@3640 -- test helper: a handful of HIT lines in one small fixture
end;

procedure TDLV260OrmHandCode.SetupFixture;
begin
  try
    FRig:= TBindRig.Create('v260ormhand', AREA, 'old.sql');
    var Repo: string:= FRig.P('drop.dlrepo');
    Assert.AreEqual(0, FRig.VerbOn(Repo, 'init', []).ExitCode, 'init');
    Assert.AreEqual(0, FRig.VerbOn(Repo, 'seed-fb', ['--ddl', FRig.P('drop.sql'), '--apply']).ExitCode, 'seed-fb');
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v260 ORMWHOLE26: kept in FSetupError, Make asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV260OrmHandCode.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

procedure TDLV260OrmHandCode.Make(const pDir: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FRig.Generate(pDir, []);
  TFile.Copy(FRig.P(HAND_TXT), FRig.P(pDir + HAND_PAS), True);
end;

function TDLV260OrmHandCode.Run(const pDir, pDdl: string; const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= FRig.VerbOn(FRig.P(pDdl + '.dlrepo'), 'update-orm', ['--code-dir', FRig.P(pDir + '\orm'), '--server-dir', FRig.P(pDir + '\srv'),
    '--client-dir', FRig.P(pDir + '\cli'), '--no-backup', '--no-manifest'] + pExtra);
end;

procedure TDLV260OrmHandCode.ExactlyTheMarkedLines;
begin
  Make('hit');
  var R: TDLProcResult:= Run('hit', 'drop', []);
  var Expected: string:= Marked(FRig.Text(HAND_TXT));
  Assert.AreNotEqual('', Expected, 'the fixture marks no line');
  Assert.AreEqual(Expected, Reported(R.Both), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(TRegEx.IsMatch(R.Both, '(?m)^hand code [^\r\n]*uHand26\.pas\(\d+\): calls AssignI of TmcOWHOLE26[^\r\n]*change it to Assign'),
    'what to do with AssignI: ' + Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV260OrmHandCode.HandMethodInTheClassUnit;
const
  BODY = 'function HandNote(pRow: TmcOWHOLE26): string;'#13#10'begin'#13#10'  Result:= pRow.fNOTE;'#13#10'end;'#13#10#13#10;
begin
  Make('own');
  var Name: string:= 'own\orm\uOWHOLE26.PAS';
  var Text: string:= FRig.Text(Name);
  var At: Integer:= Text.LastIndexOf('end.');
  Text:= Text.Insert(At, BODY);
  TFile.WriteAllText(FRig.P(Name), Text, TEncoding.ASCII);
  { the line in the unit as it is written: --apply, then the number must point at the call }
  var R: TDLProcResult:= Run('own', 'drop', ['--apply']);
  var M: TMatch:= TRegEx.Match(R.Both, '(?m)^hand code [^\r\n]*uOWHOLE26\.PAS\((\d+)\): [^\r\n]*fNOTE');
  Assert.IsTrue(M.Success, Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual('Result:= pRow.fNOTE;', FRig.Text(Name).Replace(#13#10, #10).Split([#10])[M.Groups[1].Value.ToInteger - 1].Trim);
end;

procedure TDLV260OrmHandCode.ExitCodeStays;
begin
  Make('exit');
  Assert.AreEqual(0, Run('exit', 'drop', []).ExitCode, 'dry run');
  var R: TDLProcResult:= Run('exit', 'drop', ['--apply']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains('change it to Assign'), Copy(R.Both, 1, MSG_LEN));
  R:= Run('exit', 'drop', ['--apply']);
  Assert.AreEqual(0, R.ExitCode, 'second run: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains(' 0 changed') and R.Both.Contains('change it to Assign'), 'second run: ' + Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV260OrmHandCode.ControlStillDeclared;
begin
  Make('decl');
  { the units as generated before 1.54: the interface copy is named AssignI }
  var IntfName: string:= 'decl\orm\iOWHOLE26.PAS';
  TFile.WriteAllText(FRig.P(IntfName), FRig.Text(IntfName).Replace('procedure Assign(const pValue: ImcOWHOLE26);',
    'procedure AssignI(const pValue: ImcOWHOLE26);'), TEncoding.ASCII);
  var UnitName26: string:= 'decl\orm\uOWHOLE26.PAS';
  TFile.WriteAllText(FRig.P(UnitName26), FRig.Text(UnitName26).Replace('procedure Assign(const Value: ImcOWHOLE26); reintroduce; overload;',
    'procedure AssignI(const Value: ImcOWHOLE26);').Replace('TmcOWHOLE26.Assign(const Value', 'TmcOWHOLE26.AssignI(const Value'), TEncoding.ASCII);
  Assert.IsTrue(FRig.Text(IntfName).Contains('AssignI') and FRig.Text(UnitName26).Contains('TmcOWHOLE26.AssignI('), 'fixture');
  var R: TDLProcResult:= FRig.Update('decl', []);
  Assert.AreEqual('', Reported(R.Both), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV260OrmHandCode.JsonListsHandCode;
begin
  Make('js');
  var R: TDLProcResult:= Run('js', 'drop', ['--json']);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TRegEx.Match(R.Both, '(?m)^\{.*\}').Value);
  try
    Assert.IsNotNull(Doc, 'no JSON document: ' + Copy(R.Both, 1, MSG_LEN));
    var Expected: Integer:= Length(Marked(FRig.Text(HAND_TXT)).Split([' '], TStringSplitOptions.ExcludeEmpty));
    var Rows: TJSONArray;
    Assert.IsTrue(Doc.TryGetValue<TJSONArray>('hand_code', Rows), 'no member hand_code');
    Assert.AreEqual(Expected, Rows.Count);
    Assert.AreEqual(0, Doc.GetValue<Integer>('summary.skipped', -1), 'counted as skipped');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmHandCode);

end.