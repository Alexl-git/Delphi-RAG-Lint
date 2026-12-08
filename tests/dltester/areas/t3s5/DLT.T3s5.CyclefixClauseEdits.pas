unit DLT.T3s5.CyclefixClauseEdits;

/// <summary>Twin of run_cyclefix_clause_edits.ps1 (E18 Task 3a, lane 148 CY): `cycles --plan` edits an EXISTING uses clause minimally, keeps its comments and refuses on a directive: the commentclause fixture (plan, Replace line 17, follow end to end, no cycle left), the ifdefclause fixture (`refused: directive`), and 17 clause-shape variants whose applied clause is compared with the exact expected text.</summary>
/// <remarks>Same 127 checks as the runner (one test per Check line: commentclause 16, ifdefclause 7, the variants-block check, 17 variants x 6 checks + the one extra "comment line survives" check of last-comment). The runner's two checks named "control: the 2-unit cycle exists before the plan" exist once per fixture; here they carry the fixture name as a prefix (ids are unique per test). Every engine call is a SPAWNED hermetic engine (DLT.T3s5.Common) and `cycles --plan` runs with DRAGLINT_TEST_DUMP_PLAN set for that one spawn; tools\follow-cycle-plan.ps1 runs in a pwsh child. Every write lands in a scratch copy of the fixtures. Category t3s5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_clause_edits.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5')]
  TDLT3s5CyclefixClauseEditsTest = class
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
    procedure T1CyclefixClauseEditsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s5.Common;

type
  /// <summary>One clause shape of the variants block: the clause put into CfAlpha, the exact clause expected after the follower, and an optional text that must follow it.</summary>
  TShape = record
    N: string;
    InClause: string;
    OutClause: string;
    Keep: string;
  end;

  /// <summary>A copied and indexed fixture.</summary>
  TPrep = record
    Root: string;
    Db: string;
  end;

  /// <summary>The run state of one script run.</summary>
  TCE = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
  public
    constructor Create(pFx: TC4Fx; pRec: TC4Rec);
    function Prepare(const pName: string; pCheck: Boolean): TPrep;
    function Plan(const pDb, pTag: string; out pDumpRaw, pPlanFile: string): string;
    procedure Run;
  end;

const
  /// <summary>Marker for CRLF inside the shape texts.</summary>
  NL = '~';

