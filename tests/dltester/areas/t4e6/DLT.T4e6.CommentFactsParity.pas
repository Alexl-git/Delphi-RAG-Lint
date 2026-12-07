unit DLT.T4e6.CommentFactsParity;

/// <summary>Twin of run_comment_facts_parity.ps1: builds tests\fixtures\comment-facts-151\harness\CommentFactsParity.dpr (dcc64)
/// and checks the comment_facts producer against today's scanners on the repo's src\ plus the W1 fixture (P1-P3, PC1, PC2).</summary>
/// <remarks>FIXDCC: the harness compile goes through TT4e6.GatedBat (one TT4eDcc slot) on a TT4e6Fx scratch copy of the harness
/// folder; -U names the repo's src\core, parser, lint, index (read only); exe and dcu go to scratch. 5 checks -> 5 tests.
/// Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_comment_facts_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CommentFactsParityTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds (gated) and runs the harness three times (parity, PC1, PC2).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CommentFactsParityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e6.Common;

const
  P1 = 'P1 CommentFactsParity.dpr builds (dcc64)';
  P2 = 'P2 parity: no tuple on one side only';
  P3 = 'P3 non-vacuous (doc >= 1000, ok >= 50, bk >= 1 on both sides)';
  PC1 = 'PC1 dropping ''//'' rows makes OK parity FAIL';
  PC2 = 'PC2 dropping ''///'' rows makes DOC parity FAIL';
  IDS: array[0..4] of string = (P1, P2, P3, PC1, PC2);
  MIN_DOC = 1000;
  MIN_OK = 50;
  ERR_LINES = 5;

type
  /// <summary>One harness run.</summary>
  THRun = record
    Rc: Integer;
    Lines: TArray<string>;
    Summary: string;
  end;

  /// <summary>A SUMMARY field: today / producer (-1 when absent).</summary>
  TPair = record
    A, B: Integer;
  end;

function RunHarness(const pExe, pCwd: string; const pArgs: array of string): THRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, pCwd);
  Result.Rc:= R.ExitCode;
  Result.Lines:= TT4e6.Lines(R.Both);
  Result.Summary:= '';
  for var L: string in Result.Lines do
    if L.StartsWith('SUMMARY ', True) then
      Result.Summary:= L;
end;

function Field(const pSummary, pName: string): TPair;
begin
  Result.A:= -1;
  Result.B:= -1;
  var M: TMatch:= TRegEx.Match(pSummary, '\b' + pName + '=(\d+)(?:/(\d+))?', [roIgnoreCase]);
  if M.Success then
  begin
    Result.A:= M.Groups[1].Value.ToInteger;
    if (M.Groups.Count > 2) and (M.Groups[2].Value <> '') then
      Result.B:= M.Groups[2].Value.ToInteger;
  end;
end;

function HasLine(const pRun: THRun; const pPrefix: string): Boolean;
begin
  Result:= False;
  for var L: string in pRun.Lines do
    if L.StartsWith(pPrefix, True) then
      Exit(True);
end;

function PairText(const pP: TPair): string;
begin
  Result:= pP.A.ToString + '/' + pP.B.ToString;
end;

procedure TDLT4e6CommentFactsParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6cfparity');
  try
    Fx.CopyFixture('tests\fixtures\comment-facts-151\harness', 'h');
    var Dirs: string:= '';
    for var D: string in ['core', 'parser', 'lint', 'index'] do
      Dirs:= Dirs + (if Dirs = '' then '' else ';') + TDLPaths.Repo('src\' + D);
    var Out: string:= Fx.P('out');
    TDirectory.CreateDirectory(Out);
    var B: TDLProcResult:= TT4e6.GatedBat(Fx.Work, ['cd /d "' + Fx.P('h') + '"',
      'dcc64 -B -Q -U"' + Dirs + '" -E"' + Out + '" -N0"' + Out + '" CommentFactsParity.dpr']);
    var Exe: string:= TPath.Combine(Out, 'CommentFactsParity.exe');
    var Built: Boolean:= B.Both.Contains('BUILD_EXITCODE=0') and
      not TRegEx.IsMatch(B.Both, '(?m)\bError\b|Fatal:', [roIgnoreCase]) and TFile.Exists(Exe);
    var Errs: string:= '';
    var N: Integer:= 0;
    for var L: string in TT4e6.Lines(B.Both) do
      if (N < ERR_LINES) and TRegEx.IsMatch(L, 'Error|Fatal', [roIgnoreCase]) then
      begin
        Errs:= Errs + (if Errs = '' then '' else ' | ') + L;
        Inc(N);
      end;
    FRec.Add(P1, Built, Errs);
    if not Built then
    begin
      TT4e6.NotReached(FRec, IDS, 1, 'run_comment_facts_parity: 0 passed, 1 failed');
      Exit;
    end;
    var Roots: TArray<string>:= [TDLPaths.Repo('src'), TDLPaths.Repo('tests\fixtures\comment-facts-151\src')];
    var R: THRun:= RunHarness(Exe, Fx.Work, Roots);
    var Mm: TPair:= Field(R.Summary, 'mismatches');
    FRec.Add(P2, (R.Rc = 0) and (Mm.A = 0), '(rc ' + R.Rc.ToString + ', mismatches ' + Mm.A.ToString + ') ' + R.Summary);
    var Doc: TPair:= Field(R.Summary, 'doc');
    var Ok: TPair:= Field(R.Summary, 'ok');
    var Bk: TPair:= Field(R.Summary, 'bk');
    var DocOk: Boolean:= (Doc.A >= MIN_DOC) and (Doc.B >= MIN_DOC);
    var OkOk: Boolean:= (Ok.A >= MIN_OK) and (Ok.B >= MIN_OK);
    FRec.Add(P3, DocOk and OkOk and (Bk.A >= 1) and (Bk.B >= 1),
      '(doc ' + PairText(Doc) + ', ok ' + PairText(Ok) + ', bk ' + PairText(Bk) + ')');
    var C1: THRun:= RunHarness(Exe, Fx.Work, TArray<string>.Create('--drop-kind', '//') + Roots);
    FRec.Add(PC1, (C1.Rc = 1) and HasLine(C1, 'MISMATCH OK only-today '), '(rc ' + C1.Rc.ToString + ')');
    var C2: THRun:= RunHarness(Exe, Fx.Work, TArray<string>.Create('--drop-kind', '///') + Roots);
    FRec.Add(PC2, (C2.Rc = 1) and HasLine(C2, 'MISMATCH DOC only-today '), '(rc ' + C2.Rc.ToString + ')');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CommentFactsParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CommentFactsParityTest.TT4e6CommentFactsParityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CommentFactsParityCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4e6CommentFactsParityTest);

end.
