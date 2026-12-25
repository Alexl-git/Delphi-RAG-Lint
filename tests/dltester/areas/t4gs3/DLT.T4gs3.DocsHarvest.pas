unit DLT.T4gs3.DocsHarvest;

/// <summary>What the docs guards read from the tree: the live CLI verb list from --help, the
/// IDE plugin's menu / dialog-button captions from its sources, caption keys, and the repo verbs'
/// CommandLineValue / CommandLineFlag flags.</summary>
/// <remarks>Pure functions over text and the plugin sources on disk. Tests: DLT.T220psfhelp.DocsSurfaceHarvestLib, which also compares them with featuregen's own harvest.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.T4gs3.FlagVerbMap;

type
  /// <summary>Ordered name -> source text (the -Sources hashtable of Get-CommandLineFlagVerbs).</summary>
  TT4gSources = TArray<TPair<string, string>>;

  /// <summary>The harvest functions.</summary>
  TT4gDocsHarvest = class  // dl:ok high-response@7990 -- REVIEWED 2026-12-06 DTEST4G: one class per ported .ps1 module: the response set is the module function count
  public
    /// <summary>Get-HelpVerbList: verbs of the `  drag-lint verb` lines.</summary>
    /// <param name="pHelpText">The --help text.</param>
    /// <returns>Sorted unique verbs.</returns>
    class function HelpVerbList(const pHelpText: string): TArray<string>; static;
    /// <summary>Get-MenuSourceText: Editor.pas + AboutForm.pas + ReportText.pas + every Cmd.*.pas (ordinal order).</summary>
    /// <param name="pRepo">Repository root.</param>
    /// <returns>The concatenated text ('' when none exists).</returns>
    class function MenuSourceText(const pRepo: string): string; static;
    /// <summary>Get-DialogButtonVariableNames: variables declared or created as TButton / TBitBtn / TSpeedButton.</summary>
    /// <param name="pSource">Menu source text.</param>
    /// <returns>A new case-insensitive set; the caller frees it.</returns>
    class function DialogButtonVariableNames(const pSource: string): TT4gStrSet; static;
    /// <summary>Get-DialogButtonCaptionRegex.</summary>
    /// <param name="pSource">Menu source text.</param>
    /// <returns>The regex, or '' when no button variable exists.</returns>
    class function DialogButtonCaptionRegex(const pSource: string): string; static;
    /// <summary>Get-LiveDialogButtonCaptions.</summary>
    /// <param name="pRepo">Repository root.</param>
    /// <returns>Sorted unique captions.</returns>
    class function LiveDialogButtonCaptions(const pRepo: string): TArray<string>; static;
    /// <summary>Get-LiveMenuCaptions.</summary>
    /// <param name="pRepo">Repository root.</param>
    /// <param name="pExcludeDialogButtons">Drop dialog-button captions first (the feature registry's view).</param>
    /// <returns>A new case-sensitive set; the caller frees it.</returns>
    class function LiveMenuCaptions(const pRepo: string; pExcludeDialogButtons: Boolean = False): TT4gStrSet; static;  // dl:ok default-parameter@5d06 -- REVIEWED 2026-12-06 DTEST4G: mirrors the optional parameter of the .ps1 function it ports
    /// <summary>Get-CaptionKey: normalised, lower-case caption key.</summary>
    /// <param name="pS">A caption or a doc's menu path segment.</param>
    /// <returns>The key.</returns>
    class function CaptionKey(const pS: string): string; static;
    /// <summary>Test-CaptionKeyMatch: equal, or a prefix either way.</summary>
    /// <param name="pKey">The doc's key.</param>
    /// <param name="pLiveKeys">The live keys.</param>
    /// <returns>True when matched.</returns>
    class function CaptionKeyMatch(const pKey: string; const pLiveKeys: TArray<string>): Boolean; static;
    /// <summary>Get-CommandLineFlagVerbs: repo verb -> flags read via CommandLineValue / CommandLineFlag.</summary>
    /// <param name="pSources">Ordered unit name -> text.</param>
    /// <returns>A new map (verb -> flags); the caller frees it.</returns>
    class function CommandLineFlagVerbs(const pSources: TT4gSources): TT4gSetMap; static;
    /// <summary>Get-UndocumentedRepoVerbFlags.</summary>
    /// <param name="pVerbFlags">Result of CommandLineFlagVerbs.</param>
    /// <param name="pHelpText">The --help text.</param>
    /// <param name="pExempt">Verb -> flags exempted (may be nil).</param>
    /// <returns>'verb flag' strings in verb order.</returns>
    class function UndocumentedRepoVerbFlags(pVerbFlags: TT4gSetMap; const pHelpText: string;
      pExempt: TT4gSetMap): TArray<string>; static;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Defaults,
  System.RegularExpressions;

