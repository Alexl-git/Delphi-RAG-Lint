unit DLT.V311tails.IndexFiles;

/// <summary>What an index run leaves behind, and what it does not do when there is nothing to do.</summary>
/// <remarks>Before 2.11 the branch answers of an include file, and the list of includes of a unit, stayed in the index after the files were
/// gone, also with --rebuild; `--library-db none` resolved every call again although no file had changed; a query for a lone emoji found
/// nothing. Also here: a field of a class nested in a private section is not public. Fixture written by the test. Category v311tails.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Index runs on a small project of three units.</summary>
  [TestFixture]
  [Category('v311tails')]
  TDLTV311tailsIndexFilesTest = class
  strict private
    FWork: string;
    procedure Write(const pName: string; const pLines: TArray<string>);
    procedure WriteProgram(const pUnits: string);
    function Db: string;
    /// <summary>index --project with these additional arguments; stdout and stderr.</summary>
    function Index(const pArgs: TArray<string>): string;
    /// <summary>'table.column ...': every text column that still has the word zork.</summary>
    function PlacesWithZork: string;
  public
    /// <summary>Makes the work folder with the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A unit and its include file are deleted: no row of any table names them after the next run.</summary>
    /// <param name="pFlag">'' = the usual run, else --rebuild.</param>
    [Test]
    [TestCase('Incremental', '')]
    [TestCase('Rebuild', '--rebuild')]
    procedure DeletedFiles_LeaveNoRow(const pFlag: string);
    /// <summary>A second run with --library-db none and no changed file does not resolve the calls.</summary>
    [Test] procedure NothingChanged_ResolvesNothing;
    /// <summary>Control: a changed file is resolved, and its new call is known.</summary>
    [Test] procedure OneFileChanged_IsResolved;
    /// <summary>--db .\x\y.sqlite with a folder that is not there: the folder is made.</summary>
    /// <param name="pDb">The value of --db.</param>
    [Test]
    [TestCase('Slash', './new/deep/y.sqlite')]
    [TestCase('Backslash', '.\new\deep\y.sqlite')]
    procedure MissingFolder_IsMade(const pDb: string);
    /// <summary>A text is found by an emoji or by signs alone; a word is found as before.</summary>
    /// <param name="pMode">'' or the switch for another kind of search.</param>
    [Test]
    [TestCase('Phrase', '')]
    [TestCase('AnyOrder', '--any-order')]
    [TestCase('Substring', '--substring')]
    procedure Text_FindsWhatHasNoWord(const pMode: string);
    /// <summary>public-field is silent on classes nested in a private section, and reports the one in a public section.</summary>
    [Test] procedure PublicField_NotInAPrivateSection;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T4fs1.Sqlite,
  DLT.WorkDir;

const
  WORD_GONE = 'zork';
  EMOJI = #$D83D#$DE00;
  { for each text column of each ordinary table one line: table|column }
  SQL_TEXT_COLUMNS = 'SELECT group_concat(m.name || ''|'' || p.name, '','') FROM sqlite_master m, pragma_table_info(m.name) p ' +
    'WHERE m.type = ''table'' AND m.name NOT LIKE ''%fts%'' AND p.type LIKE ''%TEXT%''';

