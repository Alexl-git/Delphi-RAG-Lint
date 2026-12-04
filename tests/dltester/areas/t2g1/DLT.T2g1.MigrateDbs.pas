unit DLT.T2g1.MigrateDbs;

/// <summary>`migrate-dbs`: dry run touches nothing; apply moves the DB and its WAL siblings into the project's _D-RAG folder and writes
/// a .gitignore; the manifest Save round-trips every sibling field, is atomic, plain UTF-8 without BOM, CRLF; a locked DB aborts with
/// exit 2; a batch whose second move fails leaves the first section recorded on disk; a retry reconciles; an unhealthy reconcile is
/// refused; a failure after the move names the destination; a dll-win64 manifest is mirrored onto its dll-win32 sibling.</summary>
/// <remarks>Twin of tests\autotest\run_migrate_dbs.ps1, complete (49 checks, one test each). All scratch folders live under one
/// TDLWorkDir of the run root. The `index --all --dry-run` plan reads are in-process too. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_migrate_dbs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1MigrateDbsTest = class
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
    procedure G1MigrateDbsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.T2g1.Common;

const
  UNIT_TEXT = 'unit %s;'#10'interface'#10'implementation'#10'end.'#10;

/// <summary>Creates a project folder holding one dproj and one unit.</summary>
procedure MakeProj(pFx: TC4Fx; const pDir, pName: string);
begin
  pFx.Put(pDir + '\' + pName + '.dproj', '<Project/>');
  pFx.Put(pDir + '\' + pName + '.pas', Format(UNIT_TEXT, [pName]));
end;

/// <summary>One engine run (merged output) and its exit code.</summary>
function Mig(pFx: TC4Fx; const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TC4Res:= pFx.Run(pArgs);
  pCode:= R.Code;
  Result:= R.Out;
end;

/// <summary>The db value of a section of a manifest file read back from disk.</summary>
function SavedDb(const pCfg, pName: string): string;
begin
  var J: TJSONValue:= TT2g.ReadJson(pCfg);
  try
    Result:= C4Str(TT2g.Section(J, pName), 'db');
  finally
    J.Free;
  end;
end;

/// <summary>The db of a section of the `index --all --dry-run --json` plan.</summary>
function PlanDb(pFx: TC4Fx; const pCfg, pName: string): string;
begin
  Result:= '<no plan>';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TT2g.Eng(pFx, ['index', '--all', '--dry-run', '--json', '--config', pCfg]).StdOut);
  try
    for var S: TJSONObject in C4Objs(J, 'sections') do
      if SameText(C4Str(S, 'name'), pName) then
        Exit(C4Str(S, 'db'));
  finally
    J.Free;
  end;
end;

procedure TDLT2g1MigrateDbsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1migdbs');
  try
    var Code: Integer;
    MakeProj(Fx, 'proj', 'App');
    Fx.Put('out\keep.txt', 'x');
    var OldDb: string:= Fx.P('out\Old-App.sqlite');
    Fx.Run(['index', Fx.P('proj'), '--db', OldDb]);
    FRec.Add('fixture', TFile.Exists(OldDb), 'no index at ' + OldDb);
    var Before: string:= TT2g.Eng(Fx, ['query', '--db', OldDb, '--name', 'App', '--json']).StdOut;
    TDirectory.CreateDirectory(Fx.P('otherlib'));
    var Cfg: string:= Fx.P('drag-lint.json');
    TFile.WriteAllText(Cfg, '{"indexes":{"outDir":"' + TT2g.JEsc(Fx.P('out')) + '","sections":[{"name":"Old-App","db":"Old-App.sqlite",' +
      '"include":["' + TT2g.JEsc(Fx.P('proj\App.dproj')) + '"],"exclude":["*.bak"],"includeOnly":["*.pas","*.dfm"],"useIgnoreFiles":false,' +
      '"platforms":["Win64"],"dedupAgainst":["OtherLib"]},{"name":"OtherLib","include":["' + TT2g.JEsc(Fx.P('otherlib')) + '"]}]}}', TEncoding.ASCII);
    var NewDb: string:= Fx.P('proj\_D-RAG\App.sqlite');

    var Dry: string:= Mig(Fx, ['migrate-dbs', '--config', Cfg], Code);
    FRec.Add('dry-exit', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('dry-names', Dry.ToLower.Contains(NewDb.ToLower), 'target ' + NewDb + ' not in: ' + Dry);
    FRec.Add('dry-moved-nothing', TFile.Exists(OldDb) and not TFile.Exists(NewDb), 'dry run moved the db');

    Mig(Fx, ['migrate-dbs', '--config', Cfg, '--apply'], Code);
    FRec.Add('apply-exit', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('db-moved', TFile.Exists(NewDb) and not TFile.Exists(OldDb), 'new=' + BoolToStr(TFile.Exists(NewDb), True) + ' old=' + BoolToStr(TFile.Exists(OldDb), True));
    FRec.Add('no-wal', not TFile.Exists(OldDb + '-wal'), 'a -wal file stayed behind');
    FRec.Add('gitignore', TFile.Exists(Fx.P('proj\_D-RAG\.gitignore')), 'no .gitignore in _D-RAG');
    FRec.Add('gitignore-all', TFile.Exists(Fx.P('proj\_D-RAG\.gitignore')) and (Fx.Text('proj\_D-RAG\.gitignore').Trim = '*'), 'the .gitignore is not just *');

    var J: TJSONValue:= TT2g.ReadJson(Cfg);
    try
      var Sec: TJSONObject:= TT2g.Section(J, 'Old-App');
      FRec.Add('rt-db', C4Str(Sec, 'db') = '', 'db still: ' + C4Str(Sec, 'db'));
      FRec.Add('rt-exclude', string.Join(',', C4Strs(Sec, 'exclude')) = '*.bak', 'exclude: ' + string.Join(',', C4Strs(Sec, 'exclude')));
      FRec.Add('rt-includeOnly', string.Join(',', C4Strs(Sec, 'includeOnly')) = '*.pas,*.dfm', 'includeOnly: ' + string.Join(',', C4Strs(Sec, 'includeOnly')));
      FRec.Add('rt-useIgnoreFiles', (Sec <> nil) and (Sec.FindValue('useIgnoreFiles') is TJSONFalse), 'useIgnoreFiles lost or not false');
      FRec.Add('rt-platforms', string.Join(',', C4Strs(Sec, 'platforms')) = 'Win64', 'platforms: ' + string.Join(',', C4Strs(Sec, 'platforms')));
      FRec.Add('rt-dedupAgainst', string.Join(',', C4Strs(Sec, 'dedupAgainst')) = 'OtherLib', 'dedupAgainst: ' + string.Join(',', C4Strs(Sec, 'dedupAgainst')));
    finally
      J.Free;
    end;

    var Atomic: string:= Mig(Fx, ['selftest', 'manifest-save-atomic'], Code);
    FRec.Add('save-atomic', Atomic.Contains('SAVEATOMIC-OK'), 'selftest output: ' + Atomic);
    var CfgBytes: TBytes:= TFile.ReadAllBytes(Cfg);
    FRec.Add('no-bom', not TT2g.HasBom(CfgBytes), 'the manifest starts with EF BB BF');
    FRec.Add('crlf', not TT2g.HasLoneLf(CfgBytes), 'the manifest holds a lone LF');

    var After: string:= TT2g.Eng(Fx, ['query', '--db', NewDb, '--name', 'App', '--json']).StdOut;
    FRec.Add('still-answers', After.Trim = Before.Trim, 'the moved index answers differently');
    FRec.Add('plan-derived', TT2g.Eng(Fx, ['index', '--all', '--dry-run', '--json', '--config', Cfg]).StdOut.Contains('_D-RAG'), 'the plan does not name _D-RAG');
    Mig(Fx, ['migrate-dbs', '--config', Cfg, '--apply'], Code);
    FRec.Add('second-noop', Code = 0, 'exit=' + IntToStr(Code));

    // 5. a locked DB aborts with exit 2 and names the file
    var Lock: TFileStream:= TFileStream.Create(NewDb, fmOpenReadWrite or fmShareExclusive);
    try
      var Cfg2: string:= Fx.P('locked.json');
      TFile.WriteAllText(Cfg2, '{"indexes":{"outDir":"' + TT2g.JEsc(Fx.P('out')) + '","sections":[{"name":"Old-App","db":"' + TT2g.JEsc(NewDb) +
        '","include":["' + TT2g.JEsc(Fx.P('proj\App.dproj')) + '"]}]}}', TEncoding.ASCII);
      var Locked: string:= Mig(Fx, ['migrate-dbs', '--config', Cfg2, '--apply'], Code);
      FRec.Add('lock-exit2', Code = 2, 'exit=' + IntToStr(Code));
      FRec.Add('lock-names', Locked.ToLower.Contains('app.sqlite'), 'the error does not name App.sqlite: ' + Locked);
      Mig(Fx, ['migrate-dbs', '--config', Cfg2], Code);
      FRec.Add('dry-while-locked', Code = 0, 'exit=' + IntToStr(Code));
    finally
      Lock.Free;
    end;

    // 6. batch: A moves, B (not a database) fails
    MakeProj(Fx, 'w2\A', 'A');
    MakeProj(Fx, 'w2\B', 'B');
    TDirectory.CreateDirectory(Fx.P('w2\out'));
    var Adb: string:= Fx.P('w2\out\A.sqlite');
    var Bdb: string:= Fx.P('w2\out\B.sqlite');
    Fx.Run(['index', Fx.P('w2\A'), '--db', Adb]);
    TFile.WriteAllText(Bdb, 'not a sqlite file', TEncoding.ASCII);
    var Cfg3: string:= Fx.P('w2\drag-lint.json');
    TFile.WriteAllText(Cfg3, '{"indexes":{"outDir":"' + TT2g.JEsc(Fx.P('w2\out')) + '","sections":[{"name":"A","db":"A.sqlite","include":["' +
      TT2g.JEsc(Fx.P('w2\A\A.dproj')) + '"]},{"name":"B","db":"B.sqlite","include":["' + TT2g.JEsc(Fx.P('w2\B\B.dproj')) + '"]}]}}', TEncoding.ASCII);
    var Adst: string:= Fx.P('w2\A\_D-RAG\A.sqlite');
    var Bdst: string:= Fx.P('w2\B\_D-RAG\B.sqlite');
    Mig(Fx, ['migrate-dbs', '--config', Cfg3, '--apply'], Code);
    FRec.Add('b-exit1', Code = 1, 'exit=' + IntToStr(Code));
    FRec.Add('b-A-moved', TFile.Exists(Adst) and not TFile.Exists(Adb), 'section A did not move');
    FRec.Add('b-B-stays', TFile.Exists(Bdb), 'section B left its place');
    FRec.Add('b-A-ondisk', SavedDb(Cfg3, 'A') = '', 'A still has db=' + SavedDb(Cfg3, 'A'));
    FRec.Add('b-B-ondisk', SavedDb(Cfg3, 'B') = 'B.sqlite', 'B has db=' + SavedDb(Cfg3, 'B'));
    FRec.Add('b-plan-A', SameText(PlanDb(Fx, Cfg3, 'A'), Adst), 'plan A db=' + PlanDb(Fx, Cfg3, 'A') + ' want ' + Adst);

    // 7. retry after B was fixed up front
    TFile.Delete(Bdb);
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Bdst));
    Fx.Run(['index', Fx.P('w2\B'), '--db', Bdst]);
    var Retry: string:= Mig(Fx, ['migrate-dbs', '--config', Cfg3, '--apply'], Code);
    FRec.Add('r-exit0', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('r-reconcile', C4Rx(Retry, 'RECONCIL') and not C4Rx(Retry, 'never built'), 'retry output: ' + Retry);
    FRec.Add('r-plan-B', SameText(PlanDb(Fx, Cfg3, 'B'), Bdst), 'plan B db=' + PlanDb(Fx, Cfg3, 'B') + ' want ' + Bdst);

    // 8. the reconcile branch must not launder an unhealthy database
    MakeProj(Fx, 'w3\C', 'C');
    var Cdst: string:= Fx.P('w3\C\_D-RAG\C.sqlite');
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Cdst));
    TFile.WriteAllText(Cdst, 'not a sqlite file', TEncoding.ASCII);
    var CfgC: string:= Fx.P('w3\drag-lint.json');
    TFile.WriteAllText(CfgC, '{"indexes":{"outDir":"' + TT2g.JEsc(Fx.P('w3\out')) + '","sections":[{"name":"C","db":"' + TT2g.JEsc(Fx.P('w3\out\gone-C.sqlite')) +
      '","include":["' + TT2g.JEsc(Fx.P('w3\C\C.dproj')) + '"]}]}}', TEncoding.ASCII);
    var Bad: string:= Mig(Fx, ['migrate-dbs', '--config', CfgC, '--apply'], Code);
    FRec.Add('u-exit1', Code = 1, 'exit=' + IntToStr(Code));
    FRec.Add('u-notclaimed', not C4Rx(Bad, 'RECONCILED:'), 'claimed RECONCILED: ' + Bad);
    FRec.Add('u-integrity', C4Rx(Bad, 'integrity check'), 'no integrity-check report: ' + Bad);
    FRec.Add('u-manifest-alone', C4Rx(SavedDb(CfgC, 'C'), 'gone-C\.sqlite'), 'manifest db now ' + SavedDb(CfgC, 'C'));
    TFile.Delete(Cdst);
    Fx.Run(['index', Fx.P('w3\C'), '--db', Cdst]);
    var Good: string:= Mig(Fx, ['migrate-dbs', '--config', CfgC, '--apply'], Code);
    FRec.Add('h-exit0', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('h-reconciled', C4Rx(Good, 'RECONCIL'), 'no RECONCIL in: ' + Good);

    // 9. an exception strictly after a successful move
    MakeProj(Fx, 'w4\D', 'D');
    TDirectory.CreateDirectory(Fx.P('w4\out'));
    var Ddb: string:= Fx.P('w4\out\D.sqlite');
    Fx.Run(['index', Fx.P('w4\D'), '--db', Ddb]);
    var Ddst: string:= Fx.P('w4\D\_D-RAG\D.sqlite');
    TDirectory.CreateDirectory(Fx.P('w4\D\_D-RAG\.gitignore'));
    var CfgD: string:= Fx.P('w4\drag-lint.json');
    TFile.WriteAllText(CfgD, '{"indexes":{"outDir":"' + TT2g.JEsc(Fx.P('w4\out')) + '","sections":[{"name":"D","db":"D.sqlite","include":["' +
      TT2g.JEsc(Fx.P('w4\D\D.dproj')) + '"]}]}}', TEncoding.ASCII);
    var Post: string:= Mig(Fx, ['migrate-dbs', '--config', CfgD, '--apply'], Code);
    FRec.Add('p-exit1', Code = 1, 'exit=' + IntToStr(Code));
    FRec.Add('p-moved', TFile.Exists(Ddst) and not TFile.Exists(Ddb), 'the file did not move');
    FRec.Add('p-names-dest', Post.ToLower.Contains(Ddst.ToLower), 'the message does not name ' + Ddst + ': ' + Post);
    FRec.Add('p-already-moved', C4Rx(Post, 'ALREADY MOVED'), 'no ALREADY MOVED in: ' + Post);
    FRec.Add('p-manifest', SavedDb(CfgD, 'D') = '', 'manifest db is ' + SavedDb(CfgD, 'D'));
    var RetryD: string:= Mig(Fx, ['migrate-dbs', '--config', CfgD, '--apply'], Code);
    FRec.Add('pr-exit0', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('pr-nofalse', not C4Rx(RetryD, 'RECONCIL') and not C4Rx(RetryD, 'OK \('), 'false health claim: ' + RetryD);

    // 10. a dll-win64 manifest is mirrored onto its dll-win32 sibling
    TDirectory.CreateDirectory(Fx.P('w5\dll-win64'));
    TDirectory.CreateDirectory(Fx.P('w5\dll-win32'));
    MakeProj(Fx, 'w5\E', 'E');
    TDirectory.CreateDirectory(Fx.P('w5\out'));
    Fx.Run(['index', Fx.P('w5\E'), '--db', Fx.P('w5\out\E.sqlite')]);
    var Cfg64: string:= Fx.P('w5\dll-win64\drag-lint.json');
    var Cfg32: string:= Fx.P('w5\dll-win32\drag-lint.json');
    var Head: string:= '{"indexes":{"outDir":"' + TT2g.JEsc(Fx.P('w5\out')) + '","sections":[{"name":"E","db":"E.sqlite","include":["' + TT2g.JEsc(Fx.P('w5\E\E.dproj')) + '"]}';
    TFile.WriteAllText(Cfg64, Head + ']}}', TEncoding.ASCII);
    Mig(Fx, ['migrate-dbs', '--config', Cfg64, '--apply'], Code);
    FRec.Add('10a-exit', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('10a-nofab', not TFile.Exists(Cfg32), 'a win32 sibling was fabricated');
    TFile.WriteAllText(Cfg32, '{ "note": "STALE-DOES-NOT-MATCH" }', TEncoding.ASCII);
    MakeProj(Fx, 'w5\F', 'F');
    Fx.Run(['index', Fx.P('w5\F'), '--db', Fx.P('w5\out\F.sqlite')]);
    TFile.WriteAllText(Cfg64, Head + ',{"name":"F","db":"F.sqlite","include":["' + TT2g.JEsc(Fx.P('w5\F\F.dproj')) + '"]}]}}', TEncoding.ASCII);
    var Mirror: string:= Mig(Fx, ['migrate-dbs', '--config', Cfg64, '--apply'], Code);
    FRec.Add('10b-exit', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('10b-identical', TFile.Exists(Cfg32) and C4SameBytes(TFile.ReadAllBytes(Cfg64), TFile.ReadAllBytes(Cfg32)), 'win32 sibling differs from win64');
    FRec.Add('10b-names', Mirror.ToLower.Contains(Cfg32.ToLower), 'output does not name ' + Cfg32 + ': ' + Mirror);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2g1MigrateDbsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1MigrateDbsTest.G1MigrateDbsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1MigrateDbsCheck', ['fixture', 'dry-exit', 'dry-names', 'dry-moved-nothing', 'apply-exit', 'db-moved', 'no-wal', 'gitignore', 'gitignore-all',
    'rt-db', 'rt-exclude', 'rt-includeOnly', 'rt-useIgnoreFiles', 'rt-platforms', 'rt-dedupAgainst', 'save-atomic', 'no-bom', 'crlf', 'still-answers', 'plan-derived',
    'second-noop', 'lock-exit2', 'lock-names', 'dry-while-locked', 'b-exit1', 'b-A-moved', 'b-B-stays', 'b-A-ondisk', 'b-B-ondisk', 'b-plan-A', 'r-exit0', 'r-reconcile', 'r-plan-B',
    'u-exit1', 'u-notclaimed', 'u-integrity', 'u-manifest-alone', 'h-exit0', 'h-reconciled', 'p-exit1', 'p-moved', 'p-names-dest', 'p-already-moved', 'p-manifest',
    'pr-exit0', 'pr-nofalse', '10a-exit', '10a-nofab', '10b-exit', '10b-identical', '10b-names']);
  TDUnitX.RegisterTestFixture(TDLT2g1MigrateDbsTest);

end.
