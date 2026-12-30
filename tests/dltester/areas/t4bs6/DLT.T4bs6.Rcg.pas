unit DLT.T4bs6.Rcg;

/// <summary>Shared engine of the three RC-G rule twins (run_v167_RCG1_rules / RCG2_rules / RCG3_rules, DTEST4B slice 6, 1.68): the table driven per-rule checks of the runners (FIRE lines, silent elsewhere, near-miss lines, firing controls, ON / OFF by default, overlap with the near rules) and the catalog rows of `rules --json`.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common, the lane engine copy; its rules\ folder equals the repo rules\, so the runners' "sync rules into the exe dir" step is not needed). Check ids are built exactly like the runner's Check names, so one test = one runner Check. Fixtures are read from the repo (tests\fixtures\v167\rcgN, tests\lint) and never written; configs are scratch files in the TC4Fx folder.</remarks>

interface

uses
  DLT.T2c4.Common;

type
  /// <summary>One rule case of an RC-G runner table.</summary>
  TRcgCase = record
    /// <summary>Rule id.</summary>
    Id: string;
    /// <summary>Repo-relative fixture path.</summary>
    FileRel: string;
    /// <summary>Repo-relative config path; empty = the fixture's sibling .config.json (RCG1 mode) or an enabled-only JSON (CfgEnable mode).</summary>
    CfgRel: string;
    /// <summary>Expected catalog category.</summary>
    Cat: string;
    /// <summary>Expected catalog default severity.</summary>
    Sev: string;
    /// <summary>Minimum FIRE lines (1 when 0).</summary>
    Min: Integer;
    /// <summary>JSON of the threshold-only config used for the plain run of an ON-by-default rule (empty = none).</summary>
    Thr: string;
    /// <summary>Near rules enabled in the overlap run.</summary>
    Near: TArray<string>;
    /// <summary>Overlap config JSON (empty = enabled: Id + Near).</summary>
    OvCfg: string;
    /// <summary>True when the rule ships ON by default.</summary>
    OnNow: Boolean;
  end;

  /// <summary>Shared RC-G run logic.</summary>
  TT6Rcg = class
  public
    /// <summary>Runs every per-rule check of the table and records them in pRec.</summary>
    /// <param name="pRec">Recorder.</param>
    /// <param name="pFx">Scratch folder owner.</param>
    /// <param name="pCases">The runner's case table.</param>
    /// <param name="pEnableCfg">True = the plain-config of a case is { "enabled": [id] } (RCG2 / RCG3); False = the case's CfgRel or the fixture's sibling .config.json (RCG1).</param>
    /// <param name="pQuietMarkers">True = a NEAR-MISS / GOOD comment marks a line that must stay silent (RCG2).</param>
    class procedure Cases(pRec: TC4Rec; pFx: TC4Fx; const pCases: array of TRcgCase; pEnableCfg, pQuietMarkers: Boolean);
    /// <summary>Records the `rules --json` catalog row checks of the table.</summary>
    /// <param name="pRec">Recorder.</param>
    /// <param name="pFx">Scratch folder owner.</param>
    /// <param name="pCases">The runner's case table.</param>
    /// <param name="pTitleCase">True = the check name spells the enabled flag True/False (as the runner prints it); False = true/false.</param>
    class procedure Catalog(pRec: TC4Rec; pFx: TC4Fx; const pCases: array of TRcgCase; pTitleCase: Boolean);
    /// <summary>Builds one case record.</summary>
    /// <param name="pId">Rule id.</param>
    /// <param name="pFileRel">Repo-relative fixture.</param>
    /// <param name="pCfgRel">Repo-relative config or empty.</param>
    /// <param name="pCat">Category.</param>
    /// <param name="pSev">Default severity.</param>
    /// <param name="pMin">Minimum FIRE lines.</param>
    /// <param name="pOnNow">ON by default.</param>
    /// <param name="pNear">Near rules.</param>
    /// <param name="pThr">Threshold JSON or empty.</param>
    /// <param name="pOvCfg">Overlap config JSON or empty.</param>
    /// <returns>The filled case record.</returns>
    class function Mk(const pId, pFileRel, pCfgRel, pCat, pSev: string; pMin: Integer; pOnNow: Boolean; const pNear: array of string; const pThr, pOvCfg: string): TRcgCase;
    /// <summary>Lint findings of one fixture file (spawned engine), optional config path.</summary>
    /// <param name="pFx">Scratch folder owner.</param>
    /// <param name="pFile">Absolute fixture path.</param>
    /// <param name="pCfg">Config path or empty.</param>
    /// <returns>Sorted distinct lines per rule are derived by the caller; this returns the raw rule/line pairs as "rule:line" strings.</returns>
    class function Findings(pFx: TC4Fx; const pFile, pCfg: string): TArray<string>;
    /// <summary>Distinct sorted lines of one rule out of a Findings result.</summary>
    /// <param name="pAll">Result of Findings.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>Distinct line numbers of pRule, ascending.</returns>
    class function LinesOf(const pAll: TArray<string>; const pRule: string): TArray<Integer>;
    /// <summary>Comma-joined text of an integer list.</summary>
    /// <param name="pList">The list.</param>
    /// <returns>The numbers joined by commas.</returns>
    class function Show(const pList: TArray<Integer>): string;
    /// <summary>True when pList holds pLine.</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>True when pLine is in pList.</returns>
    class function Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
    /// <summary>Writes a scratch config file and returns its path.</summary>
    /// <param name="pFx">Scratch folder owner.</param>
    /// <param name="pName">File name.</param>
    /// <param name="pJson">Text.</param>
    /// <returns>Absolute path of the written file.</returns>
    class function Cfg(pFx: TC4Fx; const pName, pJson: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.RuleCounts,
  DLT.TwinKit,
  DLT.T3s1.Common;

class function TT6Rcg.Mk(const pId, pFileRel, pCfgRel, pCat, pSev: string; pMin: Integer; pOnNow: Boolean; const pNear: array of string; const pThr, pOvCfg: string): TRcgCase;  // dl:ok too-many-parameters@aa8a -- REVIEWED 2026-12-06 DTEST4B: case record builder: one argument per column of the runner case table
begin
  Result.Id:= pId;
  Result.FileRel:= pFileRel;
  Result.CfgRel:= pCfgRel;
  Result.Cat:= pCat;
  Result.Sev:= pSev;
  Result.Min:= pMin;
  Result.OnNow:= pOnNow;
  Result.Near:= nil;
  for var S: string in pNear do
    Result.Near:= Result.Near + [S];
  Result.Thr:= pThr;
  Result.OvCfg:= pOvCfg;
end;

class function TT6Rcg.Cfg(pFx: TC4Fx; const pName, pJson: string): string;
begin
  pFx.Put(pName, pJson);
  Result:= pFx.P(pName);
end;

class function TT6Rcg.Findings(pFx: TC4Fx; const pFile, pCfg: string): TArray<string>;  // dl:ok method-order@7408 -- REVIEWED 2026-12-06 DTEST4B: helper class methods grouped by use, order of bodies is not part of any contract here
begin
  var A: TArray<string>:= ['lint', pFile];
  if pCfg <> '' then
    A:= A + ['--config', pCfg];
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, A) do
    Result:= Result + [F.Rule + ':' + IntToStr(F.Line)];
