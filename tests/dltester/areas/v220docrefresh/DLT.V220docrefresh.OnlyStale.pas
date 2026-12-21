unit DLT.V220docrefresh.OnlyStale;

/// <summary>2.2 DOCREFRESH: `document --apply --only-stale` rewrites existing managed facts blocks in place --
/// only the lines strictly between an existing AUTO_BEGIN and AUTO_END fence change, no new block is added, and
/// every other line of the file (hand-written /// text included) is byte-identical afterwards.</summary>
/// <remarks>Fixture uR.pas: Alpha (stale fence, a hand remark line before it and a hand &lt;param&gt; AFTER the
/// remarks -- the shape SELFLINT2 lost in LSP.Server ComputeHoverAt), Gamma (stale fence and no &lt;returns&gt;, so a
/// full apply also adds a tag OUTSIDE the fence) and Beta (undocumented, called -- a full apply creates a block).
/// Survival checker: the lines outside every fence must be the same sequence before and after; its positive
/// controls are the full apply on the same fixture and a literal before/after pair of the f071a7380 loss. Category
/// v220docrefresh.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>`document --only-stale` provenance contract (DOCREFRESH).</summary>
  [TestFixture]
  [Category('v220docrefresh')]
  TDLV220docrefreshOnlyStaleTest = class
  strict private
    FStale: TD4Fx;
    FFull: TD4Fx;
    FBefore: string;
    FStaleText: string;
    FStaleOut: string;
    FStaleExit: Integer;
    FSecondOut: string;
    FFullText: string;
    function Lines: TArray<string>;
    class function Block(const pText, pName: string): string; static;
  public
    /// <summary>Stages two copies of the fixture; runs --only-stale twice (reindex between) on one, a full apply on the other.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Alpha's stale facts block is refreshed (Nobody -> the real caller Drive).</summary>
    [Test] procedure RefreshesStaleFence;
    /// <summary>Gamma's stale facts block is refreshed too, and it gets no &lt;returns&gt; (outside the fence).</summary>
    [Test] procedure RefreshesFenceOnlyNotTagsOutside;
    /// <summary>No new block: Beta stays undocumented; the file holds the same number of fences.</summary>
    [Test] procedure AddsNoNewBlock;
    /// <summary>THE CONTRACT: every line outside the fences is the same sequence before and after.</summary>
    [Test] procedure LinesOutsideFencesByteIdentical;
    /// <summary>A second run after a reindex writes nothing (fixed point).</summary>
    [Test] procedure SecondRunIsNoOp;
    /// <summary>The run names how many declarations it withheld (changes outside a fence / no fence).</summary>
    [Test] procedure ReportsWithheldDecls;
    /// <summary>POSITIVE CONTROL: on the same fixture the full apply changes lines outside the fences.</summary>
    [Test] procedure FullApplyChangesOutsideFences;
    /// <summary>POSITIVE CONTROL: the survival checker flags the f071a7380 loss (hand params after the block removed).</summary>
    [Test] procedure SurvivalCheckerFlagsSelflint2Loss;
    /// <summary>The lines of pText outside every AUTO_BEGIN..AUTO_END fence (the marker lines themselves kept).</summary>
    /// <param name="pText">A whole file's text.</param>
    /// <returns>The lines, in order, with each fence interior left out.</returns>
    class function OutsideFences(const pText: string): TArray<string>; static;
    /// <summary>The hand /// lines outside fences in pBefore that pAfter no longer holds (multiset difference).</summary>
    /// <param name="pBefore">The file before the run.</param>
    /// <param name="pAfter">The file after the run.</param>
    /// <returns>The lost lines, trimmed; empty when every hand line survived.</returns>
    class function LostHandLines(const pBefore, pAfter: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils, System.StrUtils, System.Generics.Collections,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  FENCE_BEGIN = '<!-- drag-lint:auto BEGIN -->';
  FENCE_END = '<!-- drag-lint:auto END -->';

function TDLV220docrefreshOnlyStaleTest.Lines: TArray<string>;
begin
  Result:= [
    'unit uR;', 'interface', 'type', '  TR = class', '  public',
    '    /// <summary>Alpha hand summary.</summary>', '    /// <param name="pA">The value.</param>', '    /// <remarks>',
    '    /// Hand remark line before the fence.',
    '    /// <!-- drag-lint:auto BEGIN -->', '    /// <para>Called from: uR.Nobody (uR.pas)</para>',
    '    /// <!-- drag-lint:auto END -->', '    /// </remarks>',
    '    /// <param name="pB">Hand param written after the managed block.</param>', '    procedure Alpha(pA, pB: Integer);',
    '    function Beta(pA: Integer): Integer;',
    '    /// <summary>Gamma hand summary.</summary>', '    /// <param name="pA">The value.</param>', '    /// <remarks>',
    '    /// <!-- drag-lint:auto BEGIN -->', '    /// <para>Called from: uR.Nobody (uR.pas)</para>',
    '    /// <!-- drag-lint:auto END -->', '    /// </remarks>', '    function Gamma(pA: Integer): Integer;',
    '  end;', 'procedure Drive;', 'implementation',
    'procedure TR.Alpha(pA, pB: Integer);', 'begin', '  if pA > pB then Exit;', 'end;',
    'function TR.Beta(pA: Integer): Integer;', 'begin', '  Result := pA;', 'end;',
    'function TR.Gamma(pA: Integer): Integer;', 'begin', '  Result := pA;', 'end;',
    'procedure Drive;', 'var', '  P: TR;', 'begin', '  P := TR.Create;', '  try',
    '    P.Alpha(1, 2);', '    P.Beta(2);', '    P.Gamma(3);', '  finally', '    P.Free;', '  end;', 'end;', 'end.'];
end;

class function TDLV220docrefreshOnlyStaleTest.Block(const pText, pName: string): string;
begin
  Result:= TD1.BlockAbove(TD1.Lines(pText), '^\s*(class\s+)?(procedure|function)\s+' + pName + '\b');
end;

class function TDLV220docrefreshOnlyStaleTest.OutsideFences(const pText: string): TArray<string>;
var
  Inside: Boolean;
  Res: TList<string>;
begin
  Inside:= False;
  Res:= TList<string>.Create;
  try
    for var L: string in TD1.Lines(pText) do
    begin
      if ContainsStr(L, FENCE_END) then Inside:= False;
      if not Inside then Res.Add(L);
      if ContainsStr(L, FENCE_BEGIN) then Inside:= True;
    end;
    Result:= Res.ToArray;
  finally
    Res.Free;
  end;
end;

class function TDLV220docrefreshOnlyStaleTest.LostHandLines(const pBefore, pAfter: string): TArray<string>;
var
  Have: TDictionary<string, Integer>;
  Lost: TList<string>;
  N: Integer;
begin
  Have:= TDictionary<string, Integer>.Create;
  Lost:= TList<string>.Create;
  try
    for var L: string in OutsideFences(pAfter) do
      if StartsStr('///', Trim(L)) then
      begin
        if not Have.TryGetValue(Trim(L), N) then N:= 0;
        Have.AddOrSetValue(Trim(L), N + 1);
      end;
    for var L: string in OutsideFences(pBefore) do
      if StartsStr('///', Trim(L)) then
      begin
        if Have.TryGetValue(Trim(L), N) and (N > 0) then Have[Trim(L)]:= N - 1
        else Lost.Add(Trim(L));
      end;
    Result:= Lost.ToArray;
  finally
    Lost.Free;
    Have.Free;
  end;
end;

procedure TDLV220docrefreshOnlyStaleTest.SetupFixture;
var
  Ec: Integer;
begin
  FStale:= TD4.Stage('drstale', 'uR', Lines);
  FFull:= TD4.Stage('drfull', 'uR', Lines);
  FBefore:= TD1.Get(FStale.Pas);
  FStaleOut:= TD4.Doc(FStale, ['--unit', FStale.Pas, '--apply', '--no-backup', '--only-stale'], FStaleExit);
  FStaleText:= TD1.Get(FStale.Pas);
  TD4.Reindex(FStale);
  FSecondOut:= TD4.Doc(FStale, ['--unit', FStale.Pas, '--only-stale'], Ec);
  TD4.Doc(FFull, ['--unit', FFull.Pas, '--apply', '--no-backup'], Ec);
  FFullText:= TD1.Get(FFull.Pas);
end;

procedure TDLV220docrefreshOnlyStaleTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FStale.Work);
  TDLWorkDir.Drop(FFull.Work);
