unit DLT.T5cs1.FullGrammarGate;

/// <summary>Twin of run_full_grammar_gate.ps1: the empirical de-risk GATE of the preprocess stage: the platform_heavy fixture is indexed RAW and PREPROCESSED (`preprocess-file --include-mode defines-only --define win64 --define mswindows` written to a file, offset identity checked) into two scratch DBs; the preprocessed parse-error count (read from the indexer progress line "N errors") must be &lt;= the raw count, PosixOnlyProc (inactive branch) must be ABSENT and WinOnlyProc (active branch) PRESENT in the preprocessed index.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1. Every engine call is a SPAWNED engine; the preprocessed bytes are written by cmd.exe /c ... &gt; file as in the runner. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_full_grammar_gate.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1FullGrammarGateTest = class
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
    procedure T1FullGrammarGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.TwinKit,
  DLT.T5cs1.Common;

const
  ID_01 = 'RAW: index run produced a parseable progress line with an error count';
  ID_02 = 'preprocess-file: exited 0';
  ID_03 = 'offset-identity: preprocessed byte length == raw byte length';
  ID_04 = 'PREPROCESSED: index run produced a parseable progress line with an error count';
  ID_05 = 'GATE: preprocessed errors <= raw errors';
  ID_06 = 'PER-CONFIG: PosixOnlyProc is ABSENT from the preprocessed index (inactive branch blanked)';
  ID_07 = 'PER-CONFIG: WinOnlyProc IS present in the preprocessed index (active branch survives)';

/// <summary>The runner's Get-ErrorCount: the "N errors" token of the first indexer progress line of the file; -1 when there is none.</summary>
function ErrorCount(const pOut, pBase: string): Integer;
begin
  Result:= -1;
  for var L: string in TT5.Lines(pOut) do
    if ContainsText(L, pBase) and C4Rx(L, '->\s*\d+\s*symbols') then
    begin
      var M: TMatch:= TRegEx.Match(L, '(\d+)\s*errors\s*$');
      if M.Success then
        Result:= StrToInt(M.Groups[1].Value);
      Exit;
    end;
end;

procedure TDLT5cs1FullGrammarGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1gate');
  try
    TTwinKit.CopyOne(Fx, 'tests\preprocess\fixtures\platform_heavy.pas', 'raw');
    TDirectory.CreateDirectory(Fx.P('pp'));
    var RawDir: string:= Fx.P('raw');
    var RawTarget: string:= Fx.P('raw\platform_heavy.pas');
    var RawDb: string:= Fx.P('raw.sqlite');
    var PpDb: string:= Fx.P('pp.sqlite');
    var RawErrors: Integer:= ErrorCount(TT3.Go(Fx, ['index', RawDir, '--db', RawDb]).StdOut, 'platform_heavy.pas');
    FRec.Add(ID_01, RawErrors >= 0, 'RAW errors: ' + IntToStr(RawErrors));
    var Ex: Integer;
    var PpBytes: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', RawTarget, '--include-mode', 'defines-only', '--define', 'win64', '--define', 'mswindows'],
      'pp\platform_heavy.pas', Ex);
    FRec.Add(ID_02, Ex = 0, 'exit=' + IntToStr(Ex));
    FRec.Add(ID_03, Length(PpBytes) = Length(TFile.ReadAllBytes(RawTarget)));
    var PpErrors: Integer:= ErrorCount(TT3.Go(Fx, ['index', Fx.P('pp'), '--db', PpDb]).StdOut, 'platform_heavy.pas');
    FRec.Add(ID_04, PpErrors >= 0, 'PREPROCESSED errors: ' + IntToStr(PpErrors));
    FRec.Add(ID_05, (RawErrors >= 0) and (PpErrors >= 0) and (PpErrors <= RawErrors), 'preprocessed ' + IntToStr(PpErrors) + ' raw ' + IntToStr(RawErrors));
    FRec.Add(ID_06, TT3.Go(Fx, ['query', '--name', 'PosixOnlyProc', '--db', PpDb]).ExitCode <> 0);
    FRec.Add(ID_07, TT3.Go(Fx, ['query', '--name', 'WinOnlyProc', '--db', PpDb]).ExitCode = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1FullGrammarGateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1FullGrammarGateTest.T1FullGrammarGateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FullGrammarGateCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07]);
  TDUnitX.RegisterTestFixture(TDLT5cs1FullGrammarGateTest);

end.
