unit DLT.T5as4.FixStaleIndexGuard;

/// <summary>Twin of run_fix_stale_index_guard.ps1: the store-backed const-casing autofix must not corrupt a file that was edited after it was indexed (stale reference positions): the file stays identical up to letter case, no identifier is glued onto a keyword, the skip is reported.</summary>
/// <remarks>Fixture tests\autofix\fixtures\stale_index_guard.pas is indexed, a comment line is inserted above the use site WITHOUT re-indexing, then `lint-all --rule const-casing --fix --apply` runs with the config { "autofix": ["const-casing"], "naming": { "const_case": ["UPPER_CASE"] } }. 15 runner checks -> 15 tests, 1:1 (ids c01..c15). The engine is spawned in the scratch folder (lint-all --fix is fresh-process state). Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_fix_stale_index_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4FixStaleIndexGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes, shifts the file, runs the fix once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('stale-guard: index exits 0', 'c01')]
    [TestCase('stale-guard: db built', 'c02')]
    [TestCase('stale-guard: shifted file has else at the stale reference line 25', 'c03')]
    [TestCase('stale-guard: file differs from the original only in letter case (no corruption)', 'c04')]
    [TestCase('stale-guard: no identifier glued onto the then keyword', 'c05')]
    [TestCase('stale-guard: no identifier glued onto the else keyword', 'c06')]
    [TestCase('stale-guard: no identifier glued onto the do keyword', 'c07')]
    [TestCase('stale-guard: no identifier glued onto the begin keyword', 'c08')]
    [TestCase('stale-guard: no identifier glued onto the end keyword', 'c09')]
    [TestCase('stale-guard: if not Err then still intact', 'c10')]
    [TestCase('stale-guard: bare else line still intact', 'c11')]
    [TestCase('stale-guard: end. still intact', 'c12')]
    [TestCase('stale-guard: glyActive still present at both sites (any casing)', 'c13')]
    [TestCase('stale-guard: the stale-position skip is reported', 'c14')]
    [TestCase('stale-guard: exit code 0', 'c15')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  KEYWORDS: array[0..4] of string = ('then', 'else', 'do', 'begin', 'end');
  FIXTURE = 'tests\autofix\fixtures\stale_index_guard.pas';
  CONFIG_JSON = '{ "autofix": ["const-casing"], "naming": { "const_case": ["UPPER_CASE"] } }';
  INSERT_AT = 21;
  STALE_LINE = 25;
  SITES = 2;

procedure TDLT5as4FixStaleIndexGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Exe: string:= TDLPaths.EngineExe;
  var Work: string:= TDLWorkDir.New('t5staleguard');
  var SrcDir: string:= TPath.Combine(Work, 'src');
  TDirectory.CreateDirectory(SrcDir);
  var Target: string:= TDLWorkDir.CopyInto(TDLPaths.Repo(FIXTURE), SrcDir);
  var Db: string:= TPath.Combine(Work, 'stale.sqlite');
  var Cfg: string:= TPath.Combine(Work, 'drag-lint-lint.json');
  TDLWorkDir.WriteAsciiCrlf(Cfg, CONFIG_JSON);
  FRec.Add('c01', TDLProcess.Run(Exe, ['index', SrcDir, '--db', Db], Work).ExitCode = 0);
  FRec.Add('c02', TFile.Exists(Db));
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.AddStrings(TFile.ReadAllLines(Target, TEncoding.ANSI));
    Lines.Insert(INSERT_AT, '  { an edit made after the file was indexed }');
    var Sb: TStringBuilder:= TStringBuilder.Create;
    try
      for var L: string in Lines do
        Sb.Append(L).Append(#13#10);
      TFile.WriteAllText(Target, Sb.ToString, TEncoding.ASCII);
    finally
      Sb.Free;
    end;
  finally
    Lines.Free;
  end;
  var Before: string:= TFile.ReadAllText(Target, TEncoding.ANSI);
  FRec.Add('c03', SameText(TFile.ReadAllLines(Target, TEncoding.ANSI)[STALE_LINE - 1], '  else'));
  var R: TDLProcResult:= TDLProcess.Run(Exe, ['lint-all', '--db', Db, '--config', Cfg, '--rule', 'const-casing', '--fix', '--apply', '--quiet'], Work);
  var After: string:= TFile.ReadAllText(Target, TEncoding.ANSI);
  FRec.Add('c04', LowerCase(After) = LowerCase(Before), 'file differs beyond letter case');
  for var I: Integer:= 0 to High(KEYWORDS) do
    FRec.Add(Format('c%.2d', [5 + I]), not TRegEx.IsMatch(After, '\b' + KEYWORDS[I] + '[A-Za-z_]', [roIgnoreCase, roMultiLine]), After);  // dl:ok magic-literal@56cb -- REVIEWED 2026-12-07 DTEST5A runner expected count
  FRec.Add('c10', TRegEx.IsMatch(After, '^\s*if not Err then\s*$', [roIgnoreCase, roMultiLine]), After);
  FRec.Add('c11', TRegEx.IsMatch(After, '^\s*else\s*$', [roIgnoreCase, roMultiLine]), After);
  FRec.Add('c12', TRegEx.IsMatch(After, '^end\.\s*$', [roIgnoreCase, roMultiLine]), After);
  FRec.Add('c13', TRegEx.Matches(After, 'glyactive', [roIgnoreCase]).Count = SITES, After);
  FRec.Add('c14', TRegEx.IsMatch(R.Both, 'skipped', [roIgnoreCase]), R.Both);
  FRec.Add('c15', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
end;

procedure TDLT5as4FixStaleIndexGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4FixStaleIndexGuardTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4FixStaleIndexGuardTest);

end.
