unit DLT.D2b4.DocStaleAnchorReindexFileOnly;

/// <summary>The stale-anchor reindex-and-retry of document --unit re-reads only the unit's own file, never widening a project index (run_doc_stale_anchor_reindex_file_only.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_stale_anchor_reindex_file_only.ps1 (11 checks -> 11 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>D-2 reindex scope (twin of run_doc_stale_anchor_reindex_file_only.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocStaleAnchorReindexFileOnlyTest = class
  strict private
    FFx: TD4Fx;
    FBefore: string;
    FAfter: string;
    FP1: string;
    FP1Exit: Integer;
    FScanBefore: string;
    FScanAfter: string;
    FR1: string;
    FR1Exit: Integer;
    FDeclLine: Integer;
    FPrevDoc: Boolean;
    function IndexedFiles: string;
    function ScanType: string;
  public
    /// <summary>Runs the fresh and the stale document calls.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 fresh index: exit 0, an edit rendered.</summary>
    [Test] procedure P1Rendered;
    /// <summary>P1 fresh index: 3 files indexed.</summary>
    [Test] procedure P1ThreeFiles;
    /// <summary>P1 fresh index: scan_type project.</summary>
    [Test] procedure P1ScanProject;
    /// <summary>R1 stale own file, no --project: exit 0, applied.</summary>
    [Test] procedure R1Applied;
    /// <summary>R2 the D-2 reindex-and-retry ran.</summary>
    [Test] procedure R2RetryRan;
    /// <summary>R2 the reindex did not fail.</summary>
    [Test] procedure R2ReindexNotFailed;
    /// <summary>R3 same 3 files indexed.</summary>
    [Test] procedure R3SameFiles;
    /// <summary>R3 Loose.pas not indexed.</summary>
    [Test] procedure R3LooseNotIndexed;
    /// <summary>R3 scan_type still project.</summary>
    [Test] procedure R3ScanStillProject;
    /// <summary>R4 doc block directly above UseAlpha.</summary>
    [Test] procedure R4DocBlockAbove;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

const
  INDEXED_FILES = 3;

function TDLD2b4DocStaleAnchorReindexFileOnlyTest.IndexedFiles: string;
begin
  var Res:= TFX.Sql(FFx.Db, FFx.Work, 'SELECT path FROM files ORDER BY path');
  Result:= '';
  for var I: Integer:= 0 to Res.RowCount - 1 do
    Result:= Result + (if Result = '' then '' else ',') + TPath.GetFileName(Res.Cell(I, 'path'));
end;

function TDLD2b4DocStaleAnchorReindexFileOnlyTest.ScanType: string;
begin
  var Res:= TFX.Sql(FFx.Db, FFx.Work, 'SELECT value FROM schema_meta WHERE key = ''scan_type''');
  Result:= Res.Cell(0, 'value');
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.SetupFixture;
begin
  FFx:= TD4.NewFx('anchorfile');
  TD4.Put(FFx, 'Core.pas', ['unit Core;', 'interface', 'function Twice(const A: Integer): Integer;', 'implementation',
    'function Twice(const A: Integer): Integer;', 'begin', '  Result := A * 2;', 'end;', 'end.']);
  TD4.Put(FFx, 'App.pas', ['unit App;', 'interface', 'function UseAlpha(const A: Integer): Integer;', 'implementation',
    'uses Core;', 'function UseAlpha(const A: Integer): Integer;', 'begin', '  Result := Twice(A);', 'end;', 'end.']);
  TD4.Put(FFx, 'Fx.dpr', ['program Fx;', 'uses', '  Core in ''Core.pas'',', '  App in ''App.pas'';', 'begin', 'end.']);
  TD4.IndexProject(FFx, 'Fx.dpr');
  var App: string:= TPath.Combine(FFx.Dir, 'App.pas');
  FBefore:= IndexedFiles;
  FScanBefore:= ScanType;
  FP1:= TD4.Run(FFx, ['document', '--unit', App, '--db', FFx.Db], FP1Exit);
  TD1.Put(App, TD1.Get(App).Replace('interface' + #13#10, 'interface' + #13#10#13#10 + '// moved' + #13#10));
  TD4.Put(FFx, 'Loose.pas', ['unit Loose;', 'interface', 'procedure NotInTheProject;', 'implementation',
    'procedure NotInTheProject;', 'begin', 'end;', 'end.']);
  FR1:= TD4.Run(FFx, ['document', '--unit', App, '--db', FFx.Db, '--apply', '--no-backup'], FR1Exit);
  FAfter:= IndexedFiles;
  FScanAfter:= ScanType;
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(App));
  FDeclLine:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if TD1.M(Lines[I], '^function UseAlpha') then
    begin
      FDeclLine:= I;
      Break;
    end;
  FPrevDoc:= (FDeclLine > 0) and TD1.M(Lines[FDeclLine - 1], '^///');
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.P1Rendered;
begin
  Assert.IsTrue((FP1Exit = 0) and TD1.M(FP1, 'insert after line'), 'exit ' + IntToStr(FP1Exit));
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.P1ThreeFiles;
begin
  Assert.AreEqual(INDEXED_FILES, Integer(Length(FBefore.Split([',']))), FBefore);
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.P1ScanProject;
begin
  Assert.AreEqual('project', FScanBefore);
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.R1Applied;
begin
  Assert.IsTrue((FR1Exit = 0) and TD1.M(FR1, 'applied'), 'exit ' + IntToStr(FR1Exit));
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.R2RetryRan;
begin
  Assert.IsTrue(TD1.M(FR1, 'reindexing and retrying once'), FR1);
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.R2ReindexNotFailed;
begin
  Assert.IsFalse(TD1.M(FR1, 'reindex FAILED'), FR1);
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.R3SameFiles;
begin
  Assert.AreEqual(FBefore, FAfter);
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.R3LooseNotIndexed;
begin
  Assert.IsFalse(FAfter.Contains('Loose.pas'), FAfter);
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.R3ScanStillProject;
begin
  Assert.AreEqual('project', FScanAfter);
end;

procedure TDLD2b4DocStaleAnchorReindexFileOnlyTest.R4DocBlockAbove;
begin
  Assert.IsTrue(FPrevDoc, 'decl line ' + IntToStr(FDeclLine + 1));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocStaleAnchorReindexFileOnlyTest);

end.
