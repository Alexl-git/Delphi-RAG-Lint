program LegacyPageHarness;
{ LEGACY300: the Lint rules page (IDE options and DL Console settings), without a window. Args: <rules-sample.json> <empty work folder>.
  The area builds it against a copy of the page whose private part is public. One line "[PASS] id" or "[FAIL] id detail" per check. }
{$APPTYPE CONSOLE}
uses
  System.SysUtils,
  System.IOUtils,
  Vcl.Forms,
  DragLint.Plugin.HostContext,
  DragLint.Plugin.ExeResolver,
  DRagLint.Lint.Config,
  DragLint.Plugin.LintOptionsFrame;

type
  TFakeHost = class(TInterfacedObject, IDLHostContext)
  public
    function ActiveProjectDir: string;
    function ShowRuleCatalog: Boolean;
  end;

  TQuietPage = class(TLintOptionsFrame)
  protected
    procedure TellUser(const pText: string); override;
    function AskUser(const pText: string): Boolean; override;
  end;

var
  ProjDir: string;
  Failed : Integer = 0;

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
  Writeln('  told: ' + pText);
end;

function TQuietPage.AskUser(const pText: string): Boolean;
begin
  Writeln('  asked: ' + pText);
  Result:= True;
end;

procedure Check(const pId: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then Writeln('[PASS] ' + pId)
  else
  begin
    Writeln('[FAIL] ' + pId + ' ' + pDetail.Replace(#13, ' ').Replace(#10, ' '));
    Inc(Failed);
  end;
end;

procedure Pick(F: TLintOptionsFrame; const pName: string);
begin
  F.FCboProfile.ItemIndex:= F.FCboProfile.Items.IndexOf(pName);
  F.ProfileSelected(F.FCboProfile);
end;

begin
  Application.Initialize;
  ProjDir:= ParamStr(2);
  var Cfg: string:= TPath.Combine(ProjDir, 'drag-lint-lint.json');
  TFile.WriteAllText(Cfg, '{"disabled":["address-of-local-returned"]}', TEncoding.ASCII);
  DLSetHostContext(TFakeHost.Create);
  var F: TLintOptionsFrame:= TQuietPage.Create(nil);
  try
    F.ReloadCatalogAndConfig;
    F.FRun.Cancel;
    F.ShowCatalog(0, TFile.ReadAllText(ParamStr(1)));
    if F.FCboProfile.Items.IndexOf('legacy') < 0 then
      Check('the built-in profile is offered', False, 'engine ' + EngineExeOrEmpty + '; ' + F.FCboProfile.Items.Text)
    else
    begin
      Check('the built-in profile is offered', True);
      Check('base: Use is ticked, no profile is named', F.FChkUse.Checked);
      Pick(F, 'legacy');
      Check('legacy: its rules are shown off', not F.FCfg.IsEnabled('trailing-whitespace') and F.FCfg.IsEnabled('with-statement'));
      Check('legacy: Use is not ticked yet', not F.FChkUse.Checked);
      Check('looking at it wrote nothing', not TFile.ReadAllText(Cfg).Contains('legacy'), TFile.ReadAllText(Cfg));
      F.FChkUse.Checked:= True;
      Check('Use writes the name at once', TLintConfig.Load(Cfg, '').ActiveProfile = 'legacy', TFile.ReadAllText(Cfg));
      Check('and no copy of the profile', not TFile.ReadAllText(Cfg).Contains('trailing-whitespace'), TFile.ReadAllText(Cfg));
      Check('the project''s own rules stay', not TLintConfig.Load(Cfg, '').IsEnabled('address-of-local-returned'));
      Pick(F, '(base)');
      Check('base: Use is not ticked while legacy is used', not F.FChkUse.Checked);
      F.FChkUse.Checked:= True;
      Check('Use at (base) removes the name', TLintConfig.Load(Cfg, '').ActiveProfile = '', TFile.ReadAllText(Cfg));
      F.Save;
      Check('a save after that is not refused', TLintConfig.Load(Cfg, '').ActiveProfile = '');
      Check('the texts of the row do not overlap', (F.FCboProfile.Left + F.FCboProfile.Width <= F.FChkUse.Left)
        and (F.FChkUse.Left + F.FChkUse.Width <= F.FBtnReload.Left) and (F.FLblCounts.Width > 0));
    end;
  finally
    F.FModel.DropEdits;
    F.Free;
  end;
  Writeln('FAILED: ', Failed);
  if Failed > 0 then Halt(1);
end.