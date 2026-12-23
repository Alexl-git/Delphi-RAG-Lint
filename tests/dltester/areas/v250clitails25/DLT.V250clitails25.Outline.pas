unit DLT.V250clitails25.Outline;

/// <summary>2.5 row OUTLINEMISSING25: `outline --in X --db D` for an X that is not on disk prints `ERROR: file not found: X`
/// and exits 2 (the CLI's not-found code, as query / context / usages). Before the fix an indexed-but-deleted file ended in a
/// FATAL EFileNotFoundException from the region scan.</summary>
/// <remarks>Category v250clitails25. Scratch project P.dproj with U1.pas; hermetic engine. Positive control: an existing file
/// still outlines (exit 0, its unit named).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The outline missing-file checks.</summary>
  [TestFixture]
  [Category('v250clitails25')]
  TDLV250clitails25Outline = class
  strict private
    FNeverOut: string;
    FNeverExit: Integer;
    FNamesakeOut: string;
    FNamesakeExit: Integer;
    FDeletedOut: string;
    FDeletedExit: Integer;
    FPresentOut: string;
    FPresentExit: Integer;
    FMissing: string;
    FDeleted: string;
  public
    /// <summary>Indexes the scratch project, then runs outline on a never-indexed missing path, on a deleted indexed file and on the present file.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>A missing path that no index holds: exit 2 and a clean message naming it.</summary>
    [Test] procedure NeverIndexedMissingFileIsCleanNotFound;
    /// <summary>RED on the base (FATAL EFileNotFoundException): an indexed file deleted from disk: exit 2 and a clean message naming it.</summary>
    [Test] procedure IndexedButDeletedFileIsCleanNotFound;
    /// <summary>A missing path whose file name an indexed unit shares (the leaf-name match): exit 2 and a clean message, no exception.</summary>
    [Test] procedure MissingPathWithIndexedNamesakeIsCleanNotFound;
    /// <summary>Positive control: an existing indexed file still outlines (exit 0, its unit named).</summary>
    [Test] procedure ExistingFileStillOutlines;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  NOT_FOUND = 2;

procedure TDLV250clitails25Outline.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v250olmiss');
  try
    Fx.Put('p\P.dproj', '<Project><ItemGroup><DCCReference Include="U1.pas"/><DCCReference Include="U2.pas"/></ItemGroup></Project>');
    Fx.Put('p\U1.pas', 'unit U1;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Fx.Put('p\U2.pas', 'unit U2;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    var Db: string:= Fx.P('p.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('p\P.dproj'), '--db', Db], {pHermetic=}True);
    FMissing:= Fx.P('p\NoSuchUnit.pas');
    FDeleted:= Fx.P('p\U2.pas');
    TFile.Delete(FDeleted);
    var RNever: TDLProcResult:= TT3.Go(Fx, ['outline', '--in', FMissing, '--db', Db], {pHermetic=}True);
    FNeverOut:= RNever.Both;
    FNeverExit:= RNever.ExitCode;
    var RNamesake: TDLProcResult:= TT3.Go(Fx, ['outline', '--in', Fx.P('p\sub\U1.pas'), '--db', Db], {pHermetic=}True);
    FNamesakeOut:= RNamesake.Both;
    FNamesakeExit:= RNamesake.ExitCode;
    var RDeleted: TDLProcResult:= TT3.Go(Fx, ['outline', '--in', FDeleted, '--db', Db], {pHermetic=}True);
    FDeletedOut:= RDeleted.Both;
    FDeletedExit:= RDeleted.ExitCode;
    var RPresent: TDLProcResult:= TT3.Go(Fx, ['outline', '--in', Fx.P('p\U1.pas'), '--db', Db], {pHermetic=}True);
    FPresentOut:= RPresent.Both;
    FPresentExit:= RPresent.ExitCode;
  finally
    Fx.Free;
  end;
end;

procedure TDLV250clitails25Outline.NeverIndexedMissingFileIsCleanNotFound;
begin
  Assert.AreEqual(NOT_FOUND, FNeverExit, 'exit code: ' + FNeverOut);
  Assert.IsTrue(FNeverOut.Contains(FMissing), 'names the path: ' + FNeverOut);
  Assert.IsFalse(FNeverOut.Contains('Exception'), 'no exception text: ' + FNeverOut);
end;

procedure TDLV250clitails25Outline.IndexedButDeletedFileIsCleanNotFound;
begin
  Assert.AreEqual(NOT_FOUND, FDeletedExit, 'exit code: ' + FDeletedOut);
  Assert.IsTrue(FDeletedOut.Contains('file not found: ' + FDeleted), 'names the path: ' + FDeletedOut);
  Assert.IsFalse(FDeletedOut.Contains('FATAL') or FDeletedOut.Contains('Exception'), 'no FATAL / exception text: ' + FDeletedOut);
end;

procedure TDLV250clitails25Outline.MissingPathWithIndexedNamesakeIsCleanNotFound;
begin
  Assert.AreEqual(NOT_FOUND, FNamesakeExit, 'exit code: ' + FNamesakeOut);
  Assert.IsTrue(FNamesakeOut.Contains('sub\U1.pas'), 'names the path: ' + FNamesakeOut);
  Assert.IsFalse(FNamesakeOut.Contains('FATAL') or FNamesakeOut.Contains('Exception'), 'no FATAL / exception text: ' + FNamesakeOut);
end;

procedure TDLV250clitails25Outline.ExistingFileStillOutlines;
begin
  Assert.AreEqual(0, FPresentExit, 'exit code: ' + FPresentOut);
  Assert.IsTrue(FPresentOut.Contains('U1'), 'the unit is named: ' + FPresentOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250clitails25Outline);

end.
