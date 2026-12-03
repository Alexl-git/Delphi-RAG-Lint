unit DLT.D2b2.DocAttrDeclApply152b;

/// <summary>document --unit --apply accepts an attributed routine (run_doc_attr_decl_apply_152b.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_attr_decl_apply_152b.ps1 (4 checks -> 4 tests). Category d2b2.
/// `[Test] [Ignore(..)]` above `function Calc` puts the index start line on the attribute line; the apply
/// must not answer REFUSED and must write a returns tag above the attribute line.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>document --apply on an attributed routine.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocAttrDeclApplyTest = class
  strict private
    FWork: string;
    FOut: string;
    FText: string;
  public
    /// <summary>Stages the unit, indexes it and applies document once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY: document ran.</summary>
    [Test] procedure SanityDocumentRan;
    /// <summary>CONTROL: Plain (no attribute) got a returns tag.</summary>
    [Test] procedure ControlPlainGotReturns;
    /// <summary>A: attributed Calc was not REFUSED.</summary>
    [Test] procedure AttributedNotRefused;
    /// <summary>A: attributed Calc got a returns tag above its attribute line.</summary>
    [Test] procedure AttributedGotReturnsAboveAttribute;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLD2b2DocAttrDeclApplyTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b2attrdecl', Src);
  var UnitFile: string:= FWork + '\src\attrapply.pas';
  var Db: string:= FWork + '\attrapply.sqlite';
  TD1.Put(UnitFile,
    'unit attrapply;'#10#10'interface'#10#10'type'#10'  TFx = class'#10'  public'#10 +
    '    [Test] [Ignore(''why: not now'')]'#10'    function Calc: Integer;'#10 +
    '    function Plain: Integer;'#10'  end;'#10#10'implementation'#10#10 +
    'function TFx.Calc: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10#10 +
    'function TFx.Plain: Integer;'#10'begin'#10'  Result:= 2;'#10'end;'#10#10'end.'#10);
  TD1.Spawn(['index', FWork + '\src', '--db', Db, '--library-db', 'none'], FWork);
  FOut:= TD1.Spawn(['document', '--unit', UnitFile, '--apply', '--db', Db, '--library-db', 'none'], FWork).Both;
  FText:= TD1.Get(UnitFile);
end;

procedure TDLD2b2DocAttrDeclApplyTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocAttrDeclApplyTest.SanityDocumentRan;
begin
  Assert.IsTrue(TD1.M(FOut, 'doc:'), FOut);
end;

procedure TDLD2b2DocAttrDeclApplyTest.ControlPlainGotReturns;
begin
  Assert.IsTrue(TD1.M(FText, '(?s)<returns>.*function TFx\.Plain|(?s)<returns>[^\r\n]*\r\n\s*function Plain'), FText);
end;

procedure TDLD2b2DocAttrDeclApplyTest.AttributedNotRefused;
begin
  Assert.IsFalse(TD1.M(FOut, 'REFUSED'), FOut);
end;

procedure TDLD2b2DocAttrDeclApplyTest.AttributedGotReturnsAboveAttribute;
begin
  Assert.IsTrue(TD1.M(FText, '(?s)<returns>[^\r\n]*</returns>\s*\r\n\s*\[Test\]'), FText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocAttrDeclApplyTest);

end.
