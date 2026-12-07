unit DLT.T5cs1.RenameParam;

/// <summary>Twin of run_rename_param.ps1: `rename --kind param` (refactor): the dry run over tests\refactor\rename\Param.pas renames Value to pValue at three or more sites, an `--apply` without a project is refused with [no-project] (exit 2) and writes nothing, and with a project (.dproj + .dpr in a scratch copy, --library-db none) the apply renames the parameter declaration and its body use and leaves the type Integer alone.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1. Every engine call is a SPAWNED engine. The runner's last Assert is the constant `$true` ("apply did NOT touch interface line is acceptable either way"): kept as test 8 so the count stays 1:1, it asserts nothing. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_param.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1RenameParamTest = class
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
    procedure T1RenameParamCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T5cs1.Common;

const
  ID_01 = 'param dry-run renames Value->pValue';
  ID_02 = 'param dry-run hits multiple sites';
  ID_03 = 'apply without a project refuses [no-project]';
  ID_04 = '... and writes nothing';
  ID_05 = 'apply renamed the param decl';
  ID_06 = 'apply renamed body uses';
  ID_07 = 'apply left the type Integer';
  ID_08 = 'apply did NOT touch interface line is acceptable either way';

  EXIT_REFUSED = 2;
  MIN_SITES = 3;

/// <summary>The 1-based column of Value on line 5 of a Param.pas copy, as the runner's IndexOf('Value') + 1.</summary>
function ValueCol(const pFile: string): string;
begin
  Result:= IntToStr(Pos('Value', TFile.ReadAllLines(pFile)[4]));
end;

procedure TDLT5cs1RenameParamTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1renparam');
  try
    var Src: string:= TDLPaths.Repo('tests\refactor\rename\Param.pas');
    var Dry: string:= TT3.Go(Fx, ['rename', '--kind', 'param', '--file', Src, '--line', '5', '--col', ValueCol(Src), '--to', 'pValue']).StdOut;
    FRec.Add(ID_01, C4Rx(Dry, 'Value -> pValue'));
    FRec.Add(ID_02, TT5.CsCount(Dry, 'Value -> pValue') >= MIN_SITES);
    TDirectory.CreateDirectory(Fx.P('t'));
    var T: string:= Fx.P('t\Param.pas');
    TFile.Copy(Src, T, True);
    var Bare: TDLProcResult:= TT3.Go(Fx, ['rename', '--kind', 'param', '--file', T, '--line', '5', '--col', ValueCol(T), '--to', 'pValue', '--apply', '--no-backup']);
    FRec.Add(ID_03, (Bare.ExitCode = EXIT_REFUSED) and C4Rx(Bare.Both, 'refused \[no-project\]'), 'exit=' + IntToStr(Bare.ExitCode));
    FRec.Add(ID_04, C4Rx(TFile.ReadAllText(T), 'procedure Go\(Value: Integer\)'));
    var Proj: string:= Fx.P('t\Prm.dproj');
    TFile.WriteAllText(Proj, StringReplace(TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\refactor\redcast\RedCast.dproj')), 'RedCast', 'Prm', [rfReplaceAll]), TEncoding.ASCII);
    TT5.PutAscii(Fx.P('t\Prm.dpr'), ['program Prm;', '{$APPTYPE CONSOLE}', 'uses Param in ''Param.pas'';', 'begin', '  Go(1);', 'end.']);
    TT3.Go(Fx, ['rename', '--kind', 'param', '--file', T, '--line', '5', '--col', ValueCol(T), '--to', 'pValue', '--project', Proj,
      '--library-db', 'none', '--apply', '--no-backup']);
    var After: string:= TFile.ReadAllText(T);
    FRec.Add(ID_05, C4Rx(After, 'procedure Go\(pValue: Integer\)'));
    FRec.Add(ID_06, C4Rx(After, 'Writeln\(pValue\)'));
    FRec.Add(ID_07, C4Rx(After, ': Integer'));
    FRec.Add(ID_08, True, 'constant check of the runner (Assert ... $true)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1RenameParamTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1RenameParamTest.T1RenameParamCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameParamCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08]);
  TDUnitX.RegisterTestFixture(TDLT5cs1RenameParamTest);

end.
