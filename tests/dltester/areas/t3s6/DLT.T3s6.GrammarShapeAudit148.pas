unit DLT.T3s6.GrammarShapeAudit148;

/// <summary>Twin of run_grammar_shape_audit_148.ps1 (lane 150-RG): the lint rules read the grammar v1.4.7 / v1.4.8 shapes. tests\fixtures\grammar-shape-audit\RG_148.pas (a comment inside a generic's type arguments, a record / class last field `array [..] of string` with no ';' before end, `external` tails with no ';') indexes into a private DB and `lint --enable unused-private-member,syntax-error,parser-error` reports no syntax-error / parser-error (E1), and unused-private-member fires on the field before the last (positive control) and on the last no-';' field (E2).</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1. The runner sets its location to the repository root before the lint call (the config discovery of the engine starts there), so the spawned engine runs with the repository root as its working directory. Every engine call is a SPAWNED engine. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_grammar_shape_audit_148.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6GrammarShapeAudit148Test = class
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
    procedure T1ShapeAuditCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

procedure TDLT3s6GrammarShapeAudit148Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6shape148');
  try
    var Pas: string:= TDLPaths.Repo('tests\fixtures\grammar-shape-audit\RG_148.pas');
    // the index is built from a one-file copy of the fixture so the other fixtures do not join it
    var One: string:= Fx.P('src');
    TDirectory.CreateDirectory(One);
    var PasCopy: string:= TPath.Combine(One, 'RG_148.pas');
    TFile.Copy(Pas, PasCopy);
    var Db: string:= Fx.P('rg148.sqlite');
    Fx.Cwd:= TDLPaths.RepoRoot;
    TT3.Go(Fx, ['index', One, '--db', Db]);
    var F: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', PasCopy, '--db', Db, '--enable', 'unused-private-member,syntax-error,parser-error']);
    var ErrLines: string:= '';
    var ErrCount: Integer:= 0;
    var LnA: Integer:= TT3.LineOfText(TFile.ReadAllText(Pas, TEncoding.ASCII), 'FUnusedRec');
    var LnB: Integer:= TT3.LineOfText(TFile.ReadAllText(Pas, TEncoding.ASCII), 'FUnusedLast');
    var HitA: Boolean:= False;
    var HitB: Boolean:= False;
    for var X: TTwinFind in F do
    begin
      if (X.Rule = 'syntax-error') or (X.Rule = 'parser-error') then
      begin
        Inc(ErrCount);
        ErrLines:= ErrLines + (if ErrLines = '' then '' else ',') + IntToStr(X.Line);
      end;
      if (X.Rule = 'unused-private-member') and (X.Line = LnA) then
        HitA:= True;
      if (X.Rule = 'unused-private-member') and (X.Line = LnB) then
        HitB:= True;
    end;
    FRec.Add('E1 RG_148.pas parses (no syntax-error / parser-error)', ErrCount = 0, 'errors at lines ' + ErrLines);
    FRec.Add('E2 unused-private-member on the field before the last (positive control)', HitA, 'line ' + IntToStr(LnA));
    FRec.Add('E2 unused-private-member on the last no-semicolon `array of string` field', HitB, 'line ' + IntToStr(LnB));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s6GrammarShapeAudit148Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6GrammarShapeAudit148Test.T1ShapeAuditCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ShapeAuditCheck', [
    'E1 RG_148.pas parses (no syntax-error / parser-error)', 'E2 unused-private-member on the field before the last (positive control)',
    'E2 unused-private-member on the last no-semicolon `array of string` field']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6GrammarShapeAudit148Test);

end.