end;

class function TT6Rcg.LinesOf(const pAll: TArray<string>; const pRule: string): TArray<Integer>;
begin
  var S: TList<Integer>:= TList<Integer>.Create;
  try
    for var E: string in pAll do
      if E.StartsWith(pRule + ':') then
      begin
        var L: Integer:= StrToInt(E.Substring(pRule.Length + 1));
        if not S.Contains(L) then
          S.Add(L);
      end;
    S.Sort;
    Result:= S.ToArray;
  finally
    S.Free;
  end;
end;

class function TT6Rcg.Show(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

class function TT6Rcg.Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pList do
    if L = pLine then
      Exit(True);
end;

class procedure TT6Rcg.Cases(pRec: TC4Rec; pFx: TC4Fx; const pCases: array of TRcgCase; pEnableCfg, pQuietMarkers: Boolean);  // dl:ok boolean-flag-parameter@99df -- REVIEWED 2026-12-06 DTEST4B: mirrors the runner switch of the same name; a split adds nothing
begin
  for var C: TRcgCase in pCases do
  begin
    var Id: string:= C.Id;
    var Fil: string:= TDLPaths.Repo(C.FileRel);
    var Base: string:= TPath.GetFileNameWithoutExtension(Fil);
    var Fire: TArray<Integer>:= nil;
    var Quiet: TArray<Integer>:= nil;
    var Exp: string:= TPath.Combine(TPath.GetDirectoryName(Fil), Base + '.expected');
    if TFile.Exists(Exp) then
    begin
      for var D: string in TFile.ReadAllLines(Exp) do
      begin
        var T: string:= D.Trim;
        var M: TMatch:= TRegEx.Match(T, '^' + TRegEx.Escape(Id) + ' (\d+)$');
        if M.Success then
          Fire:= Fire + [StrToInt(M.Groups[1].Value)]
        else
        begin
          M:= TRegEx.Match(T, '^!' + TRegEx.Escape(Id) + ' (\d+)$');
          if M.Success then
            Quiet:= Quiet + [StrToInt(M.Groups[1].Value)];
        end;
      end;
    end
    else
    begin
      var N: Integer:= 0;
      for var L: string in TFile.ReadAllLines(Fil) do
      begin
        Inc(N);
        if TRegEx.IsMatch(L, '// FIRE ' + TRegEx.Escape(Id) + '\b') then
          Fire:= Fire + [N]
        else if pQuietMarkers and TRegEx.IsMatch(L, '// (NEAR-MISS|GOOD)') then
          Quiet:= Quiet + [N];
      end;
    end;
    var Cfg: string;
    if pEnableCfg then
      Cfg:= Self.Cfg(pFx, Id + '.cfg.json', '{ "enabled": ["' + Id + '"] }')
    else if C.CfgRel <> '' then
      Cfg:= TDLPaths.Repo(C.CfgRel)
    else
      Cfg:= TPath.ChangeExtension(Fil, '.config.json');
    var Got: TArray<Integer>:= LinesOf(Findings(pFx, Fil, Cfg), Id);
    for var L: Integer in Fire do
      pRec.Add('fires ' + Base + ' L' + IntToStr(L), Has(Got, L));
    var Extra: TArray<Integer>:= nil;
    for var L: Integer in Got do
      if not Has(Fire, L) then
        Extra:= Extra + [L];
    pRec.Add(Id + ' silent elsewhere in ' + Base + ' (' + IntToStr(Length(Fire)) + ' FIRE line(s))', Length(Extra) = 0, 'extra lines: ' + Show(Extra));
    for var L: Integer in Quiet do
      pRec.Add('near-miss ' + Base + ' L' + IntToStr(L) + ' silent', not Has(Got, L));
    var Min: Integer:= (if C.Min > 0 then C.Min else 1);
    pRec.Add(Id + ' has firing controls (' + IntToStr(Length(Fire)) + ' >= ' + IntToStr(Min) + ')', Length(Fire) >= Min);
    var Plain: TArray<Integer>:= LinesOf(Findings(pFx, Fil, ''), Id);
    if C.OnNow then
    begin
      var PCfg: string:= '';
      if C.Thr <> '' then
        PCfg:= Self.Cfg(pFx, Id + '.thr.json', C.Thr);
      var Pl: TArray<Integer>:= LinesOf(Findings(pFx, Fil, PCfg), Id);
      var PMiss: TArray<Integer>:= nil;
      for var L: Integer in Fire do
        if not Has(Pl, L) then
          PMiss:= PMiss + [L];
      var PExtra: TArray<Integer>:= nil;
      for var L: Integer in Pl do
        if not Has(Fire, L) then
          PExtra:= PExtra + [L];
      pRec.Add(Id + ' ON by default (1.67 DEFAULTS167): a plain lint reports exactly the FIRE lines', (Length(Fire) > 0) and (Length(PMiss) = 0) and (Length(PExtra) = 0), 'missed: ' + Show(PMiss) + ' extra: ' + Show(PExtra));
      if C.Thr <> '' then
        pRec.Add(Id + ' plain lint at the shipped threshold reports 0 (the fixture is below it)', Length(Plain) = 0, '(got ' + IntToStr(Length(Plain)) + ')');
    end
    else
      pRec.Add(Id + ' OFF by default: a plain lint reports 0', Length(Plain) = 0, '(got ' + IntToStr(Length(Plain)) + ')');
    var OvJson: string:= C.OvCfg;
    if OvJson = '' then
    begin
      OvJson:= '{ "enabled": ["' + Id + '"';
      for var Nr: string in C.Near do
        OvJson:= OvJson + ', "' + Nr + '"';
      OvJson:= OvJson + '] }';
    end;
    var All: TArray<string>:= Findings(pFx, Fil, Self.Cfg(pFx, Id + '.ov.json', OvJson));
    for var L: Integer in Fire do
    begin
      var Others: TList<string>:= TList<string>.Create;
      try
        for var E: string in All do
          if E.EndsWith(':' + IntToStr(L)) then
          begin
            var R: string:= E.Substring(0, E.LastIndexOf(':'));
            if (R <> Id) and not Others.Contains(R) then
              Others.Add(R);
          end;
        Others.Sort;
        var NearHit: string:= '';
        var OthTxt: string:= '';
        for var R: string in Others do
        begin
          OthTxt:= OthTxt + (if OthTxt = '' then '' else ',') + R;
          for var Nr: string in C.Near do
            if SameText(Nr, R) then
              NearHit:= NearHit + (if NearHit = '' then '' else ',') + R;
        end;
        pRec.Add('overlap ' + Id + ' L' + IntToStr(L) + ': near rules silent (others: ' + (if OthTxt <> '' then OthTxt else 'none') + ')', NearHit = '', NearHit);
      finally
        Others.Free;
      end;
    end;
  end;
end;

class procedure TT6Rcg.Catalog(pRec: TC4Rec; pFx: TC4Fx; const pCases: array of TRcgCase; pTitleCase: Boolean);
begin
  var Txt: string:= TT3.Go(pFx, ['rules', '--json']).StdOut;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(Txt.IndexOf('{')));
  try
    for var C: TRcgCase in pCases do
    begin
      var Hit: Integer:= 0;
      var Ok: Boolean:= False;
      var IsOn: Boolean:= C.OnNow and not (MatchText(C.Id, RULES_OFF_SINCE_29) or MatchText(C.Id, RULES_OFF_SINCE_213));  { the runs get those rules by --enable, the catalogue says OFF }
      if J <> nil then
      begin
        var Rs: TJSONValue:= J.FindValue('rules');
        if Rs is TJSONArray then
          for var R: TJSONValue in TJSONArray(Rs) do
            if R.GetValue<string>('id', '') = C.Id then
            begin
              Inc(Hit);
              Ok:= (R.GetValue<string>('category', '') = C.Cat) and (R.GetValue<string>('default_severity', '') = C.Sev) and (R.GetValue<Boolean>('default_enabled', False) = IsOn);
            end;
      end;
      pRec.Add('rules lists ' + C.Id + ' (' + C.Cat + ', ' + C.Sev + ', enabled=' + (if IsOn then (if pTitleCase then 'True' else 'true') else (if pTitleCase then 'False' else 'false')) + ')', (Hit = 1) and Ok);
    end;
  finally
    J.Free;
  end;
end;

end.
