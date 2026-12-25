unit DLT.V260ormwhole26.UnitSet;

/// <summary>2.6 lane ORMWHOLE26: repo update-orm writes the units of one table (i, u, _SERVER, _CLIENT) together or not at all
/// when a region it must keep shares a changed column with a region it would write, and its exit codes tell the outcomes apart.</summary>
/// <remarks>Category v260ormwhole26. fixture\old.sql is what the units were generated from; price.sql turns PRICE from INTEGER into
/// DOUBLE PRECISION, add.sql adds QTY, dflt.sql changes only the default of NOTE. Table OOTHER26 changes in each of them and is the
/// control that the rest of a run is written. The engine is TT3.Exe.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.V260ormbind26.Common;

type
  /// <summary>All or nothing per unit set, decided by the changed names the regions share.</summary>
  [TestFixture]
  [Category('v260ormwhole26')]
  TDLV260OrmWholeSet = class
  strict private
    FRig: TBindRig;
    FSetupError: string;
    function Units(const pDir: string): TArray<string>;
    procedure Make(const pDir: string);
    procedure Edit(const pFile, pOld, pNew: string);
    function Run(const pDir, pDdl: string; const pExtra: TArray<string>): TDLProcResult;
    procedure SetIsLeftAlone(const pDir: string; const pBefore: TArray<string>; const pRun: TDLProcResult; const pNames: TArray<string>);
  public
    /// <summary>Seeds one repository per script.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Region 9 is hand-edited at PRICE and PRICE changes its type: no unit of the table is written, the report names region 9,
    /// its unit, the column and the way out; the other table is written; exit 5.</summary>
    [Test] procedure KeptSaveRegionOfTheChangedColumn;
    /// <summary>The edit in region 9 is at another column, but the line of PRICE in it must change too: nothing is written.</summary>
    [Test] procedure KeptRegionThatNeedsTheChange;
    /// <summary>The hand edit is in the declaration (region 2 of the interface unit): nothing is written.</summary>
    [Test] procedure KeptDeclaration;
    /// <summary>A new column and a hand-edited region 5: the kept region would not copy the column, nothing is written.</summary>
    [Test] procedure KeptRegionWithoutTheNewColumn;
    /// <summary>A new column and a hand-edited region 9: the SQL text (9A) would name more parameters than are bound.</summary>
    [Test] procedure KeptSaveRegionAndNewParameter;
    /// <summary>A unit whose region markers cannot be read, while a column changes in the others: nothing is written.</summary>
    [Test] procedure UnreadableUnitOfAChangedColumn;
    /// <summary>Control: a hand-edited region 3 whose PRICE line stays the same for the new type: the rest is written, exit 4.</summary>
    [Test] procedure ControlKeptRegionWithoutTheChange;
    /// <summary>Control: a hand-set .AsMemo in region 9 while only a default changes: the rest is written, exit 4, the line stays.</summary>
    [Test] procedure ControlSaveRegionWhenNoColumnChanges;
    /// <summary>Control: an unreadable unit while no declaration changes: the other units are written; exit 5, a unit was not.</summary>
    [Test] procedure ControlUnreadableUnitWhenNoColumnChanges;
    /// <summary>Both ways out of the report: the PRICE line written by hand as generated lets the rest through (exit 4, the hand line of
    /// the other column stays); --overwrite-edited 9 writes everything (exit 0). A second run then changes nothing.</summary>
    [Test] procedure WaysOut;
    /// <summary>--legacy-exit-codes gives 1 for a kept region and for a set that was not written; a dry run is 0 with or without it; another
    /// verb does not take the flag (exit 3).</summary>
    [Test] procedure LegacyExitCodes;
    /// <summary>--json: "unit_sets_not_written" counts the set; its line is refused; the units of the set are not in "units".</summary>
    [Test] procedure JsonCountsTheSet;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.RegularExpressions;

