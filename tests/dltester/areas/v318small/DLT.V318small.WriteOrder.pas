unit DLT.V318small.WriteOrder;

/// <summary>A change of more than one file is written in the order of the file names (the .dfm before the .pas), not
/// in the order of a hash table, which changes with the folder.</summary>
/// <remarks>Category v318small. The write is made to fail through DRAGLINT_TEST_FAIL_WRITE_AT; the exception names
/// the file of that write.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TTextEditApplier.Apply, which convert-apply writes through.</summary>
  [TestFixture]
  [Category('v318small')]
  TDLTV318WriteOrderTest = class
  strict private
    FWork: string;
    function FailedAt(const pStem: string; pWriteNo: Integer; pPasFirst: Boolean): string;
  public
    /// <summary>Makes the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Over twelve pairs of names, write 1 is the .dfm and write 2 the .pas, whatever order the edits have.</summary>
    [Test] procedure Pair_IsWritten_DfmThenPas;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DRagLint.Core.BackupFile,
  DRagLint.Refactor.TextEdit,
  DLT.WorkDir;

const
  FAIL_AT = 'DRAGLINT_TEST_FAIL_WRITE_AT';
  PAIRS = 12;
  OLD_TEXT = 'one'#13#10;

procedure TDLTV318WriteOrderTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v318order');
end;

procedure TDLTV318WriteOrderTest.TearDownFixture;
begin
  SetEnvironmentVariable(FAIL_AT, nil);
  TDLWorkDir.Drop(FWork);
end;

function TDLTV318WriteOrderTest.FailedAt(const pStem: string; pWriteNo: Integer; pPasFirst: Boolean): string;
begin
  var Edits: TArray<TTextEdit>:= nil;
  var Exts: TArray<string>:= ['.dfm', '.pas'];
  if pPasFirst then Exts:= ['.pas', '.dfm'];
  for var Ext in Exts do
  begin
    var Edit:= Default(TTextEdit);
    Edit.FilePath:= TPath.Combine(FWork, pStem + Ext);
    Edit.Kind:= tekInsertLines;
    Edit.Text:= 'two';
    TDLWorkDir.WriteAsciiCrlf(Edit.FilePath, OLD_TEXT);
    Edits:= Edits + [Edit];
  end;
  Result:= '';
  SetEnvironmentVariable(FAIL_AT, PChar(IntToStr(pWriteNo)));
  try
    try
      TTextEditApplier.Apply(Edits, False);
    except
      on E: EWriteStopped do
      begin
        Result:= ExtractFileExt(E.Path);
        Assert.IsTrue(E.Restored, E.Message);
      end;
    end;
  finally
    SetEnvironmentVariable(FAIL_AT, nil);
  end;
  for var Edit in Edits do
    Assert.AreEqual(OLD_TEXT, TFile.ReadAllText(Edit.FilePath), Edit.FilePath);
end;

procedure TDLTV318WriteOrderTest.Pair_IsWritten_DfmThenPas;
begin
  for var I:= 1 to PAIRS do
  begin
    var Stem: string:= 'Form' + IntToStr(I);
    Assert.AreEqual('.dfm', FailedAt(Stem, 1, Odd(I)), Stem + ', write 1');
    Assert.AreEqual('.pas', FailedAt(Stem, 2, Odd(I)), Stem + ', write 2');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV318WriteOrderTest);

end.
