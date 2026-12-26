unit OptionsPagesCases;

{ OPTSAVE27 (2.7): the settings pages of the plugin, above all the Lint rules page (DragLint.Plugin.LintOptionsFrame), without an IDE and without a window.
  The area v270optsave builds this unit against a copy of the pages whose private part is public. A run of the engine for the catalog is cancelled at
  once. With RED defined it compiles against the units before the fix. One line "[PASS] id" or "[FAIL] id detail" per check. }

interface

/// <summary>Runs every case.</summary>
/// <param name="pCatalog">rules-sample.json.</param>
/// <param name="pWork">An empty work folder.</param>
/// <returns>How many checks failed.</returns>
function RunCases(const pCatalog, pWork: string): Integer;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.JSON,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Samples.Spin,
  DragLint.Plugin.HostContext,
  DRagLint.Lint.Config,
  DragLint.Plugin.AiDescribeModel,
  DragLint.Plugin.OptionsFrames,
  DragLint.Plugin.LintOptionsFrame;

const
  CONFIG_NAME = 'drag-lint-lint.json';
  USER_RULES  = '{"disabled":["address-of-local-returned"],"severity":{"dll-export-unsafe":"error"},' +
    '"profiles":{"strict":{"disabled":["char-count-as-bytes"]}}}';
  OTHER_RULES = '{"disabled":["control-flow-in-finally"]}';

type
  TFakeHost = class(TInterfacedObject, IDLHostContext)
  public
    function ActiveProjectDir: string;
    function ShowRuleCatalog: Boolean;
  end;

  { The page, with its messages kept instead of shown. }
  TQuietPage = class(TLintOptionsFrame)
  protected
    procedure TellUser(const pText: string); {$IFNDEF RED} override; {$ENDIF}
    function AskUser(const pText: string): Boolean; {$IFNDEF RED} override; {$ENDIF}
  end;

  { The Linter page of Tools > Options, with its messages kept and its question answered by CloseAnswer. }
  TQuietLinter = class(TDLLinterOptionsFrame)
  protected
    procedure TellUser(const pText: string); {$IFNDEF RED} override; {$ENDIF}
    function AskUser(const pText: string): Boolean; {$IFNDEF RED} override; {$ENDIF}
  end;

var
  Told       : string;
  CloseAnswer: Boolean;
  ProjDir: string;
  Work   : string;
  Catalog: string;
  Failed : Integer = 0;
  Raised : string;

function TFakeHost.ActiveProjectDir: string;
begin
  Result:= ProjDir;
end;

function TFakeHost.ShowRuleCatalog: Boolean;
begin
  Result:= False;
end;

procedure TQuietPage.TellUser(const pText: string);
begin
  Told:= pText;
end;

function TQuietPage.AskUser(const pText: string): Boolean;
begin
  Told:= pText;
  Result:= CloseAnswer;
end;

procedure TQuietLinter.TellUser(const pText: string);
begin
  Told:= pText;
end;

function TQuietLinter.AskUser(const pText: string): Boolean;
begin
  Told:= pText;
  Result:= CloseAnswer;
end;

procedure Say(const pLine: string);
begin
  Writeln(pLine);  // dl:ok writeln-in-gui-app@1d44 -- REVIEWED 2026-12-25 INT27: only OptionsPagesHarness.dpr uses this unit, and that is a console program
end;