const
  AREA = 'v260ormwhole26';
  EXIT_KEPT = 4;
  EXIT_NOT_WRITTEN = 5;
  EXIT_UNKNOWN_FLAG = 3;
  SCRIPTS: array [0 .. 3] of string = ('price', 'dflt', 'add', 'drop');
  I_PAS = '\orm\iOWHOLE26.PAS';
  U_PAS = '\orm\uOWHOLE26.PAS';
  S_PAS = '\srv\uOWHOLE26_SERVER.PAS';
  C_PAS = '\cli\uOWHOLE26_CLIENT.PAS';
  OTHER_PAS = '\orm\uOOTHER26.PAS';
  { lines of the generated units }
  SAVE_PRICE = 'FQrySave.Params[3].AsInteger:= pObj.PRICE ;';
  SAVE_PRICE_NEW = 'FQrySave.Params[3].AsFloat:= pObj.PRICE ;';
  SAVE_PRICE_HAND = 'FQrySave.Params[3].AsInteger:= Abs(pObj.PRICE);';
  SAVE_MEMO = 'FQrySave.Params[1].Value:= pObj.MEMO26.Text;';
  SAVE_MEMO_HAND = 'FQrySave.Params[1].AsMemo:= pObj.MEMO26.Text;';
  RESET_NOTE = ':= ''old'';';
  RESET_NOTE_HAND = ':= ''by hand'';';
  PRICE_DOUBLE = 'property PRICE                    : double';
  SET_LINE = 'REFUSED, the unit set of table OWHOLE26 is left unchanged';

procedure TDLV260OrmWholeSet.SetupFixture;
begin
  try
    FRig:= TBindRig.Create('v260ormwhole', AREA, 'old.sql');
    for var Name: string in SCRIPTS do
    begin
      var Repo: string:= FRig.P(Name + '.dlrepo');
      Assert.AreEqual(0, FRig.VerbOn(Repo, 'init', []).ExitCode, 'init ' + Name);
      Assert.AreEqual(0, FRig.VerbOn(Repo, 'seed-fb', ['--ddl', FRig.P(Name + '.sql'), '--apply']).ExitCode, 'seed-fb ' + Name);
    end;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v260 ORMWHOLE26: kept in FSetupError, Make asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV260OrmWholeSet.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