end;

procedure TDLV220docrefreshOnlyStaleTest.RefreshesStaleFence;
begin
  Assert.IsTrue(TD1.M(Block(FStaleText, 'Alpha'), 'uR\.Drive') and not TD1.M(Block(FStaleText, 'Alpha'), '\.Nobody'),
    Block(FStaleText, 'Alpha') + #10 + FStaleOut);
end;

procedure TDLV220docrefreshOnlyStaleTest.RefreshesFenceOnlyNotTagsOutside;
begin
  Assert.IsTrue(TD1.M(Block(FStaleText, 'Gamma'), 'uR\.Drive') and not TD1.M(Block(FStaleText, 'Gamma'), '<returns'),
    Block(FStaleText, 'Gamma') + #10 + FStaleOut);
end;

procedure TDLV220docrefreshOnlyStaleTest.AddsNoNewBlock;
begin
  Assert.AreEqual('', Trim(Block(FStaleText, 'Beta')), FStaleOut);
  Assert.IsTrue(TD4.Count(FBefore, FENCE_BEGIN) = TD4.Count(FStaleText, FENCE_BEGIN), FStaleText);
end;

procedure TDLV220docrefreshOnlyStaleTest.LinesOutsideFencesByteIdentical;
begin
  Assert.AreEqual(string.Join(#10, OutsideFences(FBefore)), string.Join(#10, OutsideFences(FStaleText)),
    'exit ' + FStaleExit.ToString + #10 + FStaleOut);
  Assert.IsTrue(Length(LostHandLines(FBefore, FStaleText)) = 0, string.Join(#10, LostHandLines(FBefore, FStaleText)));
end;

procedure TDLV220docrefreshOnlyStaleTest.SecondRunIsNoOp;
begin
  Assert.IsTrue(TD1.M(FSecondOut, 'nothing to document|, 0 edit'), FSecondOut);
end;

procedure TDLV220docrefreshOnlyStaleTest.ReportsWithheldDecls;
begin
  Assert.IsTrue(TD1.M(FStaleOut, 'withheld by --only-stale'), FStaleOut);
end;

procedure TDLV220docrefreshOnlyStaleTest.FullApplyChangesOutsideFences;
begin
  Assert.AreNotEqual(string.Join(#10, OutsideFences(FBefore)), string.Join(#10, OutsideFences(FFullText)), FFullText);
  Assert.IsTrue(TD1.M(Block(FFullText, 'Beta'), '<summary|BEGIN'), FFullText);
end;

procedure TDLV220docrefreshOnlyStaleTest.SurvivalCheckerFlagsSelflint2Loss;
const
  BEFORE_TEXT =
    '    /// <remarks>'#13#10 +
    '    /// <!-- drag-lint:auto BEGIN -->'#13#10 +
    '    /// <para>Called from: X.Y (X.pas)</para>'#13#10 +
    '    /// <!-- drag-lint:auto END -->'#13#10 +
    '    /// </remarks>'#13#10 +
    '    /// <param name="ADeclFile">The file of the declaration.</param>'#13#10 +
    '    /// <param name="ADeclLine">The line of the declaration.</param>'#13#10 +
    '    function ComputeHoverAt(const ADeclFile: string; ADeclLine: Integer): string;'#13#10;
  AFTER_TEXT =
    '    /// <remarks>'#13#10 +
    '    /// <!-- drag-lint:auto BEGIN -->'#13#10 +
    '    /// <para>Called from: X.Z (X.pas)</para>'#13#10 +
    '    /// <!-- drag-lint:auto END -->'#13#10 +
    '    /// </remarks>'#13#10 +
    '    function ComputeHoverAt(const ADeclFile: string; ADeclLine: Integer): string;'#13#10;
begin
  Assert.IsTrue(Length(LostHandLines(BEFORE_TEXT, AFTER_TEXT)) = 2, string.Join(#10, LostHandLines(BEFORE_TEXT, AFTER_TEXT)));
  Assert.IsTrue(Length(LostHandLines(BEFORE_TEXT, BEFORE_TEXT)) = 0, 'unchanged text lost lines');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220docrefreshOnlyStaleTest);

end.
