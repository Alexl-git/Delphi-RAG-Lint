unit DLT.T4cs7.V1511AstFixes;

/// <summary>Twin of run_v1511_AST_fixes.ps1 (lane AST of 1.51.1): the rules deep-nesting, mutable-global-variable, default-encoding-io, referenced-never-set and hardcoded-absolute-path fire where each fixture of tests\autotest\fixtures\v1511-AST says so. Every fixture X.pas has X.expected ("rule line" must fire, "!rule line" must not), so every item carries a positive control and the runner cannot pass with a rule switched off.</summary>
/// <remarks>16 runner checks (one per expected line of the 7 fixtures that have an .expected file) -> 16 tests, 1:1; the id of a test is the runner's "name.pas [!]rule line". Each fixture is linted with a spawned engine (`lint X.pas --config config.json --json`) in a scratch copy of the fixture folder. A test whose .expected line no longer exists is red ("never ran"); a new .expected line needs a new id below. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_AST_fixes.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7V1511AstFixesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per expected line of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4cs7AstFixesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  IDS: array[0..15] of string = (
    'CastWrite.pas !referenced-never-set 8', 'CastWrite.pas referenced-never-set 9',
    'EncName.pas !default-encoding-io 22', 'EncName.pas !default-encoding-io 23', 'EncName.pas default-encoding-io 25',
    'NestIfExpr.pas !deep-nesting 11', 'NestIfExpr.pas deep-nesting 24',
    'NestTry.pas !deep-nesting 11', 'NestTry.pas deep-nesting 31',
    'PathPrefix.pas !hardcoded-absolute-path 18', 'PathPrefix.pas !hardcoded-absolute-path 23',
    'PathPrefix.pas hardcoded-absolute-path 29', 'PathPrefix.pas hardcoded-absolute-path 35',
    'uFrmPlain.pas !mutable-global-variable 13', 'uFrmPlain.pas mutable-global-variable 14',
    'uNoDfm.pas mutable-global-variable 10');

procedure TDLT4cs7V1511AstFixesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7astfix');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v1511-AST', 'fx');
    var Cfg: string:= Fx.P('fx\config.json');
    var Files: TArray<string>:= TDirectory.GetFiles(Fx.P('fx'), '*.pas');
    TArray.Sort<string>(Files);
    for var Pas: string in Files do
    begin
      var Exp: string:= TPath.ChangeExtension(Pas, '.expected');
      if not TFile.Exists(Exp) then
        Continue;
      var Found: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Pas, '--config', Cfg]);
      for var D: string in TFile.ReadAllLines(Exp) do
      begin
        var T: string:= D.Trim;
        if (T = '') or T.StartsWith('#') then
          Continue;
        var Neg: Boolean:= T.StartsWith('!');
        var Parts: TArray<string>:= T.TrimLeft(['!']).Trim.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
        var Hit: Boolean:= False;
        for var F: TTwinFind in Found do
          if (F.Rule = Parts[0]) and (IntToStr(F.Line) = Parts[1]) then
            Hit:= True;
        FRec.Add(TPath.GetFileName(Pas) + ' ' + T, (if Neg then not Hit else Hit), 'found ' + IntToStr(Length(Found)) + ' finding(s) in the file');
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7V1511AstFixesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7V1511AstFixesTest.T4cs7AstFixesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7AstFixesCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4cs7V1511AstFixesTest);

end.
