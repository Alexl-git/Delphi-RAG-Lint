unit DLT.T2d1.ConvertSinglePass;

/// <summary>convert-apply is single pass: a chained book (TA -> TB, TB -> TC) leaves TB in the .pas and the .dfm,
/// a direct book converts to TC (control); the chain and duplicate-From book warnings keep the exit code.</summary>
/// <remarks>Twin of tests\autotest\run_convert_single_pass.ps1 (12 checks -> 11 tests: the two H3a checks that
/// share one dry run are separate tests). Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Result of one book run: exit code, merged output, the unit's .pas and .dfm text afterwards.</summary>
  TSPRun = record
    Exit: Integer;
    Out: string;
    Pas: string;
    Dfm: string;
    Dir: string;
  end;

  /// <summary>run_convert_single_pass.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1ConvertSinglePassTest = class
  strict private
    FWork: string;
    FH1, FH1c, FH3a, FH3b, FH3c: TSPRun;
    FValidate: string;
    function RunBook(const pTag, pBook: string; pApply: Boolean): TSPRun;
  public
    /// <summary>Stages and runs every book once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>H1a: chained book exits 0.</summary>
    [Test] procedure H1a_ChainExit0;
    /// <summary>H1b: the .pas says TB, not TC.</summary>
    [Test] procedure H1b_PasTb;
    /// <summary>H1c: the .dfm says TB, not TC.</summary>
    [Test] procedure H1c_DfmTb;
    /// <summary>H1+: control, TA -> TC converts the .pas.</summary>
    [Test] procedure H1plus_ControlPas;
    /// <summary>H1+: control, TA -> TC converts the .dfm.</summary>
    [Test] procedure H1plus_ControlDfm;
    /// <summary>H3a: chain warning text on a dry run.</summary>
    [Test] procedure H3a_ChainWarning;
    /// <summary>H3a: the exit code is unchanged.</summary>
    [Test] procedure H3a_ExitUnchanged;
    /// <summary>H3a: chain warning text from convert-validate.</summary>
    [Test] procedure H3a_ValidateWarning;
    /// <summary>H3b: duplicate-From warning text.</summary>
    [Test] procedure H3b_DuplicateFrom;
    /// <summary>H3b: the exit code is unchanged.</summary>
    [Test] procedure H3b_ExitUnchanged;
    /// <summary>H3c: a clean book prints neither warning.</summary>
    [Test] procedure H3c_CleanBook;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  LIB_PAS = 'unit ChainLib;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10 +
    '  TA = class(TComponent)'#10'  private'#10'    FCaption: string;'#10'  published'#10'    property Caption: string read FCaption write FCaption;'#10'  end;'#10 +
    '  TB = class(TComponent)'#10'  private'#10'    FCaption: string;'#10'  published'#10'    property Caption: string read FCaption write FCaption;'#10'  end;'#10 +
    '  TC = class(TComponent)'#10'  private'#10'    FCaption: string;'#10'  published'#10'    property Caption: string read FCaption write FCaption;'#10'  end;'#10 +
    'implementation'#10'end.'#10;
  DM_PAS = 'unit ChainDM;'#10'interface'#10'uses'#10'  System.Classes, ChainLib;'#10'type'#10'  TChainDM = class(TDataModule)'#10'    x: TA;'#10 +
    '  end;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10;
  DM_DFM = 'object ChainDM: TChainDM'#10'  object x: TA'#10'    Caption = ''hello'''#10'  end'#10'end'#10;
  CHAIN = '#convert ChainLib.TA -> ChainLib.TB'#10'#convert ChainLib.TB -> ChainLib.TC'#10;
  DIRECT = '#convert ChainLib.TA -> ChainLib.TC'#10;
  DUP = '#convert ChainLib.TA -> ChainLib.TB'#10'#convert ChainLib.TA -> ChainLib.TC'#10;

