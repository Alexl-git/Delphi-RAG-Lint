unit DLT.T2m1.Fire;

/// <summary>Shared FIRE-marker suite of the 1.56 lane runners (OOA2, OOB1, OOB2): a fixture folder is indexed into a private DB, lint-all runs each rule, and the findings are compared with the "// FIRE rule" lines (firing and silent controls), with a file the index does not know, and with the defaults (ON or OFF).</summary>
/// <remarks>Same expectations as the runners. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Check ids are "&lt;rule&gt; controls|fires N|silent|once|no index|default|enable".</remarks>

interface

uses
  DLT.T2c4.Common;

type
  /// <summary>Static suite runner.</summary>
  TT2mFire = class
  public
    /// <summary>Runs the controls of the runners: per rule has-controls, fires, silent elsewhere, once; per rule without the index (silent or same lines); per rule default state; --enable of the OFF rules.</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pFixRel">Repo-relative fixture folder.</param>
    /// <param name="pRules">Rule ids.</param>
    /// <param name="pNeedIndex">Rules that are silent without the index.</param>
    /// <param name="pOffRules">Rules checked with --enable as well; OFF by default unless ON_SINCE_27 names them.</param>
    /// <param name="pMinControls">Minimum number of FIRE lines per rule.</param>
    /// <param name="pEnableInRuleRuns">Whether --enable accompanies --rule for OFF rules.</param>
    /// <param name="pOnce">Whether the once-per-line check runs.</param>
    /// <param name="pNoIndex">Whether the file-the-index-does-not-know section runs.</param>
    /// <param name="pDefaults">Whether the defaults section runs.</param>
    /// <param name="pFires">Per rule (same order as pRules), the number of FIRE lines: the runners print one fires check per line, so the ids are "<rule> fires 1" .. "<rule> fires N" (see TTwinKit.FireIds).</param>
    class procedure Run(pRec: TC4Rec; const pTag, pFixRel: string; const pRules, pNeedIndex, pOffRules: array of string; pMinControls: Integer; pEnableInRuleRuns, pOnce, pNoIndex, pDefaults: Boolean; const pFires: array of Integer);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.TwinKit;

function InList(const pList: array of string; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

function CountOf(const pKeys: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var K: string in pKeys do
    if K.EndsWith(' ' + pRule, True) then
      Inc(Result);
end;

function SortedJoin(const pList: TArray<string>): string;
begin
  var A: TArray<string>:= Copy(pList);
  TArray.Sort<string>(A);
  Result:= string.Join(' ', A);
end;

const
  { ON in the catalogue since 1.67, really run unasked since 2.7 (CLAIMS27-A) }
  ON_SINCE_27: array[0..0] of string = ('variant-in-loop');

class procedure TT2mFire.Run(pRec: TC4Rec; const pTag, pFixRel: string; const pRules, pNeedIndex, pOffRules: array of string; pMinControls: Integer; pEnableInRuleRuns, pOnce, pNoIndex, pDefaults: Boolean; const pFires: array of Integer);  // dl:ok too-many-parameters@d1b3 -- REVIEWED 2026-12-04 DTEST2m: suite switches kept flat, one call per twin
begin
  var Fx: TC4Fx:= TC4Fx.Create(pTag);
  try
    Fx.CopyFixture(pFixRel, 'src');
    Fx.Put('cfg.json', '{}');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Cfg: string:= Fx.P('cfg.json');
    for var RuleIdx: Integer:= 0 to High(pRules) do
    begin
      var Rule: string:= pRules[RuleIdx];
      var FireCount: Integer:= 0;
      if RuleIdx <= High(pFires) then
        FireCount:= pFires[RuleIdx];
      var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), Rule);
      var Args: TArray<string>:= ['lint-all', '--db', Fx.Db, '--config', Cfg, '--rule', Rule];
      if pEnableInRuleRuns and InList(pOffRules, Rule) then
        Args:= Args + ['--enable', Rule];
      var Got: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, Args));
      pRec.Add(Rule + ' controls', Length(Want) >= pMinControls, IntToStr(Length(Want)));
      TTwinKit.FireEach(pRec, Rule + ' fires', FireCount, Want, TTwinKit.Minus(Want, Got));
      pRec.Add(Rule + ' silent', Length(TTwinKit.Minus(Got, Want)) = 0, TTwinKit.Join(TTwinKit.Minus(Got, Want)));
      if pOnce then
        pRec.Add(Rule + ' once', Length(TTwinKit.Dups(Got)) = 0, TTwinKit.Join(TTwinKit.Dups(Got)));
    end;
    if pNoIndex then
    begin
      Fx.Put('other\Lone.pas', 'unit Lone;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
      var OtherDb: string:= Fx.P('other.sqlite');
      TTwinKit.Eng(Fx, ['index', Fx.P('other'), '--db', OtherDb]);
      for var Rule: string in pRules do
      begin
        var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), Rule);
        var FileName: string:= Want[0].Substring(0, Want[0].IndexOf(':'));
        var Mine: TArray<string>:= nil;
        for var W: string in Want do
          if W.StartsWith(FileName + ':') then
            Mine:= Mine + [W];
        var Args: TArray<string>:= ['lint', Fx.P('src\' + FileName), '--db', OtherDb, '--config', Cfg, '--rule', Rule];
        if pEnableInRuleRuns and InList(pOffRules, Rule) then
          Args:= Args + ['--enable', Rule];
        var Got: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, Args));
        if InList(pNeedIndex, Rule) then
          pRec.Add(Rule + ' no index', Length(Got) = 0, TTwinKit.Join(Got))
        else
          pRec.Add(Rule + ' no index', SortedJoin(Got) = SortedJoin(Mine), TTwinKit.Join(Got));
      end;
    end;
    if pDefaults then
    begin
      var Def: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Cfg]));
      for var Rule: string in pRules do
      begin
        var N: Integer:= CountOf(Def, Rule);
        if InList(pOffRules, Rule) and not InList(ON_SINCE_27, Rule) then
          pRec.Add(Rule + ' default', N = 0, IntToStr(N) + ' findings')
        else
          pRec.Add(Rule + ' default', N = Length(TTwinKit.Wanted(Fx.P('src'), Rule)), IntToStr(N) + ' findings');
      end;
      if Length(pOffRules) > 0 then
      begin
        var Joined: string:= string.Join(',', pOffRules);
        var Onn: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Cfg, '--enable', Joined]));
        for var Rule: string in pOffRules do
        begin
          var N: Integer:= CountOf(Onn, Rule);
          pRec.Add(Rule + ' enable', N = Length(TTwinKit.Wanted(Fx.P('src'), Rule)), IntToStr(N) + ' findings');
        end;
      end;
    end;
  finally
    Fx.Free;
  end;
end;

end.