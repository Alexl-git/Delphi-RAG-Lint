unit DLT.Doc1.Generate;

/// <summary>document --qname dry-run previews without touching the file; --apply writes a structure-only comment with the facts block (run_doc_generate.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_generate.ps1 (12 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document --qname dry-run previews without touching the file; --apply writes a structure-only comment with the facts block (run_doc_generate.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1GenerateTest = class
  strict private
    FWork: string;
    FAction: string;
    FApplied: string;
    FUntouched: Boolean;
    FApplyOut: string;
    FBak: Boolean;
    FTxt: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>dry-run: json action = created.</summary>
    [Test] procedure DryRunActionCreated;
    /// <summary>dry-run: json applied = false.</summary>
    [Test] procedure DryRunNotApplied;
    /// <summary>dry-run: file NOT modified.</summary>
    [Test] procedure DryRunFileUntouched;
    /// <summary>apply: reports created + edits applied.</summary>
    [Test] procedure ApplyReportsCreated;
    /// <summary>apply: .bak written.</summary>
    [Test] procedure ApplyWritesBak;
    /// <summary>comment: NO summary tag (nothing to say).</summary>
    [Test] procedure NoSummaryTag;
    /// <summary>comment: no "TODO" text anywhere in the file.</summary>
    [Test] procedure NoTodoText;
    /// <summary>comment: param A IS emitted -- structure, with an empty body.</summary>
    [Test] procedure ParamAEmitted;
    /// <summary>comment: param B IS emitted -- structure, with an empty body.</summary>
    [Test] procedure ParamBEmitted;
    /// <summary>comment: returns present (mined A + B case survives).</summary>
    [Test] procedure ReturnsPresent;
    /// <summary>comment: remarks fenced block present.</summary>
    [Test] procedure RemarksFencedBlock;
    /// <summary>comment: Called from: doc_generate.UseAdd present.</summary>
    [Test] procedure CalledFromUseAdd;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX;

procedure TDLDoc1GenerateTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docgen', ['tests\autodoc\fixtures\doc_generate.pas'], Src);
  var Target: string:= Src + '\doc_generate.pas';
  var Db: string:= FWork + '\gen.sqlite';
  TFX.Index(Src, Db, FWork);
  var Before: string:= TD1.Md5(Target);
  var J: string:= TD1.Spawn(['document', '--qname', 'doc_generate.Add', '--db', Db, '--json'], FWork).StdOut;
  FAction:= TD1.JField(J, 'action');
  FApplied:= TD1.JField(J, 'applied');
  FUntouched:= Before = TD1.Md5(Target);
  FApplyOut:= TD1.Spawn(['document', '--qname', 'doc_generate.Add', '--db', Db, '--apply'], FWork).StdOut;
  FBak:= FileExists(Target + '.bak');
  FTxt:= TD1.Get(Target);
end;

procedure TDLDoc1GenerateTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1GenerateTest.DryRunActionCreated;
begin
  Assert.AreEqual('created', FAction, 'json action');
end;

procedure TDLDoc1GenerateTest.DryRunNotApplied;
begin
  Assert.AreEqual('false', FApplied, 'json applied');
end;

procedure TDLDoc1GenerateTest.DryRunFileUntouched;
begin
  Assert.IsTrue(FUntouched, 'file changed by the dry run');
end;

procedure TDLDoc1GenerateTest.ApplyReportsCreated;
begin
  Assert.IsTrue(TD1.M(FApplyOut, 'doc: created -- \d+ edit\(s\) applied'), FApplyOut);
end;

procedure TDLDoc1GenerateTest.ApplyWritesBak;
begin
  Assert.IsTrue(FBak, '.bak');
end;

procedure TDLDoc1GenerateTest.NoSummaryTag;
begin
  Assert.IsFalse(TD1.M(FTxt, '<summary>'), FTxt);
end;

procedure TDLDoc1GenerateTest.NoTodoText;
begin
  Assert.IsFalse(TD1.MC(FTxt, 'TODO'), FTxt);
end;

procedure TDLDoc1GenerateTest.ParamAEmitted;
begin
  Assert.IsTrue(FTxt.Contains('<param name="A"><!-- drag-lint:auto type -->Integer</param>'), FTxt);
end;

procedure TDLDoc1GenerateTest.ParamBEmitted;
begin
  Assert.IsTrue(FTxt.Contains('<param name="B"><!-- drag-lint:auto type -->Integer</param>'), FTxt);
end;

procedure TDLDoc1GenerateTest.ReturnsPresent;
begin
  Assert.IsTrue(TD1.M(FTxt, '///\s*<returns>'), FTxt);
end;

procedure TDLDoc1GenerateTest.RemarksFencedBlock;
begin
  Assert.IsTrue(FTxt.Contains('/// <remarks>') and FTxt.Contains('<!-- drag-lint:auto BEGIN -->') and FTxt.Contains('<!-- drag-lint:auto END -->'), FTxt);
end;

procedure TDLDoc1GenerateTest.CalledFromUseAdd;
begin
  Assert.IsTrue(TD1.M(FTxt, 'Called from:.*doc_generate\.UseAdd'), FTxt);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1GenerateTest);

end.