function TDLT2d1ConvertSinglePassTest.RunBook(const pTag, pBook: string; pApply: Boolean): TSPRun;
begin
  Result.Dir:= TPath.Combine(FWork, pTag);
  TDirectory.CreateDirectory(Result.Dir);
  TDA.Write(TPath.Combine(Result.Dir, 'ChainLib.pas'), LIB_PAS);
  TDA.Write(TPath.Combine(Result.Dir, 'ChainDM.pas'), DM_PAS);
  TDA.Write(TPath.Combine(Result.Dir, 'ChainDM.dfm'), DM_DFM);
  TDA.Write(TPath.Combine(Result.Dir, 'x.rules'), pBook);
  var Db: string:= TPath.Combine(Result.Dir, 'fx.sqlite');
  TDA.Run(['index', Result.Dir, '--db', Db], FWork);
  var A: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(Result.Dir, 'ChainDM.pas'), '--rules',
    TPath.Combine(Result.Dir, 'x.rules'), '--db', Db];
  if pApply then
    A:= A + ['--apply', '--no-backup'];
  var R:= TDA.Run(A, FWork);
  Result.Exit:= R.ExitCode;
  Result.Out:= R.Both;
  Result.Pas:= TDA.Text(TPath.Combine(Result.Dir, 'ChainDM.pas'));
  Result.Dfm:= TDA.Text(TPath.Combine(Result.Dir, 'ChainDM.dfm'));
end;

procedure TDLT2d1ConvertSinglePassTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-singlepass');
  FH1:= RunBook('h1', CHAIN, True);
  FH1c:= RunBook('h1c', DIRECT, True);
  FH3a:= RunBook('h3a', CHAIN, False);
  FValidate:= TDA.Run(['convert-validate', '--rules', TPath.Combine(FH3a.Dir, 'x.rules')], FWork).Both;
  FH3b:= RunBook('h3b', DUP, False);
  FH3c:= RunBook('h3c', DIRECT, False);
end;

procedure TDLT2d1ConvertSinglePassTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1ConvertSinglePassTest.H1a_ChainExit0;
begin
  Assert.AreEqual(0, FH1.Exit, FH1.Out);
end;

procedure TDLT2d1ConvertSinglePassTest.H1b_PasTb;
begin
  Assert.IsTrue(TDA.Rx(FH1.Pas, 'x: TB;') and not TDA.Rx(FH1.Pas, 'x: TC;'), FH1.Pas);
end;

procedure TDLT2d1ConvertSinglePassTest.H1c_DfmTb;
begin
  Assert.IsTrue(TDA.Rx(FH1.Dfm, 'object x: TB') and not TDA.Rx(FH1.Dfm, '\bTC\b'), FH1.Dfm);
end;

procedure TDLT2d1ConvertSinglePassTest.H1plus_ControlPas;
begin
  Assert.IsTrue(TDA.Rx(FH1c.Pas, 'x: TC;'), FH1c.Out + ' || ' + FH1c.Pas);
end;

procedure TDLT2d1ConvertSinglePassTest.H1plus_ControlDfm;
begin
  Assert.IsTrue(TDA.Rx(FH1c.Dfm, 'object x: TC'), FH1c.Out + ' || ' + FH1c.Dfm);
end;

procedure TDLT2d1ConvertSinglePassTest.H3a_ChainWarning;
begin
  Assert.IsTrue(TDA.Rx(FH3a.Out, '(?m)^\s*line 2: warning: chain: TB is also a From type \(line 1 converts TA -> TB; single pass, TA ends as TB\)'),
    FH3a.Out);
end;

procedure TDLT2d1ConvertSinglePassTest.H3a_ExitUnchanged;
begin
  Assert.AreEqual(0, FH3a.Exit, 'exit');
end;

procedure TDLT2d1ConvertSinglePassTest.H3a_ValidateWarning;
begin
  Assert.IsTrue(TDA.Rx(FValidate, '(?m)^\s*line 2: warning: chain: TB is also a From type'), FValidate);
end;

procedure TDLT2d1ConvertSinglePassTest.H3b_DuplicateFrom;
begin
  Assert.IsTrue(TDA.Rx(FH3b.Out, '(?m)^\s*line 2: warning: duplicate From TA \(line 1 wins\)'), FH3b.Out);
end;

procedure TDLT2d1ConvertSinglePassTest.H3b_ExitUnchanged;
begin
  Assert.AreEqual(0, FH3b.Exit, 'exit');
end;

procedure TDLT2d1ConvertSinglePassTest.H3c_CleanBook;
begin
  Assert.IsFalse(TDA.Rx(FH3c.Out, 'warning: chain') or TDA.Rx(FH3c.Out, 'duplicate From'), FH3c.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1ConvertSinglePassTest);

end.