function ReadRaw(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath);
end;

class function TT4gDocsHarvest.HelpVerbList(const pHelpText: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pHelpText, '(?m)^\s{2}drag-lint\s+([a-z][a-z0-9-]*)') do L.Add(M.Groups[1].Value);
    Result:= TT4gFlagVerbMap.SortUniqueCI(L.ToArray);
  finally
    L.Free;
  end;
end;

class function TT4gDocsHarvest.MenuSourceText(const pRepo: string): string;
begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    for var Rel: string in ['src\delphi-plugin\DragLint.Plugin.Editor.pas', 'src\delphi-plugin\DragLint.Plugin.AboutForm.pas',
      'src\delphi-plugin\DragLint.Plugin.ReportText.pas'] do
    begin
      var P: string:= TPath.Combine(pRepo, Rel);
      if TFile.Exists(P) then SB.Append(ReadRaw(P));
    end;
    var PlugDir: string:= TPath.Combine(pRepo, 'src\delphi-plugin');
    if TDirectory.Exists(PlugDir) then
    begin
      var Names: TArray<string>:= TDirectory.GetFiles(PlugDir, 'DragLint.Plugin.Cmd.*.pas');
      for var I: Integer:= 0 to High(Names) do Names[I]:= ExtractFileName(Names[I]);
      TArray.Sort<string>(Names, TStringComparer.Ordinal);
      for var N: string in Names do
        if N.StartsWith('DragLint.Plugin.Cmd.', True) and N.EndsWith('.pas', True) then SB.Append(ReadRaw(TPath.Combine(PlugDir, N)));
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

class function TT4gDocsHarvest.DialogButtonVariableNames(const pSource: string): TT4gStrSet;
begin
  Result:= TT4gStrSet.Create(True);
  for var M: TMatch in TRegEx.Matches(pSource, '(?i)\b((?:\w+\s*,\s*)*\w+)\s*:\s*T(?:Button|BitBtn|SpeedButton)\b') do
    for var N: string in M.Groups[1].Value.Split([',']) do Result.Add(N.Trim);
  for var M: TMatch in TRegEx.Matches(pSource, '(?i)\b(\w+)\s*:=\s*T(?:Button|BitBtn|SpeedButton)\.Create\b') do
    Result.Add(M.Groups[1].Value);
  // 'var X: TButton:= TButton.Create' also yields the type name itself.
  for var N: string in Result.Sorted do
    if TRegEx.IsMatch(N, '^T(?:Button|BitBtn|SpeedButton)$', [roIgnoreCase]) then Result.Remove(N);
end;

class function TT4gDocsHarvest.DialogButtonCaptionRegex(const pSource: string): string;
begin
  var Names: TT4gStrSet:= DialogButtonVariableNames(pSource);
  try
    if Names.Count = 0 then Exit('');
    var A: TArray<string>:= Names.Sorted;
    for var I: Integer:= 0 to High(A) do A[I]:= TRegEx.Escape(A[I]);
    Result:= '(?i)\b(?:' + string.Join('|', A) + ')\.Caption\s*:=\s*''([^'']+)''';
  finally
    Names.Free;
  end;
end;

class function TT4gDocsHarvest.LiveDialogButtonCaptions(const pRepo: string): TArray<string>;
begin
  var Src: string:= MenuSourceText(pRepo);
  var Rx: string:= DialogButtonCaptionRegex(Src);
  var L: TList<string>:= TList<string>.Create;
  try
    if Rx <> '' then
      for var M: TMatch in TRegEx.Matches(Src, Rx) do L.Add(M.Groups[1].Value.Replace('&&', '&').Trim);
    { 2.7: the shared dialogs name their buttons in the call }
    var Dialogs: string:= TPath.Combine(pRepo, 'src\delphi-plugin\DragLint.Plugin.Dialogs.pas');
    if TFile.Exists(Dialogs) then
      for var M: TMatch in TRegEx.Matches(ReadRaw(Dialogs), 'AddBottomButton\(\s*\w+\s*,\s*''([^'']+)''') do L.Add(M.Groups[1].Value.Replace('&&', '&').Trim);
    Result:= TT4gFlagVerbMap.SortUniqueCI(L.ToArray);
  finally
    L.Free;
  end;
end;