procedure Check(const pId: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then Say('[PASS] ' + pId)
  else
  begin
    Say('[FAIL] ' + pId + ' ' + pDetail.Replace(#13, ' ').Replace(#10, ' '));
    Inc(Failed);
  end;
end;

{ What the message loop does with an exception of an event handler: note it and go on. }
procedure Click(const pAction: TProc);
begin
  Raised:= '';
  Told:= '';
  try
    pAction();
  except  // dl:ok try-except-swallowed@84b2 -- REVIEWED 2026-12-25 INT27: the text goes to Raised, the cases judge it
    on E: Exception do Raised:= E.ClassName + ': ' + E.Message;
  end;
end;

{ A project folder with the given settings text ('' = no file); returns the path of the settings file. }
function NewProject(const pName, pText: string): string;
begin
  var Dir: string:= TPath.Combine(Work, pName);
  TDirectory.CreateDirectory(Dir);
  Result:= TPath.Combine(Dir, CONFIG_NAME);
  if pText <> '' then TFile.WriteAllText(Result, pText, TEncoding.ASCII);
end;

function Hold(const pPath: string): TFileStream;
begin
  Result:= TFileStream.Create(pPath, fmOpenReadWrite or fmShareExclusive);
end;

{ What opening the tab does: the config is read, then the catalog arrives. }
procedure OpenPage(F: TLintOptionsFrame);
begin
  Click(procedure begin F.ReloadCatalogAndConfig; end);
  if Raised <> '' then Exit; { the catalog run was never started }
  F.FRun.Cancel;
  Click(procedure begin F.ShowCatalog(0, Catalog); end);
end;

procedure HeldWhileOpening;
begin
  var Cfg: string:= NewProject('held_open', USER_RULES);
  ProjDir:= ExtractFileDir(Cfg);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    var Lock: TFileStream:= Hold(Cfg);
    try OpenPage(F); finally Lock.Free; end;
    Say('  open raised: ' + Raised + '; FHasData=' + BoolToStr(F.FHasData, True));
    Click(procedure begin F.Save; end);
    Check('held_open_then_save_keeps_the_rules', TFile.ReadAllText(Cfg) = USER_RULES, TFile.ReadAllText(Cfg));
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

procedure HeldWhenTheCatalogArrives;
begin
  var Cfg: string:= NewProject('held_catalog', USER_RULES);
  ProjDir:= ExtractFileDir(Cfg);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    F.ReloadCatalogAndConfig;
    F.FRun.Cancel;
    var Lock: TFileStream:= Hold(Cfg);
    try Click(procedure begin F.ShowCatalog(0, Catalog); end); finally Lock.Free; end;
    Say('  catalog raised: ' + Raised + '; FHasData=' + BoolToStr(F.FHasData, True));
    Click(procedure begin F.Save; end);
    Check('held_at_catalog_then_save_keeps_the_rules', TFile.ReadAllText(Cfg) = USER_RULES, TFile.ReadAllText(Cfg));
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

procedure HeldWhileAProfileIsPicked;
begin
  var Cfg: string:= NewProject('held_profile', USER_RULES);
  ProjDir:= ExtractFileDir(Cfg);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    OpenPage(F);
    F.FCboProfile.ItemIndex:= F.FCboProfile.Items.IndexOf('strict');
    var Lock: TFileStream:= Hold(Cfg);
    try Click(procedure begin F.ProfileSelected(F.FCboProfile); end); finally Lock.Free; end;
    Say('  profile raised: ' + Raised);
    Click(procedure begin F.Save; end);
    var Now: TLintConfig:= TLintConfig.Load(Cfg, 'strict');
    var Base: TLintConfig:= TLintConfig.Load(Cfg, '');
    Check('held_profile_then_save_keeps_the_profile', not Now.IsEnabled('char-count-as-bytes') and Base.IsEnabled('char-count-as-bytes'),
      TFile.ReadAllText(Cfg));
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

procedure ProjectOpenedAfterThePage;
begin
  var Cfg: string:= NewProject('late_project', USER_RULES);
  ProjDir:= '';
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    OpenPage(F);
    ProjDir:= ExtractFileDir(Cfg);
    Click(procedure begin F.Save; end);
    Check('project_opened_after_the_page_keeps_its_rules', not TLintConfig.Load(Cfg, '').IsEnabled('address-of-local-returned'),
      TFile.ReadAllText(Cfg));
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

{ W4-1 (2.9): the panel was not checked again after a rule was switched on }
procedure ASaveIsTold;
begin
  ProjDir:= ExtractFileDir(NewProject('told', USER_RULES));
  var Told: Integer:= 0;
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    F.OnSaved:= procedure begin Inc(Told); end;
    OpenPage(F);
    Click(procedure begin F.Save; end);
    Check('a_save_is_told_once', Told = 1, Told.ToString);
    ProjDir:= '';
    Click(procedure begin F.Save; end);
    Check('a_refused_save_is_not_told', Told = 1, Told.ToString);
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

procedure AnotherProjectActivated;
begin
  var First: string:= NewProject('first', USER_RULES);
  var Second: string:= NewProject('second', OTHER_RULES);
  ProjDir:= ExtractFileDir(First);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    OpenPage(F);
    ProjDir:= ExtractFileDir(Second);
    Click(procedure begin F.Save; end);
    var Cfg: TLintConfig:= TLintConfig.Load(Second, '');
    Check('another_active_project_keeps_its_rules',
      not Cfg.IsEnabled('control-flow-in-finally') and Cfg.IsEnabled('address-of-local-returned'), TFile.ReadAllText(Second));
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

procedure ChangedOnDiskMeanwhile;
begin
  var Cfg: string:= NewProject('changed', USER_RULES);
  ProjDir:= ExtractFileDir(Cfg);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    OpenPage(F);
    TFile.WriteAllText(Cfg, USER_RULES.Replace('"address-of-local-returned"', '"address-of-local-returned","control-flow-in-finally"'),
      TEncoding.ASCII);
    Click(procedure begin F.Save; end);
    Check('a_change_on_disk_meanwhile_is_kept', not TLintConfig.Load(Cfg, '').IsEnabled('control-flow-in-finally'),
      TFile.ReadAllText(Cfg));
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

procedure DamagedText;
const
  BROKEN = '{"disabled":["address-of-local-returned"],,"profiles":{"strict":{}}}';
begin
  var Cfg: string:= NewProject('damaged', BROKEN);
  ProjDir:= ExtractFileDir(Cfg);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    OpenPage(F);
    Click(procedure begin F.Save; end);
    Check('a_file_with_a_typing_error_is_not_replaced', TFile.ReadAllText(Cfg) = BROKEN, TFile.ReadAllText(Cfg));
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

{ Positive control: with a readable file the page does save. }
procedure PlainSave;
begin
  var Cfg: string:= NewProject('plain', USER_RULES);
  ProjDir:= ExtractFileDir(Cfg);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    OpenPage(F);
    F.FPending.AddOrSetValue('dfm-circular-datasource', False);
    F.FSearch:= 'address'; { the changed rule is not on screen; its toggle is pending }
    F.RenderCatalog(F.FCatalogJSON);
    F.FDirty:= True;
    Click(procedure begin F.Save; end);
    var Now: TLintConfig:= TLintConfig.Load(Cfg, '');
    Check('control_a_plain_save_writes', not Now.IsEnabled('dfm-circular-datasource') and not Now.IsEnabled('address-of-local-returned'),
      Raised + ' ' + TFile.ReadAllText(Cfg));
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

const
  EDITED_RULE = 'dfm-circular-datasource';

{ An edit of the user that is not saved yet. }
procedure Edit(F: TLintOptionsFrame);
begin
  F.FPending.AddOrSetValue(EDITED_RULE, False);
  F.RenderCatalog(F.FCatalogJSON);
  F.FDirty:= True;
end;

{ The same values were changed by another program: Save asks, and No leaves the file alone. }
procedure CheckAsked(const pId: string; F: TLintOptionsFrame; const pPath, pBefore, pWord: string);
begin
  Edit(F);
  CloseAnswer:= False;
  Click(procedure begin F.Save; end);
  Check(pId + ': file untouched', TFile.ReadAllText(pPath) = pBefore, TFile.ReadAllText(pPath));
  Check(pId + ': asks', Told.Contains(pWord) and Told.Contains('all the same?'), Raised + ' ' + Told);
  Check(pId + ': the edit stays', F.FDirty and F.FPending.ContainsKey(EDITED_RULE));
end;

{ Save must leave the file alone, say so, and keep the edit on the page. }
procedure CheckRefused(const pId: string; F: TLintOptionsFrame; const pPath, pBefore, pWord: string);
begin
  Edit(F);
  Click(procedure begin F.Save; end);
  Check(pId + ': file untouched', TFile.ReadAllText(pPath) = pBefore, TFile.ReadAllText(pPath));
  Check(pId + ': says so', Told.StartsWith('Nothing was saved.') and Told.Contains(pWord) and Told.Contains('Reload'), Raised + ' ' + Told);
  Check(pId + ': the edit stays', F.FDirty and F.FPending.ContainsKey(EDITED_RULE));
end;

{ One page on one project; pBody gets the page, the settings file. }
procedure WithPage(const pName, pText: string; const pBody: TProc<TLintOptionsFrame, string>);
begin
  var Cfg: string:= NewProject(pName, pText);
  ProjDir:= ExtractFileDir(Cfg);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    pBody(F, Cfg);
  finally
    F.FDirty:= False;
    F.Free;
  end;
end;

function Off(const pPath, pRule: string; const pProfile: string = ''): Boolean;
begin
  Result:= not TLintConfig.Load(pPath, pProfile).IsEnabled(pRule);
end;

procedure RefusedSaves;
begin
  WithPage('r_late', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      ProjDir:= '';
      OpenPage(F);
      ProjDir:= ExtractFileDir(Cfg);
      CheckRefused('project opened after the page', F, Cfg, USER_RULES, Cfg);
    end);
  WithPage('r_first', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      var Other: string:= NewProject('r_second', OTHER_RULES);
      ProjDir:= ExtractFileDir(Other);
      CheckRefused('another project activated', F, Other, OTHER_RULES, Cfg);
      Check('another project activated: the first file untouched', TFile.ReadAllText(Cfg) = USER_RULES);
      ProjDir:= '';
      CheckRefused('project closed', F, Cfg, USER_RULES, 'no project is open');
    end);
  WithPage('r_changed', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      TFile.WriteAllText(Cfg, OTHER_RULES, TEncoding.ASCII);
      CheckAsked('changed on disk', F, Cfg, OTHER_RULES, 'changed');
      TFile.Delete(Cfg);  // dl:ok stat-gated-destructive@28c2 -- REVIEWED 2026-12-25 INT27: the delete is a statement of its own, the later TFile.Exists only judges the result of Save
      Edit(F);
      Click(procedure begin F.Save; end);
      Check('deleted on disk: not written', not TFile.Exists(Cfg) and Told.Contains('deleted'), Told);
    end);
  WithPage('r_created', '', procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      TFile.WriteAllText(Cfg, USER_RULES, TEncoding.ASCII);
      CheckAsked('created on disk', F, Cfg, USER_RULES, 'created');
    end);
  WithPage('r_damaged', '{"disabled":["address-of-local-returned"],'#10'  ,"profiles":{"strict":{}}}', procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      var Before: string:= TFile.ReadAllText(Cfg);
      OpenPage(F);
      CheckRefused('typing error', F, Cfg, Before, 'line 2');
    end);
  WithPage('r_heldsave', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Edit(F);
      var Lock: TFileStream:= Hold(Cfg);
      try Click(procedure begin F.Save; end); finally Lock.Free; end;
      Check('held while saving: says so', Told.Contains('could not be read') and (TFile.ReadAllText(Cfg) = USER_RULES), Raised + Told);
      Click(procedure begin F.Save; end);
      Check('held while saving: the next save writes', Off(Cfg, EDITED_RULE) and Off(Cfg, 'address-of-local-returned'), Told);
    end);
  WithPage('r_reload_a', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      var Other: string:= NewProject('r_reload_b', OTHER_RULES);
      ProjDir:= ExtractFileDir(Other);
      F.ReloadCatalogAndConfig;
      F.FRun.Cancel;
      CheckRefused('Reload pressed, the list not there yet', F, Other, OTHER_RULES, Cfg);
    end);
  WithPage('r_catalog', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Click(procedure begin F.ShowCatalog(1, ''); end);
      Click(procedure begin F.Save; end);
      Check('the list failed to load: file untouched', TFile.ReadAllText(Cfg) = USER_RULES, TFile.ReadAllText(Cfg));
    end);
end;

procedure ProfilePickedWhileHeld;
begin
  WithPage('p_held', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Edit(F);
      F.FCboProfile.ItemIndex:= F.FCboProfile.Items.IndexOf('strict');
      var Lock: TFileStream:= Hold(Cfg);
      try Click(procedure begin F.ProfileSelected(F.FCboProfile); end); finally Lock.Free; end;
      Check('profile picked while held: back on the old profile', (F.FCboProfile.Text = '(base)') and (F.FProfile = ''), F.FCboProfile.Text);
      Check('profile picked while held: says so', Told.Contains('strict') and Told.Contains(Cfg), Raised + Told);
      Check('profile picked while held: the edit stays', F.FDirty and F.FPending.ContainsKey(EDITED_RULE));
      Click(procedure begin F.Save; end);
      Check('profile picked while held: Save writes the shown profile', Off(Cfg, EDITED_RULE) and Off(Cfg, 'char-count-as-bytes', 'strict'), Told);
      F.FCboProfile.ItemIndex:= F.FCboProfile.Items.IndexOf('strict');
      Click(procedure begin F.ProfileSelected(F.FCboProfile); end);
      Check('a profile of a free file is shown', (F.FProfile = 'strict') and not F.FCfg.IsEnabled('char-count-as-bytes'), Told);
    end);
end;

procedure GoodSaves;
begin
  WithPage('g_first', '', procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Edit(F);
      Click(procedure begin F.Save; end);
      Check('first save without a file writes', TFile.Exists(Cfg) and Off(Cfg, EDITED_RULE) and not F.FDirty, Raised + Told);
    end);
  WithPage('g_two', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Edit(F);
      Click(procedure begin F.Save; end);
      F.RenderCatalog(F.FCatalogJSON);
      F.FPending.AddOrSetValue('control-flow-in-finally', False);
      F.RenderCatalog(F.FCatalogJSON);
      Click(procedure begin F.Save; end);
      Check('two saves in a row write both', Off(Cfg, EDITED_RULE) and Off(Cfg, 'control-flow-in-finally') and (Told = ''), Raised + Told);
    end);
  WithPage('g_reload', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      TFile.WriteAllText(Cfg, OTHER_RULES, TEncoding.ASCII);
      OpenPage(F);
      Edit(F);
      F.RenderCatalog(F.FCatalogJSON);
      Click(procedure begin F.Save; end);
      Check('save after Reload writes', Off(Cfg, EDITED_RULE) and Off(Cfg, 'control-flow-in-finally') and not Off(Cfg, 'address-of-local-returned'), Raised + Told);
    end);
  WithPage('g_profile', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Edit(F);
      F.RenderCatalog(F.FCatalogJSON);
      F.FCboProfile.Text:= 'mine';
      Click(procedure begin F.Save; end);
      Check('save under a new profile name writes it', Off(Cfg, EDITED_RULE, 'mine') and not Off(Cfg, EDITED_RULE) and Off(Cfg, 'char-count-as-bytes', 'strict'), Raised + Told);
    end);
  WithPage('g_filter', '{"autofix_off":["not-comparison-precedence"]}', procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      F.FSearch:= 'dfm-circular';
      F.RenderCatalog(F.FCatalogJSON);
      Click(procedure begin F.Save; end);
      Check('save with a search filter keeps the switched-off fixes', TLintConfig.Load(Cfg, '').IsAutoFixOff('not-comparison-precedence'), TFile.ReadAllText(Cfg));
    end);
end;

{ ---- members of the file that the page does not show ---- }

const
  FULL = '{"note":"mine","exclude_paths":["old"],"repair_order":{"weights":{"age":2}},"autofix":["x"],"ifdef_allow":["A"],' +
    '"naming":{"param_prefix":"p","presets":[{"name":"Mine","values":{}}],"note":"n","type_prefix":{"class":"T","record":"R"}},' +
    '"severity":{"dll-export-unsafe":"error","later":{"level":3}},"thresholds":{"method-too-long":60,"later":"many"}}';

function WithProfile: string;
begin
  Result:= '{"exclude_paths":["base"],"profiles":{"strict":{"disabled":["char-count-as-bytes"],"exclude_paths":["gen"],' +
    '"params":{"index-possibly-out-of-range":{"exception_class":"ERangeError"},"other-rule":{"x":"1"}},"own_note":"n"}}}';
end;

{ Every member of a JSON text as 'path=value' (the value of a leaf), for a comparison that knows nothing of the page. }
procedure Members(const pValue: TJSONValue; const pPath: string; pInto: TStrings);
begin
  if pValue is TJSONObject then
  begin
    for var Pair: TJSONPair in TJSONObject(pValue) do Members(Pair.JsonValue, pPath + '.' + Pair.JsonString.Value, pInto);
    Exit;
  end;
  pInto.Add(pPath + '=' + pValue.ToJSON);
end;

{ The members of pBefore that are not in pAfter with the same value. }
function Missing(const pBefore, pAfter: string): string;
begin
  var Old: TStringList:= TStringList.Create;
  var Now: TStringList:= TStringList.Create;
  var A: TJSONValue:= TJSONObject.ParseJSONValue(pBefore);
  var B: TJSONValue:= TJSONObject.ParseJSONValue(pAfter);
  try
    Members(A, '', Old);
    Members(B, '', Now);
    Result:= '';
    for var Line: string in Old do
      if Now.IndexOf(Line) < 0 then Result:= Result + Line + '|';
  finally
    A.Free;
    B.Free;
    Old.Free;
    Now.Free;
  end;
end;

{ LOCK28 (2.8): the writer keeps every member it does not write. }
procedure UnshownMembers;
begin
  WithPage('m_base', FULL, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Edit(F);
      Click(procedure begin F.Save; end);
      Check('members not shown: saved without a question', Off(Cfg, EDITED_RULE) and (Told = ''), Raised + Told);
      Check('members not shown: only the retired autofix is gone', Missing(FULL, TFile.ReadAllText(Cfg)) = '.autofix=["x"]|',
        Missing(FULL, TFile.ReadAllText(Cfg)));
    end);
  WithPage('m_profile', WithProfile, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      F.FCboProfile.ItemIndex:= F.FCboProfile.Items.IndexOf('strict');
      Click(procedure begin F.ProfileSelected(F.FCboProfile); end);
      Edit(F);
      Click(procedure begin F.Save; end);
      Check('members not shown, in a profile: saved without a question', Off(Cfg, EDITED_RULE, 'strict') and (Told = ''), Raised + Told);
      Check('members not shown, in a profile: Save keeps the rule that was off', Off(Cfg, EDITED_RULE, 'strict') and Off(Cfg, 'char-count-as-bytes', 'strict'),
        TFile.ReadAllText(Cfg));
      { "disabled" differs because the edit adds a rule to it; the check above proves that it lost none }
      Check('members not shown, in a profile: all are kept', Missing(WithProfile, TFile.ReadAllText(Cfg)) = '.profiles.strict.disabled=["char-count-as-bytes"]|',
        Missing(WithProfile, TFile.ReadAllText(Cfg)));
    end);
end;

{ LOCK28: the state "could not be read": strip, fields off, Try again; and what happens to a change of another program. }
procedure UnreadStates;
begin
  WithPage('u_held', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      var Lock: TFileStream:= Hold(Cfg);
      try
        OpenPage(F);
        Check('held: the strip names file and program', F.FUnread.Why.Contains(Cfg) and F.FUnread.Why.Contains('process ' + GetCurrentProcessId.ToString), F.FUnread.Why);
        Check('held: nothing can be edited or saved', not F.FScroll.Enabled and not F.FBtnSave.Enabled and not F.FCboProfile.Enabled);
        Click(procedure begin F.Save; end);
        Check('held: Save says why', Told.Contains(Cfg) and Told.StartsWith('Nothing was saved.'), Raised + Told);
        Click(procedure begin F.TryAgainClick(nil); end);
        Check('held: Try again keeps the strip while it is held', (F.FUnread.Why <> '') and (Raised = ''), Raised);
      finally
        Lock.Free;
      end;
      Click(procedure begin F.TryAgainClick(nil); end);
      F.FRun.Cancel;
      Click(procedure begin F.ShowCatalog(0, Catalog); end);
      Check('free again: Try again shows the rules', (F.FUnread.Why = '') and F.FScroll.Enabled and F.FBtnSave.Enabled and F.FHasData and
        not F.FCfg.IsEnabled('address-of-local-returned'), F.FUnread.Why);
    end);
  WithPage('u_damaged', '{"disabled":["address-of-local-returned"],'#10'  ,"profiles":{}}', procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Check('typing error: the strip names the line', F.FUnread.Why.Contains('line 2') and not F.FScroll.Enabled, F.FUnread.Why);
    end);
  WithPage('u_elsewhere', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Edit(F);
      TFile.WriteAllText(Cfg, USER_RULES.Substring(0, USER_RULES.Length - 1) + ',"repair_order":{"weights":{"age":2}}}', TEncoding.ASCII);
      Click(procedure begin F.Save; end);
      Check('changed elsewhere in the file: saved without a question, the change is kept', Off(Cfg, EDITED_RULE) and (Told = '') and
        TFile.ReadAllText(Cfg).Contains('repair_order'), Raised + Told);
    end);
  WithPage('u_yes', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      Edit(F);
      TFile.WriteAllText(Cfg, OTHER_RULES, TEncoding.ASCII);
      CloseAnswer:= True;
      Click(procedure begin F.Save; end);
      CloseAnswer:= False;
      Check('the same values changed: Yes saves those of the page', Off(Cfg, EDITED_RULE) and not Off(Cfg, 'control-flow-in-finally'), Raised + Told);
    end);
  WithPage('u_typed', USER_RULES, procedure(F: TLintOptionsFrame; Cfg: string)
    begin
      OpenPage(F);
      F.FCboProfile.Text:= 'strict';
      Click(procedure begin F.Save; end);
      Check('name of another profile typed: asks, No keeps the file', Told.Contains('strict') and (TFile.ReadAllText(Cfg) = USER_RULES), Raised + Told);
      CloseAnswer:= True;
      Click(procedure begin F.Save; end);
      CloseAnswer:= False;
      Check('name of another profile typed: Yes replaces it', not Off(Cfg, 'char-count-as-bytes', 'strict') and (F.FProfile = 'strict'), Raised + Told);
      Told:= '';
      Click(procedure begin F.Save; end);
      Check('the shown profile is saved without a question', Told = '', Told);
    end);
end;
{ ---- Tools > Options > Linter: docs.max_return_cases of the project's .drag-lint.json ---- }

function SpinOf(pRoot: TWinControl): TSpinEdit;
begin
  Result:= nil;
  for var I: Integer:= 0 to pRoot.ControlCount - 1 do
  begin
    if pRoot.Controls[I] is TSpinEdit then Exit(TSpinEdit(pRoot.Controls[I]));
    if pRoot.Controls[I] is TWinControl then Result:= SpinOf(TWinControl(pRoot.Controls[I]));
    if Result <> nil then Exit;
  end;
end;

{ Load, then pWhile (between open and close), then the value pValue typed, then OK. }
procedure LinterPage(const pName, pText: string; pHeld: Boolean; pValue: Integer; const pWhile: TProc<string>;
  const pAfter: TProc<string, Boolean>);
begin
  var Dir: string:= IncludeTrailingPathDelimiter(TPath.Combine(Work, pName));
  TDirectory.CreateDirectory(Dir);
  var Path: string:= Dir + '.drag-lint.json';
  if pText <> '' then TFile.WriteAllText(Path, pText, TEncoding.ASCII);
  ProjDir:= Dir;
  var Host: TForm:= TForm.CreateNew(nil);
  try
    var Page: TQuietLinter:= TQuietLinter.Create(Host);  // dl:ok maybe-object-leak@5cf8 -- REVIEWED 2026-12-25 INT27: Host owns the page and is freed in the finally
    Page.Parent:= Host;
    var Lock: TFileStream:= if pHeld then Hold(Path) else nil;
    try
      Page.Load;
    finally
      Lock.Free;
    end;
    if Assigned(pWhile) then pWhile(Path);
    if pValue >= 0 then SpinOf(Page).Value:= pValue;
    Told:= '';
    var Closes: Boolean:= {$IFDEF RED} True {$ELSE} Page.MayClose {$ENDIF};
    if Closes then Click(procedure begin Page.WriteFilePart; end);
    pAfter(Path, Closes);
  finally
    Host.Free;
  end;
end;

procedure LinterPages;
const
  SEVEN = '{"docs": {"max_return_cases": 7}, "settings": {"studio": "37.0"}}';
  DAMAGED = '{"docs": {"max_return_cases": 7},, "settings": {}}';
begin
  LinterPage('l_plain', SEVEN, False, 9, nil, procedure(Path: string; Closes: Boolean)
    begin
      Check('Linter page: a changed number is written', Closes and TFile.ReadAllText(Path).Contains('9') and TFile.ReadAllText(Path).Contains('37.0'), Told);
    end);
  LinterPage('l_new', '', False, 9, nil, procedure(Path: string; Closes: Boolean)
    begin
      Check('Linter page: the first save creates the file', Closes and TFile.Exists(Path), Told);
    end);
  LinterPage('l_same', SEVEN, False, -1, nil, procedure(Path: string; Closes: Boolean)
    begin
      Check('Linter page: OK without a change writes nothing', Closes and (TFile.ReadAllText(Path) = SEVEN) and (Told = ''), TFile.ReadAllText(Path));
    end);
  LinterPage('l_held', SEVEN, True, -1, nil, procedure(Path: string; Closes: Boolean)
    begin
      Check('Linter page: held when opened, OK keeps the number', Closes and (Told = '') and (TFile.ReadAllText(Path) = SEVEN), TFile.ReadAllText(Path));
    end);
  LinterPage('l_damaged', DAMAGED, False, 9, nil, procedure(Path: string; Closes: Boolean)
    begin
      Check('Linter page: a damaged file is not replaced', TFile.ReadAllText(Path) = DAMAGED, TFile.ReadAllText(Path));
    end);
  CloseAnswer:= False;
  LinterPage('l_changed', SEVEN, False, 9, procedure(Path: string) begin TFile.WriteAllText(Path, SEVEN.Replace('7}', '8}'), TEncoding.ASCII); end,
    procedure(Path: string; Closes: Boolean)
    begin
      Check('Linter page: changed on disk, OK does not close silently', not Closes and Told.Contains('changed') and
        TFile.ReadAllText(Path).Contains('8}'), Told + TFile.ReadAllText(Path));
    end);
  CloseAnswer:= True;
  LinterPage('l_elsewhere', SEVEN, False, 9, procedure(Path: string) begin TFile.WriteAllText(Path, SEVEN.Replace('37.0', '38.0'), TEncoding.ASCII); end,
    procedure(Path: string; Closes: Boolean)
    begin
      Check('Linter page: changed elsewhere in the file, both changes are in it', Closes and (Told = '') and TFile.ReadAllText(Path).Contains('38.0') and
        TFile.ReadAllText(Path).Contains('9'), Told + TFile.ReadAllText(Path));
    end);
  LinterPage('l_changed2', SEVEN, False, 9, procedure(Path: string) begin TFile.WriteAllText(Path, SEVEN.Replace('7}', '8}'), TEncoding.ASCII); end,
    procedure(Path: string; Closes: Boolean)
    begin
      Check('Linter page: the same number changed, Yes saves the one of the page', Closes and TFile.ReadAllText(Path).Contains('9'), TFile.ReadAllText(Path));
    end);
end;

{ ---- the AI description page's half without an IDE ---- }

procedure AiSettings;
begin
  {$IFNDEF RED}
  var A: TAiPageSettings:= DefaultAiPageSettings;
  var B: TAiPageSettings:= A;
  Check('AI page: equal settings are equal', SameAiPageSettings(A, B));
  B.TimeoutSec:= B.TimeoutSec + 1;
  Check('AI page: one changed field is seen', not SameAiPageSettings(A, B));
  {$ENDIF}
end;

function RunCases(const pCatalog, pWork: string): Integer;
begin
  Catalog:= TFile.ReadAllText(pCatalog);
  Work:= pWork;
  DLSetHostContext(TFakeHost.Create);
  try
    PlainSave;
    HeldWhileOpening;
    HeldWhenTheCatalogArrives;
    HeldWhileAProfileIsPicked;
    ProjectOpenedAfterThePage;
    ASaveIsTold;
    AnotherProjectActivated;
    ChangedOnDiskMeanwhile;
    DamagedText;
    RefusedSaves;
    ProfilePickedWhileHeld;
    GoodSaves;
    UnshownMembers;
    UnreadStates;
    LinterPages;
    AiSettings;
  except
    on E: Exception do Check('harness_ran_to_its_end', False, E.ClassName + ': ' + E.Message);
  end;
  Result:= Failed;
end;

end.