procedure TDLTV311tailsIndexFilesTest.Write(const pName: string; const pLines: TArray<string>);
begin
  TDirectory.CreateDirectory(ExtractFilePath(TPath.Combine(FWork, pName)));
  TFile.WriteAllText(TPath.Combine(FWork, pName), string.Join(#13#10, pLines) + #13#10, TEncoding.UTF8);
end;

procedure TDLTV311tailsIndexFilesTest.WriteProgram(const pUnits: string);
begin
  Write('App.dpr', ['program App;', 'uses', pUnits + ';', 'begin', 'end.']);
end;

function TDLTV311tailsIndexFilesTest.Db: string;
begin
  Result:= TPath.Combine(FWork, 'app.sqlite');
end;

function TDLTV311tailsIndexFilesTest.Index(const pArgs: TArray<string>): string;
begin
  var Answer:= TDLEngine.Run(TArray<string>.Create('index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', Db, '--library-db', 'none') + pArgs, FWork);
  Result:= Answer.StdOut + Answer.StdErr;
  Assert.AreEqual(0, Answer.ExitCode, Result);
end;

procedure TDLTV311tailsIndexFilesTest.Setup;
begin
  FWork:= TDLWorkDir.New('v311tails');
  Write('uKeep.pas', ['unit uKeep;', 'interface', 'procedure Keep;', 'procedure Other;', 'implementation', 'procedure Other;', 'begin', 'end;',
    'procedure Keep;', 'begin', '  Other;', 'end;', 'end.']);
  Write('gone\zork.inc', ['{$IFDEF ZORK}', 'const A = 1;', '{$ELSE}', 'const A = 2;', '{$ENDIF}']);
  Write('gone\uzork.pas', ['unit uzork;', 'interface', 'uses uKeep;', '{$I zork.inc}', 'type', '  /// <summary>zork doc</summary>', '  TZork = class',
    '    procedure Run;', '  end;', 'resourcestring', '  RS_ZORK = ''zork text'';', 'implementation', 'procedure TZork.Run;', 'begin', '  Keep;', 'end;',
    'end.']);
  WriteProgram('  uKeep in ''uKeep.pas'', uzork in ''gone\uzork.pas''');
end;

procedure TDLTV311tailsIndexFilesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV311tailsIndexFilesTest.PlacesWithZork: string;
begin
  Result:= '';
  for var Place in TT4fSqlite.Scalar(Db, SQL_TEXT_COLUMNS).Split([',']) do
  begin
    var Parts:= Place.Split(['|']);
    if TT4fSqlite.Scalar(Db, Format('SELECT count(*) FROM "%s" WHERE lower("%s") LIKE ''%%%s%%''', [Parts[0], Parts[1], WORD_GONE])) <> '0' then
      Result:= Result + Parts[0] + '.' + Parts[1] + ' ';
  end;
end;

procedure TDLTV311tailsIndexFilesTest.DeletedFiles_LeaveNoRow(const pFlag: string);
begin
  Index([]);
  var Before:= PlacesWithZork;
  Assert.Contains(Before, 'files.path', 'premise: the scan sees the rows');
  Assert.Contains(Before, 'pp_inc_variants.inc_path', 'premise: the include file has branch answers');
  TDirectory.Delete(TPath.Combine(FWork, 'gone'), True);
  WriteProgram('  uKeep in ''uKeep.pas''');
  if pFlag = '' then
    Index([])
  else
    Index([pFlag]);
  Assert.AreEqual('', PlacesWithZork);
end;

procedure TDLTV311tailsIndexFilesTest.NothingChanged_ResolvesNothing;
begin
  Index([]);
  var Said:= Index([]);
  Assert.Contains(Said, 'stage: calls -- skipped', Said);
  Assert.DoesNotContain(Said, 'WHOLE-DB', Said);
end;

procedure TDLTV311tailsIndexFilesTest.OneFileChanged_IsResolved;
const
  SQL_EDGES = 'SELECT count(*) FROM call_edges';
begin
  Index([]);
  var Before:= TT4fSqlite.Scalar(Db, SQL_EDGES).ToInteger;
  var FileName:= TPath.Combine(FWork, 'uKeep.pas');
  TFile.WriteAllText(FileName, TFile.ReadAllText(FileName).Replace('  Other;', '  Other;'#13#10'  Other;'), TEncoding.ASCII);
  Index([]);
  Assert.AreEqual(Before + 1, TT4fSqlite.Scalar(Db, SQL_EDGES).ToInteger);
end;

procedure TDLTV311tailsIndexFilesTest.MissingFolder_IsMade(const pDb: string);
begin
  var Answer:= TDLEngine.Run(['index', '--project', 'App.dpr', '--db', pDb, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Answer.ExitCode, Answer.StdOut + Answer.StdErr);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FWork, 'new\deep\y.sqlite')), Answer.StdOut + Answer.StdErr);
end;

procedure TDLTV311tailsIndexFilesTest.Text_FindsWhatHasNoWord(const pMode: string);

  function Finds(const pQuery: string): Boolean;
  begin
    var Args: TArray<string>:= ['query', '--text', pQuery, '--db', Db];
    if pMode <> '' then
      Args:= Args + [pMode];
    Result:= TDLEngine.Run(Args, FWork).StdOut.Contains('uFace.pas');
  end;

begin
  Write('uFace.pas', ['unit uFace;', 'interface', 'const', '  FACE = ''done ' + EMOJI + ' well'';', '  ARROW = ''from => to'';', 'implementation', 'end.']);
  WriteProgram('  uFace in ''uFace.pas''');
  Index([]);
  Assert.IsTrue(Finds(EMOJI), 'an emoji alone');
  Assert.IsTrue(Finds('=>'), 'signs alone');
  Assert.IsTrue(Finds('done'), 'control: a word');
  Assert.IsFalse(Finds(#$D83D#$DE80), 'control: another emoji');
  Assert.IsFalse(Finds('<='), 'control: other signs');
end;

procedure TDLTV311tailsIndexFilesTest.PublicField_NotInAPrivateSection;
const
  NESTED = '    type'#13#10'      %s = class'#13#10'      public'#13#10'        %s: Integer;'#13#10'        procedure Run;'#13#10'      end;'#13#10 +
    '      %0:sBare = class'#13#10'        %1:sBare: Integer;'#13#10'        procedure Run;'#13#10'      end;';
begin
  Write('uNest.pas', ['unit uNest;', 'interface', 'type', '  TOuter = class', '  strict private', Format(NESTED, ['TA', 'InStrict']), '  private',
    Format(NESTED, ['TB', 'InPrivate']), '  public', Format(NESTED, ['TC', 'InPublic']), '  end;', 'implementation', 'end.']);
  var Answer:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'uNest.pas'), '--rules-dir', TDLPaths.Repo('rules'), '--rule', 'public-field', '--library-db', 'none'], FWork);
  var Lines:= TFile.ReadAllLines(TPath.Combine(FWork, 'uNest.pas'));
  var Found:= '';
  for var I:= 0 to High(Lines) do
    if Answer.StdOut.Contains(Format('uNest.pas:%d:', [I + 1])) then
      Found:= Found + Lines[I].Trim + ' ';
  Assert.AreEqual('InPublic: Integer; InPublicBare: Integer; ', Found, Answer.StdOut + Answer.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311tailsIndexFilesTest);

end.