unit DLT.T2e1.DprUsesIgnoresComments;

/// <summary>A .dpr uses clause is read with comments scrubbed: units named only inside //, { } or (* *) comments are NOT indexed, and the clause is still read to its end past all three comments.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (6 Checks -> 6 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_dpr_uses_ignores_comments.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eDprUsesIgnoresCommentsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: all three commented-out units are real files.</summary>
    [Test] procedure CommentedUnitsAreRealFiles;
    /// <summary>uLive is indexed (the clause parsed at all).</summary>
    [Test] procedure LiveUnitIndexed;
    /// <summary>uAlsoLive is indexed (the clause parsed to its end, past all three comments).</summary>
    [Test] procedure UnitAfterCommentsIndexed;
    /// <summary>uSlashOut (// comment) is NOT indexed.</summary>
    [Test] procedure SlashCommentNotIndexed;
    /// <summary>uBraceOut ({ } comment) is NOT indexed.</summary>
    [Test] procedure BraceCommentNotIndexed;
    /// <summary>uParenOut ((* *) comment) is NOT indexed.</summary>
    [Test] procedure ParenStarCommentNotIndexed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function InIndex(const pFiles, pUnit: string): Boolean;
begin
  Result:= pFiles.Contains(pUnit + '.pas');
end;

procedure TDLT2eDprUsesIgnoresCommentsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('dprcomm');
  for var U: string in ['uLive', 'uAlsoLive', 'uSlashOut', 'uBraceOut', 'uParenOut'] do
    TT2e.Put(TPath.Combine(FWork, U + '.pas'), 'unit ' + U + ';' + sLineBreak + 'interface' + sLineBreak + 'procedure ' + U + '_Marker;' + sLineBreak +
      'implementation' + sLineBreak + 'procedure ' + U + '_Marker;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + 'end.' + sLineBreak);
  TT2e.Put(TPath.Combine(FWork, 'App.dpr'), '''
    program App;
    { This program uses several units. The word above is deliberate: it used to
      anchor the uses-clause search all by itself. }
    uses
      uLive in 'uLive.pas',
      // uSlashOut in 'uSlashOut.pas',
      { uBraceOut in 'uBraceOut.pas', }
      (* uParenOut in 'uParenOut.pas', *)
      uAlsoLive in 'uAlsoLive.pas';
    begin
      uLive_Marker;
      uAlsoLive_Marker;
    end.
    ''');
  var Db: string:= TPath.Combine(FWork, 'app.sqlite');
  var Ix: TDLRunResult:= TT2e.Eng(['index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', Db, '--platform', 'Win64', '--quiet'], FWork);
  Assert.AreEqual(0, Ix.ExitCode, 'index exit: ' + Ix.Both);
  var Files: string:= TT2e.Eng(['selftest', 'files', '--db', Db], FWork).Both;
  FO.Rec('CommentedUnitsAreRealFiles', TFile.Exists(TPath.Combine(FWork, 'uSlashOut.pas')) and TFile.Exists(TPath.Combine(FWork, 'uBraceOut.pas')) and TFile.Exists(TPath.Combine(FWork, 'uParenOut.pas')), 'their absence from the index would prove nothing');
  FO.Rec('LiveUnitIndexed', InIndex(Files, 'uLive'), Files);
  FO.Rec('UnitAfterCommentsIndexed', InIndex(Files, 'uAlsoLive'), 'a scrub swallowed the rest of the clause: ' + Files);
  FO.Rec('SlashCommentNotIndexed', not InIndex(Files, 'uSlashOut'), Files);
  FO.Rec('BraceCommentNotIndexed', not InIndex(Files, 'uBraceOut'), Files);
  FO.Rec('ParenStarCommentNotIndexed', not InIndex(Files, 'uParenOut'), Files);
end;

procedure TDLT2eDprUsesIgnoresCommentsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eDprUsesIgnoresCommentsTest.CommentedUnitsAreRealFiles;
begin
  FO.Expect('CommentedUnitsAreRealFiles');
end;

procedure TDLT2eDprUsesIgnoresCommentsTest.LiveUnitIndexed;
begin
  FO.Expect('LiveUnitIndexed');
end;

procedure TDLT2eDprUsesIgnoresCommentsTest.UnitAfterCommentsIndexed;
begin
  FO.Expect('UnitAfterCommentsIndexed');
end;

procedure TDLT2eDprUsesIgnoresCommentsTest.SlashCommentNotIndexed;
begin
  FO.Expect('SlashCommentNotIndexed');
end;

procedure TDLT2eDprUsesIgnoresCommentsTest.BraceCommentNotIndexed;
begin
  FO.Expect('BraceCommentNotIndexed');
end;

procedure TDLT2eDprUsesIgnoresCommentsTest.ParenStarCommentNotIndexed;
begin
  FO.Expect('ParenStarCommentNotIndexed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eDprUsesIgnoresCommentsTest);

end.