class function TT4gDocsHarvest.LiveMenuCaptions(const pRepo: string; pExcludeDialogButtons: Boolean): TT4gStrSet;  // dl:ok boolean-flag-parameter@5e52 -- REVIEWED 2026-12-06 DTEST4G: mirrors the .ps1 switch parameter it ports (-IgnoreCase / -ExcludeDialogButtons)
const
  CAPTION_RXS: array[0..6] of string = (
    'AddWrappedItem\(\s*\w+\s*,\s*''([^'']+)''',
    'AddSectionHeader\(\s*\w+\s*,\s*''([^'']+)''',
    'Add(?:Proc)?Button\(\s*''([^'']+)''',
    '\.Caption\s*:=\s*''([^'']+)''',
    '\bCaption:\s*''([^'']+)''',
    '\brtk\w+\s*:\s*Result\s*:=\s*''([^'']+)''',
    '\bRegisterRow\(\s*''[^'']*''\s*,\s*''([^'']+)''\s*,\s*True\b');
begin
  var Src: string:= MenuSourceText(pRepo);
  if pExcludeDialogButtons then
  begin
    var Rx: string:= DialogButtonCaptionRegex(Src);
    if Rx <> '' then Src:= TRegEx.Replace(Src, Rx, '');
  end;
  Result:= TT4gStrSet.Create;
  for var Rx: string in CAPTION_RXS do
    for var M: TMatch in TRegEx.Matches(Src, Rx) do
      Result.Add(M.Groups[1].Value.Replace('&&', '&').Trim);
end;

class function TT4gDocsHarvest.CaptionKey(const pS: string): string;
begin
  var S: string:= pS.Replace('&&', '&');
  S:= TRegEx.Replace(S, '\.\.\.', ' ', [roIgnoreCase]);
  S:= TRegEx.Replace(S, '[`*"]', ' ', [roIgnoreCase]);
  S:= TRegEx.Replace(S, '\s+', ' ', [roIgnoreCase]);
  Result:= S.Trim.Trim(['.', ',', ';', ':', ')', '(']).ToLowerInvariant;
end;

class function TT4gDocsHarvest.CaptionKeyMatch(const pKey: string; const pLiveKeys: TArray<string>): Boolean;
begin
  if pKey = '' then Exit(False);
  for var LK: string in pLiveKeys do
    if SameText(LK, pKey) or LK.StartsWith(pKey) or pKey.StartsWith(LK) then Exit(True);
  Result:= False;
end;

class function TT4gDocsHarvest.CommandLineFlagVerbs(const pSources: TT4gSources): TT4gSetMap;
const
  SKIP: array[0..3] of string = ('CommandLineValue', 'CommandLineFlag', 'DispatchRepo', 'RunRepoVerb');
