unit DLT.Doc2.DocumentProject;

/// <summary>`document --project` and `document-all` document the units of a project facts-only, idempotently; --stubs adds no TODO text; --json reports declCount and docCount.</summary>
/// <remarks>Twin of tests\autodoc\run_document_project.ps1 (17 checks -> 17 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_document_project.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2DocumentProjectTest = class
  strict private
    FWork: string;
    FWork2: string;
    FWork3: string;
    FWork4: string;
    FRcApply: Integer;
    FRcStubs: Integer;
    FRcAll: Integer;
    FRcJson: Integer;
    FSrcA: string;
    FSrcB: string;
    FSrcStubsA: string;
    FSrcAllA: string;
    FSrcAllB: string;
    FNoopDoc: Boolean;
    FNoopDocStubs: Boolean;
    FIdemA: Boolean;
    FIdemB: Boolean;
    FJson: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>project apply: exit 0.</summary>
    [Test] procedure ProjectApplyExitsZero;
    /// <summary>unitA got a managed facts block.</summary>
    [Test] procedure UnitAManagedBlock;
    /// <summary>unitB got a managed facts block.</summary>
    [Test] procedure UnitBManagedBlock;
    /// <summary>unitA: Alpha documented (Calls fact).</summary>
    [Test] procedure UnitAAlphaDocumented;
    /// <summary>unitB: Compute documented (Calls fact).</summary>
    [Test] procedure UnitBComputeDocumented;
    /// <summary>Facts-only default: Noop is NOT documented.</summary>
    [Test] procedure NoopNotDocumented;
    /// <summary>Idempotent: unitA is byte-identical on the second run.</summary>
    [Test] procedure IdempotentUnitA;
    /// <summary>Idempotent: unitB is byte-identical on the second run.</summary>
    [Test] procedure IdempotentUnitB;
    /// <summary>stubs project apply: exit 0.</summary>
    [Test] procedure StubsApplyExitsZero;
    /// <summary>The stubs opt-in still does NOT document Noop (genuinely nothing to say).</summary>
    [Test] procedure StubsNoopStillUndocumented;
    /// <summary>The stubs opt-in writes no "TODO" text anywhere in unitA.</summary>
    [Test] procedure StubsNoTodoText;
    /// <summary>document-all: exit 0.</summary>
    [Test] procedure DocumentAllExitsZero;
    /// <summary>document-all: unitA documented.</summary>
    [Test] procedure DocumentAllUnitA;
    /// <summary>document-all: unitB documented.</summary>
    [Test] procedure DocumentAllUnitB;
    /// <summary>json: exit 0.</summary>
    [Test] procedure JsonExitsZero;
    /// <summary>json: declCount = 5.</summary>
    [Test] procedure JsonDeclCount;
    /// <summary>json: docCount = 3.</summary>
    [Test] procedure JsonDocCount;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,  // dl:unit DLT.Doc2.Util accepted
  DLT.WorkDir,
  DLT.Process;

const
  DECL_COUNT = '5';
  DOC_COUNT = '3';

function NoopHasDoc(const pFile: string): Boolean;
begin
  Result:= False;
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], 'procedure\s+Noop;') then
      Exit((I >= 1) and Lines[I - 1].Contains('///'));
end;

procedure TDLD2DocumentProjectTest.SetupFixture;
begin
  var Src: string;
  var Fx: TArray<string>:= ['tests\autodoc\fixtures\docproj\main.dpr', 'tests\autodoc\fixtures\docproj\unitA.pas', 'tests\autodoc\fixtures\docproj\unitB.pas'];
  FWork:= TFX.Stage('d2docproj', Fx, Src);
  var Dpr: string:= TPath.Combine(Src, 'main.dpr');
  var UA: string:= TPath.Combine(Src, 'unitA.pas');
  var UB: string:= TPath.Combine(Src, 'unitB.pas');
  var Db: string:= TPath.Combine(FWork, 'docproj.sqlite');
  TFX.Index(Src, Db, FWork);
  FRcApply:= TFX.Document(['document', '--project', Dpr, '--db', Db, '--apply'], FWork).ExitCode;
  FSrcA:= TFile.ReadAllText(UA);
  FSrcB:= TFile.ReadAllText(UB);
  FNoopDoc:= NoopHasDoc(UA);
  var Md5A: string:= TD2.Md5(UA);
  var Md5B: string:= TD2.Md5(UB);
  TFX.Index(Src, Db, FWork);
  TFX.Document(['document', '--project', Dpr, '--db', Db, '--apply'], FWork);
  FIdemA:= Md5A = TD2.Md5(UA);
  FIdemB:= Md5B = TD2.Md5(UB);

  var SrcS: string;
  FWork2:= TFX.Stage('d2docprojstubs', Fx, SrcS);
  var DprS: string:= TPath.Combine(SrcS, 'main.dpr');
  var UAS: string:= TPath.Combine(SrcS, 'unitA.pas');
  var DbS: string:= TPath.Combine(FWork2, 'docproj.sqlite');
  TFX.Index(SrcS, DbS, FWork2);
  FRcStubs:= TFX.Document(['document', '--project', DprS, '--db', DbS, '--stubs', '--apply'], FWork2).ExitCode;
  FSrcStubsA:= TFile.ReadAllText(UAS);
  FNoopDocStubs:= NoopHasDoc(UAS);

  var SrcA: string;
  FWork3:= TFX.Stage('d2docprojall', Fx, SrcA);
  var DbA: string:= TPath.Combine(FWork3, 'docproj.sqlite');
  TFX.Index(SrcA, DbA, FWork3);
  FRcAll:= TFX.Document(['document-all', '--db', DbA, '--apply'], FWork3).ExitCode;
  FSrcAllA:= TFile.ReadAllText(TPath.Combine(SrcA, 'unitA.pas'));
  FSrcAllB:= TFile.ReadAllText(TPath.Combine(SrcA, 'unitB.pas'));

  var SrcJ: string;
  FWork4:= TFX.Stage('d2docprojjson', Fx, SrcJ);
  var DprJ: string:= TPath.Combine(SrcJ, 'main.dpr');
  var DbJ: string:= TPath.Combine(FWork4, 'docproj.sqlite');
  TFX.Index(SrcJ, DbJ, FWork4);
  var R: TDLProcResult:= TFX.Document(['document', '--project', DprJ, '--db', DbJ, '--json'], FWork4);
  FJson:= R.StdOut;
  FRcJson:= R.ExitCode;
