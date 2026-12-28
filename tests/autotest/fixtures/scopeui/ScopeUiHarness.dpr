program ScopeUiHarness;
{ Lane BK-SCOPEUI (1.52) headless checks for the Lint Options frame: B36 (an unsaved rule
  toggle survives a search refill) and B44 (rule_overrides captions and the Overrides
  button). Built by run_v152_BK-SCOPEUI.ps1 against a private->public copy of
  DragLint.Plugin.LintOptionsFrame and a stub ToolsAPI. Args: <rules-sample.json>.
  Exit 0 = all pass, 1 = any failure. }
{$APPTYPE CONSOLE}
uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.IOUtils,
  Vcl.Forms, Vcl.Controls,
  DRagLint.Lint.Config,
  DragLint.Plugin.PlugUiCore,
  DragLint.Plugin.LintOptionsFrame;

var
  Failed: Integer = 0;
  F     : TLintOptionsFrame;
  Json  : string;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  if AOk then Writeln('  [PASS] ', AName)
  else
  begin
    Writeln('  [FAIL] ', AName, ' ', ADetail);
    Inc(Failed);
  end;
end;

procedure PumpFor(AMs: Cardinal);
var
  T0: UInt64;
begin
  T0:= GetTickCount64;
  while GetTickCount64 - T0 < AMs do
  begin
    Application.ProcessMessages;
    Sleep(5);
  end;
end;

procedure TestToggleSurvivesRefill;
const
  RULE = 'char-count-as-bytes';
begin
  Writeln('== unsaved rule toggle survives a search (B36) ==');
  F.ShowCatalog(0, Json);
  PumpFor(100);
  var At: Integer:= F.FModel.IndexOf(RULE);
  Check('rule is in the list', At >= 0);
  if At < 0 then Exit;
  var Was: Boolean:= F.FModel.Checked[At];
  F.FEdtSearch.Text:= RULE;
  F.FList.Pick(At);
  F.FList.Perform(WM_KEYDOWN, VK_SPACE, 0);
  Check('Space switches it', F.FModel.Checked[At] <> Was);
  Check('toggle marks the frame dirty', F.Dirty);

  F.FEdtSearch.Text:= 'address-of-local';
  F.FList.Pick(At);
  Check('the toggled rule is filtered out', F.FList.Picked.Rule <> At);
  Check('the search keeps the unsaved marker', F.Dirty);
  F.FEdtSearch.Text:= '';
  Check('its unsaved toggle was kept', F.FModel.Checked[At] <> Was);
  Check('still dirty after the second search', F.Dirty);
  F.FEdtSearch.Text:= 'char-count';
  Check('visible through a narrowing search too', F.FModel.Checked[At] <> Was);
  F.FEdtSearch.Text:= '';
end;
procedure TestOverrideCaptions;
var
  R: TRuleOverride;
begin
  Writeln('== rule_overrides captions (B44) ==');
  R:= Default(TRuleOverride);
  R.RuleId:= 'magic-number'; R.HasEnabled:= True; R.Enabled:= False; R.Reason:= 'legacy'; R.Date:= '2026-11-18';
  Check('project disable names rule, scope, reason and date',
    RuleOverrideCaption(R) = 'magic-number - off for the project (legacy, 2026-11-18)', RuleOverrideCaption(R));
  R:= Default(TRuleOverride);
  R.RuleId:= 'deep-nesting'; R.ExcludeUnits:= ['uOld', 'uOlder'];
  Check('unit exclusion lists the units', RuleOverrideCaption(R) = 'deep-nesting - off in unit uOld, uOlder', RuleOverrideCaption(R));
  Check('button caption without overrides', OverridesButtonCaption(0) = 'Overrides...');
  Check('button caption with overrides', OverridesButtonCaption(3) = 'Overrides (3)...');
  Check('frame has the Overrides button', F.FBtnOverrides <> nil);
  if F.FBtnOverrides <> nil then Check('button starts at zero overrides', F.FBtnOverrides.Caption = 'Overrides...');
end;

begin
  Application.Initialize;
  Json:= TFile.ReadAllText(ParamStr(1));
  F:= TLintOptionsFrame.Create(nil);
  try
    F.Width:= 1000;
    F.Height:= 800;
    F.Show;
    Application.ProcessMessages;
    TestToggleSurvivesRefill;
    TestOverrideCaptions;
  finally
    F.FModel.DropEdits;
    F.Free;
  end;
  if Failed > 0 then
  begin
    Writeln('FAILED: ', Failed);
    Halt(1);
  end;
  Writeln('ALL PASS');
end.