begin
  Result:= TT4gSetMap.Create;
  var Consts: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var Body: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var Units: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var Keys: TList<string>:= TList<string>.Create;
  var Direct: TT4gSetMap:= TT4gSetMap.Create;
  var Clo: TT4gSetMap:= TT4gSetMap.Create;
  try
    for var Src: TPair<string, string> in pSources do
      for var M: TMatch in TRegEx.Matches(Src.Value, '(?m)^\s*(\w+)\s*=\s*''(--[a-z][a-z0-9-]*)''') do
        Consts.AddOrSetValue(M.Groups[1].Value, M.Groups[2].Value);
    for var Src: TPair<string, string> in pSources do
    begin
      var Ms: TMatchCollection:= TRegEx.Matches(Src.Value, '(?m)^(?:function|procedure)\s+(\w+)');
      for var I: Integer:= 0 to Ms.Count - 1 do
      begin
        var UpTo: Integer:= Length(Src.Value) + 1;
        if I + 1 < Ms.Count then UpTo:= Ms[I + 1].Index;
        var Key: string:= Src.Key + '|' + Ms[I].Groups[1].Value;
        var B: string:= Copy(Src.Value, Ms[I].Index, UpTo - Ms[I].Index);
        var Old: string;
        if Body.TryGetValue(Key, Old) then Body[Key]:= Old + #10 + B
        else
        begin
          Body.Add(Key, B);
          Keys.Add(Key);
        end;
        Units.AddOrSetValue(Key, Src.Key);
      end;
    end;
    var ClvRx: TRegEx:= TRegEx.Create('CommandLine(?:Value|Flag)\(\s*(?:''(--[a-z][a-z0-9-]*)''|(\w+))');
    for var Key: string in Keys do
    begin
      var S: TT4gStrSet:= Direct.Ensure(Key);
      for var M: TMatch in ClvRx.Matches(Body[Key]) do
      begin
        var C: string;
        if M.Groups[1].Success and (M.Groups[1].Length > 0) then S.Add(M.Groups[1].Value)
        else if (M.Groups.Count > 2) and Consts.TryGetValue(M.Groups[2].Value, C) then S.Add(C);
      end;
    end;
    // Name-call regex per routine name, built once.
    var CallRx: TDictionary<string, TRegEx>:= TDictionary<string, TRegEx>.Create;
    try
      for var Other: string in Keys do
      begin
        var OName: string:= Other.Substring(Other.IndexOf('|') + 1);
        if not CallRx.ContainsKey(OName) then
          CallRx.Add(OName, TRegEx.Create('(?<![\w.])' + TRegEx.Escape(OName) + '\s*\(', [roIgnoreCase]));
      end;
      for var Key: string in Keys do
      begin
        var Seen: TT4gStrSet:= TT4gStrSet.Create(True);
        var Q: TQueue<string>:= TQueue<string>.Create;
        try
          var Flags: TT4gStrSet:= Clo.Ensure(Key);
          Q.Enqueue(Key);
          Seen.Add(Key);
          while Q.Count > 0 do
          begin
            var N: string:= Q.Dequeue;
            Flags.AddAll(Direct[N]);
            for var Other: string in Keys do
            begin
              var OName: string:= Other.Substring(Other.IndexOf('|') + 1);
              if TT4gFlagVerbMap.HasCI(SKIP, OName) or Seen.Contains(Other) then Continue;
              if not SameText(Units[Other], Units[Key]) then Continue;
              if CallRx[OName].IsMatch(Body[N]) then
              begin
                Seen.Add(Other);
                Q.Enqueue(Other);
              end;
            end;
          end;
        finally
          Q.Free;
          Seen.Free;
        end;
      end;
    finally
      CallRx.Free;
    end;
    var ExitRx: TRegEx:= TRegEx.Create('Exit\(', [roIgnoreCase]);
    var LitAny: TRegEx:= TRegEx.Create('''[a-z][a-z0-9-]*''', [roIgnoreCase]);
    var PSubRx: TRegEx:= TRegEx.Create('pSub', [roIgnoreCase]);
    var CalledRx: TRegEx:= TRegEx.Create('\b(\w+)\(');
    var LitRx: TRegEx:= TRegEx.Create('''([a-z][a-z0-9]*(?:-[a-z0-9]+)*)''');
    for var DSrc: TPair<string, string> in pSources do
    begin
      var Lines: TArray<string>:= TT4gFlagVerbMap.SplitLines(DSrc.Value);
      for var I: Integer:= 0 to High(Lines) do
      begin
        if not ExitRx.IsMatch(Lines[I]) then Continue;
        var Win: string:= Lines[I];
        if (not LitAny.IsMatch(Win)) and (I > 0) then Win:= Lines[I - 1];
        if not PSubRx.IsMatch(Win) then Continue;
        var Called: TList<string>:= TList<string>.Create;
        try
          for var M: TMatch in CalledRx.Matches(Lines[I]) do Called.Add(M.Groups[1].Value);
          for var LM: TMatch in LitRx.Matches(Win) do
            for var Key: string in Keys do
            begin
              var RName: string:= Key.Substring(Key.IndexOf('|') + 1);
              if TT4gFlagVerbMap.HasCI(Called.ToArray, RName) and not TT4gFlagVerbMap.HasCI(SKIP, RName)
                and SameText(Units[Key], DSrc.Key) then
                Result.Ensure(LM.Groups[1].Value).AddAll(Clo[Key]);
            end;
        finally
          Called.Free;
        end;
      end;
    end;
    // verbs with an empty flag set are not returned
    for var V: string in Result.SortedKeys do
      if Result[V].Count = 0 then Result.Remove(V);
  finally
    Clo.Free;
    Direct.Free;
    Keys.Free;
    Units.Free;
    Body.Free;
    Consts.Free;
  end;
end;

class function TT4gDocsHarvest.UndocumentedRepoVerbFlags(pVerbFlags: TT4gSetMap; const pHelpText: string;
  pExempt: TT4gSetMap): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var V: string in pVerbFlags.SortedKeys do
    begin
      var M: TMatch:= TRegEx.Match(pHelpText, '(?ms)^\s{2}drag-lint\s+repo\s+' + TRegEx.Escape(V) + '\b.*?(?=^\s{2}drag-lint\s|\z)');
      var Skip: TT4gStrSet:= nil;
      if pExempt <> nil then pExempt.TryGetValue(V, Skip);
      for var Fl: string in pVerbFlags[V].Sorted do
      begin
        if (Skip <> nil) and TT4gFlagVerbMap.HasCI(Skip.Sorted, Fl) then Continue;
        if (not M.Success) or not TRegEx.IsMatch(M.Value, TRegEx.Escape(Fl) + '(?![A-Za-z0-9-])', [roIgnoreCase]) then
          L.Add(V + ' ' + Fl);
      end;
    end;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

end.