end;

procedure TDLD2DocumentProjectTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FWork2);
  TDLWorkDir.Drop(FWork3);
  TDLWorkDir.Drop(FWork4);
end;

procedure TDLD2DocumentProjectTest.ProjectApplyExitsZero;
begin
  Assert.AreEqual(0, FRcApply, 'document exit');
end;

procedure TDLD2DocumentProjectTest.UnitAManagedBlock;
begin
  Assert.IsTrue(FSrcA.Contains(AUTO_BEGIN), 'no block');
end;

procedure TDLD2DocumentProjectTest.UnitBManagedBlock;
begin
  Assert.IsTrue(FSrcB.Contains(AUTO_BEGIN), 'no block');
end;

procedure TDLD2DocumentProjectTest.UnitAAlphaDocumented;
begin
  Assert.IsTrue(TRegEx.IsMatch(FSrcA, '(?s)Calls:[^\r\n]*Beta.*?function\s+Alpha\('), 'no Calls above Alpha');
end;

procedure TDLD2DocumentProjectTest.UnitBComputeDocumented;
begin
  Assert.IsTrue(TRegEx.IsMatch(FSrcB, '(?s)Calls:[^\r\n]*Alpha.*?function\s+Compute\('), 'no Calls above Compute');
end;

procedure TDLD2DocumentProjectTest.NoopNotDocumented;
begin
  Assert.IsFalse(FNoopDoc, 'Noop documented');
end;

procedure TDLD2DocumentProjectTest.IdempotentUnitA;
begin
  Assert.IsTrue(FIdemA, 'unitA changed');
end;

procedure TDLD2DocumentProjectTest.IdempotentUnitB;
begin
  Assert.IsTrue(FIdemB, 'unitB changed');
end;

procedure TDLD2DocumentProjectTest.StubsApplyExitsZero;
begin
  Assert.AreEqual(0, FRcStubs, 'document exit');
end;

procedure TDLD2DocumentProjectTest.StubsNoopStillUndocumented;
begin
  Assert.IsFalse(FNoopDocStubs, 'Noop documented');
end;

procedure TDLD2DocumentProjectTest.StubsNoTodoText;
begin
  Assert.IsFalse(TRegEx.IsMatch(FSrcStubsA, 'TODO'), 'TODO text');
end;

procedure TDLD2DocumentProjectTest.DocumentAllExitsZero;
begin
  Assert.AreEqual(0, FRcAll, 'document exit');
end;

procedure TDLD2DocumentProjectTest.DocumentAllUnitA;
begin
  Assert.IsTrue(FSrcAllA.Contains(AUTO_BEGIN), 'no block');
end;

procedure TDLD2DocumentProjectTest.DocumentAllUnitB;
begin
  Assert.IsTrue(FSrcAllB.Contains(AUTO_BEGIN), 'no block');
end;

procedure TDLD2DocumentProjectTest.JsonExitsZero;
begin
  Assert.AreEqual(0, FRcJson, 'document exit');
end;

procedure TDLD2DocumentProjectTest.JsonDeclCount;
begin
  Assert.AreEqual(DECL_COUNT, TD2.Jval(FJson, 'declCount'), FJson);
end;

procedure TDLD2DocumentProjectTest.JsonDocCount;
begin
  Assert.AreEqual(DOC_COUNT, TD2.Jval(FJson, 'docCount'), FJson);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2DocumentProjectTest);

end.
