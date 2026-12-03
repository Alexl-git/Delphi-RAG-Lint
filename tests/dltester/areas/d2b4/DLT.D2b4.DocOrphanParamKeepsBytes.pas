unit DLT.D2b4.DocOrphanParamKeepsBytes;

/// <summary>document --apply keeps multi-name / var-prefixed param tags byte for byte and marks a true orphan (run_doc_orphan_param_keeps_bytes.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_orphan_param_keeps_bytes.ps1 (11 checks -> 11 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>E-DOC-ORPHAN-PARAM: tags the signature does not name one-to-one (twin of run_doc_orphan_param_keeps_bytes.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocOrphanParamKeepsBytesTest = class
  strict private
    FFx: TD4Fx;
    FIndexExit: Integer;
    FDocExit: Integer;
    FText: string;
    FSame: Boolean;
  public
    /// <summary>Stages the fixture, applies document twice.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: index built.</summary>
    [Test] procedure SetupIndexBuilt;
    /// <summary>setup: document --apply ran.</summary>
    [Test] procedure SetupDocumentRan;
    /// <summary>MULTI tag keeps its bytes.</summary>
    [Test] procedure MultiKeepsBytes;
    /// <summary>MULTI no "no longer exists" on it.</summary>
    [Test] procedure MultiNotStale;
    /// <summary>MULTI no auto tag for S.</summary>
    [Test] procedure MultiNoAutoTagS;
    /// <summary>MULTI no auto tag for WordDelims.</summary>
    [Test] procedure MultiNoAutoTagWordDelims;
    /// <summary>PREFIX var Pos keeps its bytes.</summary>
    [Test] procedure PrefixKeepsBytes;
    /// <summary>PREFIX no auto tag for Pos.</summary>
    [Test] procedure PrefixNoAutoTagPos;
    /// <summary>ORPHAN true orphan IS marked (positive control).</summary>
    [Test] procedure OrphanMarked;
    /// <summary>ORPHAN keeps its inner blanks.</summary>
    [Test] procedure OrphanKeepsBlanks;
    /// <summary>FIXED second apply is byte-identical.</summary>
    [Test] procedure SecondApplyIdentical;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.SetupFixture;
begin
  FFx:= TD4.Stage('orphanparam', 'uWp', [
    'unit uWp;', 'interface',
    '/// <summary>Finds a word.</summary>',
    '/// <param name="N"> (count) </param>',
    '/// <param name="S, WordDelims"> (string) </param>',
    '/// <param name="var Pos"> (cardinal) </param>',
    '/// <param name="Gone"> (old) </param>',
    'function WordPosition(const N: cardinal; const S, WordDelims: string; var Pos: cardinal): Integer;',
    'implementation',
    'function WordPosition(const N: cardinal; const S, WordDelims: string; var Pos: cardinal): Integer;',
    'begin', '  Result:= 0;', 'end;', 'end.']);
  FIndexExit:= TD4.Reindex(FFx);
  TD4.Doc(FFx, ['--unit', FFx.Pas, '--apply'], FDocExit);
  FText:= TD1.Get(FFx.Pas);
  var H0: string:= TD1.Md5(FFx.Pas);
  var Ignored: Integer;
  TD4.Doc(FFx, ['--unit', FFx.Pas, '--apply'], Ignored);
  FSame:= H0 = TD1.Md5(FFx.Pas);
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.SetupIndexBuilt;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit');
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.SetupDocumentRan;
begin
  Assert.AreEqual(0, FDocExit, 'document exit');
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.MultiKeepsBytes;
begin
  Assert.IsTrue(FText.Contains('/// <param name="S, WordDelims"> (string) </param>'), FText);
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.MultiNotStale;
begin
  Assert.IsFalse(TD1.M(FText, 'WordDelims"[^\r\n]*no longer exists'), 'MULTI marked stale');
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.MultiNoAutoTagS;
begin
  Assert.IsFalse(TD1.M(FText, '<param name="S"'), 'auto tag for S');
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.MultiNoAutoTagWordDelims;
begin
  Assert.IsFalse(TD1.M(FText, '<param name="WordDelims"'), 'auto tag for WordDelims');
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.PrefixKeepsBytes;
begin
  Assert.IsTrue(FText.Contains('/// <param name="var Pos"> (cardinal) </param>'), 'var Pos tag changed');
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.PrefixNoAutoTagPos;
begin
  Assert.IsFalse(TD1.M(FText, '<param name="Pos"'), 'auto tag for Pos');
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.OrphanMarked;
begin
  Assert.IsTrue(TD1.M(FText, 'name="Gone">[^\r\n]*no longer exists'), FText);
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.OrphanKeepsBlanks;
begin
  Assert.IsTrue(TD1.M(FText, 'name="Gone"> \(old\) </param>'), 'orphan lost its blanks');
end;

procedure TDLD2b4DocOrphanParamKeepsBytesTest.SecondApplyIdentical;
begin
  Assert.IsTrue(FSame, 'second apply changed bytes');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocOrphanParamKeepsBytesTest);

end.