/// <summary>A shape text: every NL marker becomes CRLF.</summary>
function Txt(const pText: string): string;
begin
  Result:= pText.Replace(NL, #13#10);
end;

/// <summary>Get-FileBlock: from "#### `File`  (" to the next heading.</summary>
function FileBlock(const pText, pFile: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '(?ms)^#### `' + TRegEx.Escape(pFile) + '`  \(.*?(?=^#{2,4} |\z)');
  Result:= if M.Success then M.Value else '';
end;

/// <summary>`$x.Trim() -replace "`r?`n", ' | '`.</summary>
function OneLine(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText.Trim, '\r?\n', ' | ');
end;

const
  Shapes: array[0..16] of TShape = (
    (N: 'first'; InClause: 'uses~  CfBeta,~  System.SysUtils;'; OutClause: 'uses~  System.SysUtils,~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'middle'; InClause: 'uses~  System.SysUtils,~  CfBeta,~  System.Classes;'; OutClause: 'uses~  System.SysUtils,~  System.Classes,~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'only'; InClause: 'uses~  CfBeta;'; OutClause: 'uses~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'inline'; InClause: 'uses System.SysUtils, CfBeta, System.Classes;'; OutClause: 'uses System.SysUtils, System.Classes, CfBeta.Untangle;~'; Keep: ''),
    (N: 'j5'; InClause: 'uses~  System.SysUtils {$IFDEF MSWINDOWS}, System.Classes {$ENDIF},~  CfBeta;';
      OutClause: 'uses~  System.SysUtils {$IFDEF MSWINDOWS}, System.Classes {$ENDIF},~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'c9-guarded'; InClause: 'uses~  System.SysUtils,~{$IFDEF MSWINDOWS}~  CfBeta,~{$ENDIF}~  System.Classes;';
      OutClause: 'uses~  System.SysUtils,~  System.Classes,~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'c9-inline'; InClause: 'uses~  System.SysUtils {$IFDEF MSWINDOWS}, CfBeta{$ENDIF};'; OutClause: 'uses~  System.SysUtils,~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'inpath'; InClause: 'uses~  System.SysUtils,~  CfBeta in ''.\{b}\..\.//CfBeta.pas'';'; OutClause: 'uses~  System.SysUtils,~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'leading-comment'; InClause: 'uses~  System.SysUtils~  , CfBeta~  // note~  , System.Classes;';
      OutClause: 'uses~  System.SysUtils~  // note~  , System.Classes, CfBeta.Untangle;~'; Keep: ''),
    (N: 'middle-comment'; InClause: 'uses~  System.SysUtils,~  CfBeta,~  // note~  System.Classes;';
      OutClause: 'uses~  System.SysUtils,~  // note~  System.Classes,~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'leading-first'; InClause: 'uses~  CfBeta~  , System.SysUtils;'; OutClause: 'uses~  System.SysUtils, CfBeta.Untangle;~'; Keep: ''),
    (N: 'last'; InClause: 'uses~  System.SysUtils,~  CfBeta.Untangle,~  CfBeta;'; OutClause: 'uses~  System.SysUtils,~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'leading-last'; InClause: 'uses~  System.SysUtils~  , CfBeta.Untangle~  , CfBeta;'; OutClause: 'uses~  System.SysUtils~  , CfBeta.Untangle;~'; Keep: ''),
    (N: 'c5-warn-last'; InClause: 'uses~  System.SysUtils {$WARN SYMBOL_PLATFORM OFF},~  CfBeta;';
      OutClause: 'uses~  System.SysUtils {$WARN SYMBOL_PLATFORM OFF},~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'c5-region-only'; InClause: 'uses {$REGION ''peer''}~  CfBeta {$ENDREGION};'; OutClause: 'uses {$REGION ''peer''}~  CfBeta.Untangle {$ENDREGION};~'; Keep: ''),
    (N: 'c5-hints-last'; InClause: 'uses~  System.SysUtils, {$HINTS OFF}~  CfBeta;'; OutClause: 'uses~  System.SysUtils, {$HINTS OFF}~  CfBeta.Untangle;~'; Keep: ''),
    (N: 'last-comment'; InClause: 'uses~  System.SysUtils,~  CfBeta.Untangle,~  // note~  CfBeta;'; OutClause: 'uses~  System.SysUtils,~  CfBeta.Untangle;~';
      Keep: '  CfBeta.Untangle;~  // note~~'));

constructor TCE.Create(pFx: TC4Fx; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
end;

function TCE.Prepare(const pName: string; pCheck: Boolean): TPrep;
begin
  Result.Root:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\' + pName, pName, False);
  Result.Db:= FFx.P(pName + '.sqlite');
  var Proj: string:= TDirectory.GetFiles(Result.Root, '*.dproj')[0];
  var Rc: Integer:= TT3s5.IndexProject(FFx, Proj, Result.Db);
  if pCheck then
    FRec.Add(pName + ' indexed', Rc = 0, 'exit=' + IntToStr(Rc));
end;

function TCE.Plan(const pDb, pTag: string; out pDumpRaw, pPlanFile: string): string;
begin
  var R: TCfRun:= TT3s5.RunCycles(FFx, pDb, pTag, ['--edges', '--causes', '--plan', '--format', 'text', '--library-db', 'none']);
  FRec.Add(pTag + ' plan exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  pDumpRaw:= R.DumpRaw;
  pPlanFile:= R.PlanFile;
  Result:= R.Text;
end;

procedure TCE.Run;
begin
  var Dump, PlanFile: string;
  // ---- commentclause
  var C: TPrep:= Prepare('commentclause', True);
  var Raw: string:= TT3s5.CyclesText(FFx, C.Db);
  FRec.Add('commentclause control: the 2-unit cycle exists before the plan', C4Rx(Raw, 'cfalpha') and C4Rx(Raw, 'cfbeta') and (not C4Rx(Raw, 'No circular')), OneLine(Raw));
  var PlanText: string:= Plan(C.Db, 'commentclause', Dump, PlanFile);
  FRec.Add('verdict mechanical', C4Rx(Dump, 'verdict=mechanical'), Dump.Trim);
  FRec.Add('no refusal kinds', C4Rx(Dump, 'refusals=' + #9), Dump.Trim);
  FRec.Add('no manual uses-clause step', not C4Rx(PlanText, '(?m)^E\d+\. In the \w+ uses clause'));
  var Alpha: string:= FileBlock(PlanText, 'CfAlpha.pas');
  FRec.Add('CfAlpha has an edit block', Alpha <> '');
  var M: TMatch:= TRegEx.Match(Alpha, '(?ims)^E\d+\. Replace line 17\. Current text:\r?\n```pascal\r?\n(?<cur>.*?)\r?\n```\r?\nNew text:\r?\n```pascal\r?\n(?<new>.*?)\r?\n```');
  FRec.Add('CfAlpha: Replace line 17 (the trailing-comment line)', M.Success, OneLine(Alpha));
  if M.Success then
  begin
    var NewTxt: string:= M.Groups['new'].Value;
    FRec.Add('New text keeps `// why`', C4Rx(NewTxt, '// why'), NewTxt);
    FRec.Add('New text names CfBeta.Untangle', C4Rx(NewTxt, 'CfBeta\.Untangle'), NewTxt);
    FRec.Add('New text drops the CfBeta entry', not C4Rx(NewTxt, '\bCfBeta[;,]'), NewTxt);
  end;
  FRec.Add('the comment line 16 is in no edit', not C4Rx(Alpha, 'CfBeta supplies the limit'));
  var Fo: TCfFollow:= TT3s5.Follow(FFx, PlanFile, 1, '');
  FRec.Add('follow-cycle-plan applies every step (exit 0)', Fo.ExitCode = 0, Fo.Text);
  var After: string:= TT3s5.ReadText(TPath.Combine(C.Root, 'CfAlpha.pas'));
  FRec.Add('applied CfAlpha keeps the comment line', After.Contains('  // CfBeta supplies the limit'));
  FRec.Add('applied CfAlpha keeps the trailing comment', C4Rx(After, 'CfBeta\.Untangle; // why: the limit lives there'));
  TT3s5.IndexProject(FFx, TDirectory.GetFiles(C.Root, '*.dproj')[0], C.Db);
  var Raw2: string:= TT3s5.CyclesText(FFx, C.Db);
  FRec.Add('after the plan: no cycle', C4Rx(Raw2, 'No circular'), OneLine(Raw2));

  // ---- ifdefclause
  var I: TPrep:= Prepare('ifdefclause', True);
  Raw:= TT3s5.CyclesText(FFx, I.Db);
  FRec.Add('ifdefclause control: the 2-unit cycle exists before the plan', C4Rx(Raw, 'cfalpha') and (not C4Rx(Raw, 'No circular')), OneLine(Raw));
  PlanText:= Plan(I.Db, 'ifdefclause', Dump, PlanFile);
  FRec.Add('prints refused: directive naming CfAlpha line 16', C4Rx(PlanText, 'refused: directive[^\r\n]*line 16'));
  FRec.Add('verdict refused', C4Rx(Dump, 'verdict=refused'), Dump.Trim);
  FRec.Add('refusal kind directive', C4Rx(Dump, 'refusals=[^' + #9 + ']*\bdirective\b'), Dump.Trim);
  Alpha:= FileBlock(PlanText, 'CfAlpha.pas');
  FRec.Add('CfAlpha gets no Replace/Delete edit (the directive is never rewritten)', not C4Rx(Alpha, '(?m)^E\d+\. (Replace|Delete) '), OneLine(Alpha));

  // ---- clause variants (fix round 1)
  var Base: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\cyclefix\commentclause\CfAlpha.pas'), TEncoding.UTF8);
  var Old: string:= Txt('uses~  System.SysUtils,~  // CfBeta supplies the limit~  CfBeta; // why: the limit lives there');
  FRec.Add('variants: the commentclause clause block is where the cases expect it', Base.Contains(Old));
  for var K: TShape in Shapes do
  begin
    var Tag: string:= 'variant-' + K.N;
    var Root: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\commentclause', Tag, False);
    TFile.WriteAllText(TPath.Combine(Root, 'CfAlpha.pas'), Base.Replace(Old, Txt(K.InClause)), TEncoding.ASCII);
    var Db: string:= FFx.P(Tag + '.sqlite');
    var Proj: string:= TPath.Combine(Root, 'CommentClause.dproj');
    TT3s5.IndexProject(FFx, Proj, Db);
    Raw:= TT3s5.CyclesText(FFx, Db);
    FRec.Add(K.N + ': control -- the cycle exists before the plan', C4Rx(Raw, 'cfalpha') and (not C4Rx(Raw, 'No circular')));
    Plan(Db, Tag, Dump, PlanFile);
    FRec.Add(K.N + ': verdict mechanical, no refusal', C4Rx(Dump, 'verdict=mechanical' + #9 + 'refusals=' + #9), Dump.Trim);
    Fo:= TT3s5.Follow(FFx, PlanFile, 1, '');
    FRec.Add(K.N + ': follower applies every step (exit 0)', Fo.ExitCode = 0, Fo.Text);
    After:= TT3s5.ReadText(TPath.Combine(Root, 'CfAlpha.pas'));
    var Got: string:= TRegEx.Match(After, '(?s)(?<=implementation\r\n\r\n)uses.*?;[^\r\n]*\r\n').Value;
    FRec.Add(K.N + ': applied clause is exactly the expected text', Got = Txt(K.OutClause), 'got [' + Got.Replace(#13#10, '\n') + ']');
    if K.Keep <> '' then
      FRec.Add(K.N + ': the comment line survives right after the clause', After.Contains(Txt(K.Keep)));
    TT3s5.IndexProject(FFx, Proj, Db);
    Raw2:= TT3s5.CyclesText(FFx, Db);
    FRec.Add(K.N + ': after the plan, no cycle', C4Rx(Raw2, 'No circular'), OneLine(Raw2));
  end;
end;

procedure TDLT3s5CyclefixClauseEditsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s5clause');
  try
    var Run: TCE:= TCE.Create(Fx, FRec);
    try
      Run.Run;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s5CyclefixClauseEditsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5CyclefixClauseEditsTest.T1CyclefixClauseEditsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: commentclause indexed
  //REG: commentclause plan exit 0
  //REG: ifdefclause indexed
  //REG: ifdefclause plan exit 0
  //REG: first: control -- the cycle exists before the plan
  //REG: variant-first plan exit 0
  //REG: first: verdict mechanical, no refusal
  //REG: first: follower applies every step (exit 0)
  //REG: first: applied clause is exactly the expected text
  //REG: first: after the plan, no cycle
  //REG: middle: control -- the cycle exists before the plan
  //REG: variant-middle plan exit 0
  //REG: middle: verdict mechanical, no refusal
  //REG: middle: follower applies every step (exit 0)
  //REG: middle: applied clause is exactly the expected text
  //REG: middle: after the plan, no cycle
  //REG: only: control -- the cycle exists before the plan
  //REG: variant-only plan exit 0
  //REG: only: verdict mechanical, no refusal
  //REG: only: follower applies every step (exit 0)
  //REG: only: applied clause is exactly the expected text
  //REG: only: after the plan, no cycle
  //REG: inline: control -- the cycle exists before the plan
  //REG: variant-inline plan exit 0
  //REG: inline: verdict mechanical, no refusal
  //REG: inline: follower applies every step (exit 0)
  //REG: inline: applied clause is exactly the expected text
  //REG: inline: after the plan, no cycle
  //REG: j5: control -- the cycle exists before the plan
  //REG: variant-j5 plan exit 0
  //REG: j5: verdict mechanical, no refusal
  //REG: j5: follower applies every step (exit 0)
  //REG: j5: applied clause is exactly the expected text
  //REG: j5: after the plan, no cycle
  //REG: c9-guarded: control -- the cycle exists before the plan
  //REG: variant-c9-guarded plan exit 0
  //REG: c9-guarded: verdict mechanical, no refusal
  //REG: c9-guarded: follower applies every step (exit 0)
  //REG: c9-guarded: applied clause is exactly the expected text
  //REG: c9-guarded: after the plan, no cycle
  //REG: c9-inline: control -- the cycle exists before the plan
  //REG: variant-c9-inline plan exit 0
  //REG: c9-inline: verdict mechanical, no refusal
  //REG: c9-inline: follower applies every step (exit 0)
  //REG: c9-inline: applied clause is exactly the expected text
  //REG: c9-inline: after the plan, no cycle
  //REG: inpath: control -- the cycle exists before the plan
  //REG: variant-inpath plan exit 0
  //REG: inpath: verdict mechanical, no refusal
  //REG: inpath: follower applies every step (exit 0)
  //REG: inpath: applied clause is exactly the expected text
  //REG: inpath: after the plan, no cycle
  //REG: leading-comment: control -- the cycle exists before the plan
  //REG: variant-leading-comment plan exit 0
  //REG: leading-comment: verdict mechanical, no refusal
  //REG: leading-comment: follower applies every step (exit 0)
  //REG: leading-comment: applied clause is exactly the expected text
  //REG: leading-comment: after the plan, no cycle
  //REG: middle-comment: control -- the cycle exists before the plan
  //REG: variant-middle-comment plan exit 0
  //REG: middle-comment: verdict mechanical, no refusal
  //REG: middle-comment: follower applies every step (exit 0)
  //REG: middle-comment: applied clause is exactly the expected text
  //REG: middle-comment: after the plan, no cycle
  //REG: leading-first: control -- the cycle exists before the plan
  //REG: variant-leading-first plan exit 0
  //REG: leading-first: verdict mechanical, no refusal
  //REG: leading-first: follower applies every step (exit 0)
  //REG: leading-first: applied clause is exactly the expected text
  //REG: leading-first: after the plan, no cycle
  //REG: last: control -- the cycle exists before the plan
  //REG: variant-last plan exit 0
  //REG: last: verdict mechanical, no refusal
  //REG: last: follower applies every step (exit 0)
  //REG: last: applied clause is exactly the expected text
  //REG: last: after the plan, no cycle
  //REG: leading-last: control -- the cycle exists before the plan
  //REG: variant-leading-last plan exit 0
  //REG: leading-last: verdict mechanical, no refusal
  //REG: leading-last: follower applies every step (exit 0)
  //REG: leading-last: applied clause is exactly the expected text
  //REG: leading-last: after the plan, no cycle
  //REG: c5-warn-last: control -- the cycle exists before the plan
  //REG: variant-c5-warn-last plan exit 0
  //REG: c5-warn-last: verdict mechanical, no refusal
  //REG: c5-warn-last: follower applies every step (exit 0)
  //REG: c5-warn-last: applied clause is exactly the expected text
  //REG: c5-warn-last: after the plan, no cycle
  //REG: c5-region-only: control -- the cycle exists before the plan
  //REG: variant-c5-region-only plan exit 0
  //REG: c5-region-only: verdict mechanical, no refusal
  //REG: c5-region-only: follower applies every step (exit 0)
  //REG: c5-region-only: applied clause is exactly the expected text
  //REG: c5-region-only: after the plan, no cycle
  //REG: c5-hints-last: control -- the cycle exists before the plan
  //REG: variant-c5-hints-last plan exit 0
  //REG: c5-hints-last: verdict mechanical, no refusal
  //REG: c5-hints-last: follower applies every step (exit 0)
  //REG: c5-hints-last: applied clause is exactly the expected text
  //REG: c5-hints-last: after the plan, no cycle
  //REG: last-comment: control -- the cycle exists before the plan
  //REG: variant-last-comment plan exit 0
  //REG: last-comment: verdict mechanical, no refusal
  //REG: last-comment: follower applies every step (exit 0)
  //REG: last-comment: applied clause is exactly the expected text
  //REG: last-comment: the comment line survives right after the clause
  //REG: last-comment: after the plan, no cycle
  //REGISTRY-BEGIN
  TC4Registry.Add('T1CyclefixClauseEditsCheck', [
    'commentclause control: the 2-unit cycle exists before the plan', 'verdict mechanical', 'no refusal kinds', 'no manual uses-clause step',
    'CfAlpha has an edit block', 'CfAlpha: Replace line 17 (the trailing-comment line)', 'New text keeps `// why`', 'New text names CfBeta.Untangle',
    'New text drops the CfBeta entry', 'the comment line 16 is in no edit', 'follow-cycle-plan applies every step (exit 0)',
    'applied CfAlpha keeps the comment line', 'applied CfAlpha keeps the trailing comment', 'after the plan: no cycle',
    'ifdefclause control: the 2-unit cycle exists before the plan', 'prints refused: directive naming CfAlpha line 16', 'verdict refused',
    'refusal kind directive', 'CfAlpha gets no Replace/Delete edit (the directive is never rewritten)',
    'variants: the commentclause clause block is where the cases expect it', 'commentclause indexed', 'commentclause plan exit 0', 'ifdefclause indexed',
    'ifdefclause plan exit 0', 'first: control -- the cycle exists before the plan', 'variant-first plan exit 0', 'first: verdict mechanical, no refusal',
    'first: follower applies every step (exit 0)', 'first: applied clause is exactly the expected text', 'first: after the plan, no cycle',
    'middle: control -- the cycle exists before the plan', 'variant-middle plan exit 0', 'middle: verdict mechanical, no refusal',
    'middle: follower applies every step (exit 0)', 'middle: applied clause is exactly the expected text', 'middle: after the plan, no cycle',
    'only: control -- the cycle exists before the plan', 'variant-only plan exit 0', 'only: verdict mechanical, no refusal',
    'only: follower applies every step (exit 0)', 'only: applied clause is exactly the expected text', 'only: after the plan, no cycle',
    'inline: control -- the cycle exists before the plan', 'variant-inline plan exit 0', 'inline: verdict mechanical, no refusal',
    'inline: follower applies every step (exit 0)', 'inline: applied clause is exactly the expected text', 'inline: after the plan, no cycle',
    'j5: control -- the cycle exists before the plan', 'variant-j5 plan exit 0', 'j5: verdict mechanical, no refusal',
    'j5: follower applies every step (exit 0)', 'j5: applied clause is exactly the expected text', 'j5: after the plan, no cycle',
    'c9-guarded: control -- the cycle exists before the plan', 'variant-c9-guarded plan exit 0', 'c9-guarded: verdict mechanical, no refusal',
    'c9-guarded: follower applies every step (exit 0)', 'c9-guarded: applied clause is exactly the expected text', 'c9-guarded: after the plan, no cycle',
    'c9-inline: control -- the cycle exists before the plan', 'variant-c9-inline plan exit 0', 'c9-inline: verdict mechanical, no refusal',
    'c9-inline: follower applies every step (exit 0)', 'c9-inline: applied clause is exactly the expected text', 'c9-inline: after the plan, no cycle',
    'inpath: control -- the cycle exists before the plan', 'variant-inpath plan exit 0', 'inpath: verdict mechanical, no refusal',
    'inpath: follower applies every step (exit 0)', 'inpath: applied clause is exactly the expected text', 'inpath: after the plan, no cycle',
    'leading-comment: control -- the cycle exists before the plan', 'variant-leading-comment plan exit 0', 'leading-comment: verdict mechanical, no refusal',
    'leading-comment: follower applies every step (exit 0)', 'leading-comment: applied clause is exactly the expected text',
    'leading-comment: after the plan, no cycle', 'middle-comment: control -- the cycle exists before the plan', 'variant-middle-comment plan exit 0',
    'middle-comment: verdict mechanical, no refusal', 'middle-comment: follower applies every step (exit 0)',
    'middle-comment: applied clause is exactly the expected text', 'middle-comment: after the plan, no cycle',
    'leading-first: control -- the cycle exists before the plan', 'variant-leading-first plan exit 0', 'leading-first: verdict mechanical, no refusal',
    'leading-first: follower applies every step (exit 0)', 'leading-first: applied clause is exactly the expected text',
    'leading-first: after the plan, no cycle', 'last: control -- the cycle exists before the plan', 'variant-last plan exit 0',
    'last: verdict mechanical, no refusal', 'last: follower applies every step (exit 0)', 'last: applied clause is exactly the expected text',
    'last: after the plan, no cycle', 'leading-last: control -- the cycle exists before the plan', 'variant-leading-last plan exit 0',
    'leading-last: verdict mechanical, no refusal', 'leading-last: follower applies every step (exit 0)',
    'leading-last: applied clause is exactly the expected text', 'leading-last: after the plan, no cycle',
    'c5-warn-last: control -- the cycle exists before the plan', 'variant-c5-warn-last plan exit 0', 'c5-warn-last: verdict mechanical, no refusal',
    'c5-warn-last: follower applies every step (exit 0)', 'c5-warn-last: applied clause is exactly the expected text',
    'c5-warn-last: after the plan, no cycle', 'c5-region-only: control -- the cycle exists before the plan', 'variant-c5-region-only plan exit 0',
    'c5-region-only: verdict mechanical, no refusal', 'c5-region-only: follower applies every step (exit 0)',
    'c5-region-only: applied clause is exactly the expected text', 'c5-region-only: after the plan, no cycle',
    'c5-hints-last: control -- the cycle exists before the plan', 'variant-c5-hints-last plan exit 0', 'c5-hints-last: verdict mechanical, no refusal',
    'c5-hints-last: follower applies every step (exit 0)', 'c5-hints-last: applied clause is exactly the expected text',
    'c5-hints-last: after the plan, no cycle', 'last-comment: control -- the cycle exists before the plan', 'variant-last-comment plan exit 0',
    'last-comment: verdict mechanical, no refusal', 'last-comment: follower applies every step (exit 0)',
    'last-comment: applied clause is exactly the expected text', 'last-comment: the comment line survives right after the clause',
    'last-comment: after the plan, no cycle']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5CyclefixClauseEditsTest);

end.
