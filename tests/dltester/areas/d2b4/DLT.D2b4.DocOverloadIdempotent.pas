unit DLT.D2b4.DocOverloadIdempotent;

/// <summary>document --unit --apply puts exactly one managed block above each overload and is idempotent (run_doc_overload_idempotent.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_overload_idempotent.ps1 (7 checks -> 7 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Bug A (ADP1): overloads must not stack blocks on the first declaration (twin of run_doc_overload_idempotent.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocOverloadIdempotentTest = class
  strict private
    FFx: TD4Fx;
    FEc: Integer;
    FEcJ: Integer;
    FBlockS: string;
    FBlockN: string;
    FJson: string;
    FSame: Boolean;
  public
    /// <summary>Applies twice and reads the blocks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>document --unit exit 0.</summary>
    [Test] procedure ExitZero;
    /// <summary>Log(const S: string) has EXACTLY ONE managed block.</summary>
    [Test] procedure StringOverloadOneBlock;
    /// <summary>Log(const N: Integer) has EXACTLY ONE managed block.</summary>
    [Test] procedure IntegerOverloadOneBlock;
    /// <summary>second apply: exit 0.</summary>
    [Test] procedure SecondExitZero;
    /// <summary>second apply: json parsed.</summary>
    [Test] procedure SecondJsonParsed;
    /// <summary>second apply: edits = 0.</summary>
    [Test] procedure SecondNoEdits;
    /// <summary>second apply: file byte-identical.</summary>
    [Test] procedure SecondIdentical;
  end;

implementation

uses
  System.JSON,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  BEGIN_MARK = '<!-- drag-lint:auto BEGIN -->';

procedure TDLD2b4DocOverloadIdempotentTest.SetupFixture;
begin
  FFx:= TD4.Stage('ovidem', 'uOverloadIdem', [
    'unit uOverloadIdem;', 'interface', 'type', 'TLogger = class', 'public',
    'procedure Log(const S: string); overload;', 'procedure Log(const N: Integer); overload;', 'end;',
    'implementation', 'procedure TLogger.Log(const S: string);', 'begin', 'Writeln(S);', 'end;',
    'procedure TLogger.Log(const N: Integer);', 'begin', 'Writeln(N);', 'end;', 'end.']);
  TD4.Doc(FFx, ['--unit', FFx.Pas, '--apply', '--no-backup'], FEc);
  var Text: string:= TD1.Get(FFx.Pas);
  FBlockS:= TD4.Block(Text, '^\s*procedure Log\(const S: string\); overload;\s*$');
  FBlockN:= TD4.Block(Text, '^\s*procedure Log\(const N: Integer\); overload;\s*$');
  var Before: string:= TD1.Md5(FFx.Pas);
  TD4.Reindex(FFx);
  FJson:= TD4.Doc(FFx, ['--unit', FFx.Pas, '--apply', '--no-backup', '--json'], FEcJ);
  FSame:= Before = TD1.Md5(FFx.Pas);
end;

procedure TDLD2b4DocOverloadIdempotentTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocOverloadIdempotentTest.ExitZero;
begin
  Assert.AreEqual(0, FEc, 'document --unit exit');
end;

procedure TDLD2b4DocOverloadIdempotentTest.StringOverloadOneBlock;
begin
  Assert.AreEqual(1, TD4.Count(FBlockS, BEGIN_MARK), FBlockS);
end;

procedure TDLD2b4DocOverloadIdempotentTest.IntegerOverloadOneBlock;
begin
  Assert.AreEqual(1, TD4.Count(FBlockN, BEGIN_MARK), FBlockN);
end;

procedure TDLD2b4DocOverloadIdempotentTest.SecondExitZero;
begin
  Assert.AreEqual(0, FEcJ, 'second apply exit');
end;

procedure TDLD2b4DocOverloadIdempotentTest.SecondJsonParsed;
var
  V: TJSONValue;
begin
  V:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.IsNotNull(V, FJson);
  finally
    V.Free;
  end;
end;

procedure TDLD2b4DocOverloadIdempotentTest.SecondNoEdits;
begin
  Assert.AreEqual('0', TD1.JField(FJson, 'edits'), FJson);
end;

procedure TDLD2b4DocOverloadIdempotentTest.SecondIdentical;
begin
  Assert.IsTrue(FSame, 'bytes differ after second apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocOverloadIdempotentTest);

end.