{ the units of the old script in pDir }
procedure TDLV260OrmWholeSet.Make(const pDir: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FRig.Generate(pDir, []);
end;

{ the texts of the four units of the table }
function TDLV260OrmWholeSet.Units(const pDir: string): TArray<string>;  // dl:ok method-order@68d7 -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  Result:= [FRig.Text(pDir + I_PAS), FRig.Text(pDir + U_PAS), FRig.Text(pDir + S_PAS), FRig.Text(pDir + C_PAS)];
end;

procedure TDLV260OrmWholeSet.Edit(const pFile, pOld, pNew: string);
begin
  var Text: string:= FRig.Text(pFile);
  Assert.IsTrue(Text.Contains(pOld), pFile + ' does not hold: ' + pOld);
  TFile.WriteAllText(FRig.P(pFile), Text.Replace(pOld, pNew), TEncoding.ASCII);
end;

function TDLV260OrmWholeSet.Run(const pDir, pDdl: string; const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= FRig.VerbOn(FRig.P(pDdl + '.dlrepo'), 'update-orm', ['--code-dir', FRig.P(pDir + '\orm'), '--server-dir', FRig.P(pDir + '\srv'),
    '--client-dir', FRig.P(pDir + '\cli'), '--no-backup', '--no-manifest'] + pExtra);
end;

procedure TDLV260OrmWholeSet.SetIsLeftAlone(const pDir: string; const pBefore: TArray<string>; const pRun: TDLProcResult;
  const pNames: TArray<string>);
begin
  var Log: string:= Copy(pRun.Both, 1, MSG_LEN * 2);
  Assert.AreEqual(string.Join('', pBefore), string.Join('', Units(pDir)), 'a unit of the set was written: ' + Log);
  var Line: string:= TRegEx.Match(pRun.Both, '[^\r\n]*' + SET_LINE + '[^\r\n]*').Value;
  Assert.AreNotEqual('', Line, 'no line for the set: ' + Log);
  for var Name: string in pNames do
    Assert.IsTrue(Line.Contains(Name), Name + ' is not named: ' + Line);
  Assert.AreEqual(EXIT_NOT_WRITTEN, pRun.ExitCode, Log);
  Assert.IsTrue(FRig.Text(pDir + OTHER_PAS).Contains('''new'''), 'control: the other table is written: ' + Log);
end;

procedure TDLV260OrmWholeSet.KeptSaveRegionOfTheChangedColumn;
begin
  Make('s9');
  Edit('s9' + S_PAS, SAVE_PRICE, SAVE_PRICE_HAND);
  var Before: TArray<string>:= Units('s9');
  SetIsLeftAlone('s9', Before, Run('s9', 'price', ['--apply']),
    ['region 9 of uOWHOLE26_SERVER.PAS', 'PRICE', SAVE_PRICE_NEW, '--overwrite-edited 9', '--table OWHOLE26']);
end;

procedure TDLV260OrmWholeSet.KeptRegionThatNeedsTheChange;
begin
  Make('s9m');
  Edit('s9m' + S_PAS, SAVE_MEMO, SAVE_MEMO_HAND);
  var Before: TArray<string>:= Units('s9m');
  SetIsLeftAlone('s9m', Before, Run('s9m', 'price', ['--apply']), ['region 9 of uOWHOLE26_SERVER.PAS', 'PRICE']);
end;

procedure TDLV260OrmWholeSet.KeptDeclaration;
begin
  Make('decl');
  Edit('decl' + I_PAS, 'procedure SetNOTE(const Value: string);', 'procedure SetNOTE(const Value: string); // checked'#13#10'    procedure Extra;');
  var Before: TArray<string>:= Units('decl');
  SetIsLeftAlone('decl', Before, Run('decl', 'price', ['--apply']), ['region 2 of iOWHOLE26.PAS', 'PRICE', '--overwrite-edited 2']);
end;

procedure TDLV260OrmWholeSet.KeptRegionWithoutTheNewColumn;
begin
  Make('add5');
  Edit('add5' + U_PAS, 'fNOTE                     := Value.NOTE                     ;', 'fNOTE:= Trim(Value.NOTE);');
  var Before: TArray<string>:= Units('add5');
  SetIsLeftAlone('add5', Before, Run('add5', 'add', ['--apply']), ['region 5 of uOWHOLE26.PAS', 'QTY']);
end;

procedure TDLV260OrmWholeSet.KeptSaveRegionAndNewParameter;
begin
  Make('add9');
  Edit('add9' + S_PAS, SAVE_MEMO, SAVE_MEMO_HAND);
  var Before: TArray<string>:= Units('add9');
  SetIsLeftAlone('add9', Before, Run('add9', 'add', ['--apply']), ['region 9 of uOWHOLE26_SERVER.PAS', 'QTY']);
end;

procedure TDLV260OrmWholeSet.UnreadableUnitOfAChangedColumn;
begin
  Make('mark');
  Edit('mark' + S_PAS, '{$ENDREGION ''DB-RAD 9''}', '');
  var Before: TArray<string>:= Units('mark');
  SetIsLeftAlone('mark', Before, Run('mark', 'price', ['--apply']), ['uOWHOLE26_SERVER.PAS', 'PRICE']);
end;

procedure TDLV260OrmWholeSet.ControlKeptRegionWithoutTheChange;
begin
  Make('c3');
  Edit('c3' + U_PAS, RESET_NOTE, RESET_NOTE_HAND);
  var R: TDLProcResult:= Run('c3', 'price', ['--apply']);
  Assert.IsFalse(R.Both.Contains(SET_LINE), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains('REFUSED region 3'), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(FRig.Text('c3' + U_PAS).Contains(PRICE_DOUBLE), 'the class unit was not written');
  Assert.IsTrue(FRig.Text('c3' + U_PAS).Contains(RESET_NOTE_HAND), 'the hand line is gone');
  Assert.IsTrue(FRig.Text('c3' + S_PAS).Contains(SAVE_PRICE_NEW), 'the server unit was not written');
  Assert.AreEqual(EXIT_KEPT, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV260OrmWholeSet.ControlSaveRegionWhenNoColumnChanges;
begin
  Make('c9');
  Edit('c9' + S_PAS, SAVE_MEMO, SAVE_MEMO_HAND);
  var R: TDLProcResult:= Run('c9', 'dflt', ['--apply']);
  Assert.IsFalse(R.Both.Contains(SET_LINE), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(FRig.Text('c9' + U_PAS).Contains(':= ''new'';'), 'the class unit was not written');
  Assert.IsTrue(FRig.Text('c9' + S_PAS).Contains(SAVE_MEMO_HAND), 'the hand line is gone');
  Assert.AreEqual(EXIT_KEPT, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV260OrmWholeSet.ControlUnreadableUnitWhenNoColumnChanges;
begin
  Make('cmark');
  Edit('cmark' + S_PAS, '{$ENDREGION ''DB-RAD 9''}', '');
  var R: TDLProcResult:= Run('cmark', 'dflt', ['--apply']);
  Assert.IsFalse(R.Both.Contains(SET_LINE), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(FRig.Text('cmark' + U_PAS).Contains(':= ''new'';'), 'the class unit was not written');
  Assert.AreEqual(EXIT_NOT_WRITTEN, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV260OrmWholeSet.WaysOut;
begin
  Make('w1');
  Edit('w1' + S_PAS, SAVE_MEMO, SAVE_MEMO_HAND);
  Edit('w1' + S_PAS, SAVE_PRICE, SAVE_PRICE_NEW);
  var R: TDLProcResult:= Run('w1', 'price', ['--apply']);
  Assert.AreEqual(EXIT_KEPT, R.ExitCode, 'the line written by hand: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(FRig.Text('w1' + U_PAS).Contains(PRICE_DOUBLE), 'the class unit was not written');
  Assert.IsTrue(FRig.Text('w1' + S_PAS).Contains(SAVE_MEMO_HAND), 'the hand line is gone');
  Make('w2');
  Edit('w2' + S_PAS, SAVE_PRICE, SAVE_PRICE_HAND);
  R:= Run('w2', 'price', ['--apply', '--overwrite-edited', '9']);
  Assert.AreEqual(0, R.ExitCode, '--overwrite-edited: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(FRig.Text('w2' + S_PAS).Contains(SAVE_PRICE_NEW), 'region 9 was not written');
  for var Dir: string in ['w1', 'w2'] do
  begin
    var Before: TArray<string>:= Units(Dir);
    R:= Run(Dir, 'price', ['--apply']);
    Assert.IsTrue(R.Both.Contains(' 0 changed'), Dir + ', second run: ' + Copy(R.Both, 1, MSG_LEN));
    Assert.AreEqual(string.Join('', Before), string.Join('', Units(Dir)), Dir + ', second run');
  end;
end;

procedure TDLV260OrmWholeSet.LegacyExitCodes;
const
  LEGACY = '--legacy-exit-codes';
begin
  Make('x5');
  Edit('x5' + S_PAS, SAVE_PRICE, SAVE_PRICE_HAND);
  Assert.AreEqual(0, Run('x5', 'price', []).ExitCode, 'dry run');
  Assert.AreEqual(0, Run('x5', 'price', [LEGACY]).ExitCode, 'dry run, legacy');
  var R: TDLProcResult:= Run('x5', 'price', ['--apply', LEGACY]);
  Assert.AreEqual(1, R.ExitCode, 'a set not written: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains(SET_LINE), 'the option changes the code only: ' + Copy(R.Both, 1, MSG_LEN));
  Make('x4');
  Edit('x4' + U_PAS, RESET_NOTE, RESET_NOTE_HAND);
  Assert.AreEqual(1, Run('x4', 'price', ['--apply', LEGACY]).ExitCode, 'a kept region');
  Make('x0');
  Assert.AreEqual(0, Run('x0', 'price', ['--apply', LEGACY]).ExitCode, 'nothing refused');
  Assert.AreEqual(EXIT_UNKNOWN_FLAG, FRig.Verb('gen-orm', ['--code-dir', FRig.P('x0\orm'), LEGACY]).ExitCode, 'gen-orm does not take it');
end;

procedure TDLV260OrmWholeSet.JsonCountsTheSet;
begin
  Make('js');
  Edit('js' + S_PAS, SAVE_PRICE, SAVE_PRICE_HAND);
  var R: TDLProcResult:= Run('js', 'price', ['--json']);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TRegEx.Match(R.Both, '(?m)^\{.*\}').Value);
  try
    Assert.IsNotNull(Doc, 'no JSON document: ' + Copy(R.Both, 1, MSG_LEN));
    Assert.AreEqual(1, Doc.GetValue<Integer>('summary.unit_sets_not_written', -1), Copy(R.Both, 1, MSG_LEN));
    for var UnitNode: TJSONValue in Doc.GetValue<TJSONArray>('units') do
      Assert.IsFalse(UnitNode.GetValue<string>('file').Contains('OWHOLE26'), 'a unit of the set is planned');
    var Found: Boolean:= False;
    for var Line: TJSONValue in Doc.GetValue<TJSONArray>('skipped') do
      Found:= Found or (Line.GetValue<string>('text').Contains(SET_LINE) and Line.GetValue<Boolean>('refused'));
    Assert.IsTrue(Found, 'the line of the set');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmWholeSet);

end.