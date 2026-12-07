unit DLT.T5cs1.TextindexTests;

/// <summary>Twin of run_textindex_tests.ps1: the text index (`query --text`): the tests\textindex fixtures (messages.pas, captions.dfm, MSexceptions.sql) are copied to a scratch folder and indexed; the phrase "folder not found" finds the resourcestring, the .dfm caption and the .sql exception and only message text; "save as" finds the const; --any-order matches and neutralises FTS5 operators (clean exit); --substring "older" matches "Folder"; --source dfm filters; a variable or method named Folder is never a hit.</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1. Every engine call is a SPAWNED engine. The runner uses the repo-relative engine path and copies the folder with Copy-Item; the twin uses the lane engine and a scratch copy of the same files. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_textindex_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1TextindexTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1TextindexTestsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T5cs1.Common;

const
  ID_01 = 'phrase finds .pas resourcestring';
  ID_02 = 'phrase finds .dfm caption';
  ID_03 = 'phrase finds .sql exception';
  ID_04 = 'phrase hits are message text only';
  ID_05 = 'phrase finds .pas const';
  ID_06 = 'any-order matches';
  ID_07 = 'any-order neutralizes FTS5 operators (clean exit)';
  ID_08 = 'substring older matches Folder';
  ID_09 = 'source filter dfm';
  ID_10 = 'no var/method Folder as a hit';

  MIN_PHRASE_HITS = 3;
  MAX_CLEAN_EXIT = 1;

/// <summary>The array of one `query --text ... --json` run (owned by pKeep); an empty array when the output is not an array.</summary>
function Hits(pFx: TC4Fx; const pDb: string; const pArgs: array of string; pKeep: TObjectList<TJSONValue>): TJSONArray;
begin
  var A: TArray<string>:= ['query', '--text'];
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--db', pDb, '--json'];
  var J: TJSONValue:= TT5.Parse(TT3.Go(pFx, A).StdOut, pKeep);
  if J is TJSONArray then
    Exit(TJSONArray(J));
  Result:= TJSONArray.Create;
  pKeep.Add(Result);
end;

procedure TDLT5cs1TextindexTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1textidx');
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    TDirectory.CreateDirectory(Fx.P('sb'));
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\textindex')) do
      TFile.Copy(F, Fx.P('sb\' + ExtractFileName(F)), True);
    var Db: string:= Fx.P('sb\idx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('sb'), '--db', Db]);
    var Phrase: TJSONArray:= Hits(Fx, Db, ['folder not found'], Keep);
    FRec.Add(ID_01, TT5.CountWhere(Phrase, 'kind', 'resourcestring') >= 1);
    FRec.Add(ID_02, TT5.CountWhere(Phrase, 'source', 'dfm') >= 1);
    FRec.Add(ID_03, TT5.CountWhere(Phrase, 'source', 'sql') >= 1);
    FRec.Add(ID_04, (Phrase.Count >= MIN_PHRASE_HITS) and (TT5.CountWhere(Phrase, 'text', 'Folder not found') = Phrase.Count));
    FRec.Add(ID_05, TT5.CountWhere(Hits(Fx, Db, ['save as'], Keep), 'kind', 'const') >= 1);
    FRec.Add(ID_06, Hits(Fx, Db, ['folder found', '--any-order'], Keep).Count >= 1);
    var Op: TDLProcResult:= TT3.Go(Fx, ['query', '--text', 'foo (bar', '--any-order', '--db', Db]);
    FRec.Add(ID_07, Op.ExitCode <= MAX_CLEAN_EXIT, 'exit=' + IntToStr(Op.ExitCode));
    FRec.Add(ID_08, Hits(Fx, Db, ['older', '--substring'], Keep).Count >= 1);
    var Dfm: TJSONArray:= Hits(Fx, Db, ['folder', '--source', 'dfm'], Keep);
    FRec.Add(ID_09, (Dfm.Count >= 1) and (TT5.CountWhere(Dfm, 'source', 'dfm') = Dfm.Count));
    FRec.Add(ID_10, TT5.CountWhere(Hits(Fx, Db, ['folder', '--substring'], Keep), 'text', 'Folder') = 0);
  finally
    Keep.Free;
    Fx.Free;
  end;
end;

procedure TDLT5cs1TextindexTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1TextindexTestsTest.T1TextindexTestsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TextindexTestsCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08, ID_09, ID_10]);
  TDUnitX.RegisterTestFixture(TDLT5cs1TextindexTestsTest);

end.
