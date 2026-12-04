program V151WantsTests;
{$APPTYPE CONSOLE}
{ FIX165 item 4: TV151ProjectCtx.Wants honours the config (--disable / --enable) and the run's rule filter (RuleKept, the
  CLI's RuleKeptByRun), not only --rule. Project rules that gate only on Wants used to compute OFF rules.
  Output: PASS/FAIL lines and one SUMMARY line; exit 1 on any FAIL. Build: build\_build_v151_wants_tests_local.bat.
  Define BASE_API to build against an Api without RuleKept (the RED run on the base). }
uses
  System.SysUtils,
  DRagLint.Lint.Config,
  DRagLint.V151.Api;

var
  GPass, GFail: Integer;

procedure Check(const pName: string; pOk: Boolean);
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName);
  end;
end;

function CtxOf(const pCfg: TLintConfig; const pNarrow: string): TV151ProjectCtx;
begin
  Result := TV151ProjectCtx.Make(nil, nil, pCfg, pNarrow, nil, '');
end;

var
  VCfg: TLintConfig;
  VCtx: TV151ProjectCtx;
begin
  VCfg := Default(TLintConfig);
  Check('W1 default config, no --rule: every rule wanted', CtxOf(VCfg, '').Wants('some-rule'));
  Check('W2 --rule narrows: the named rule wanted', CtxOf(VCfg, 'some-rule').Wants('some-rule'));
  Check('W3 --rule narrows: another rule not wanted', not CtxOf(VCfg, 'some-rule').Wants('other-rule'));
  VCfg := Default(TLintConfig);
  VCfg.AddDisabled(['off-rule']);
  VCtx := CtxOf(VCfg, '');
  Check('W4 --disable: the disabled rule is not wanted', not VCtx.Wants('off-rule'));
  Check('W5 positive control: another rule is still wanted', VCtx.Wants('on-rule'));
  VCtx := CtxOf(VCfg, 'off-rule');
  Check('W6 --disable beats --rule narrowing on the same id (the run drops it)', not VCtx.Wants('off-rule'));
{$IFNDEF BASE_API}
  VCfg := Default(TLintConfig);
  VCtx := CtxOf(VCfg, '');
  VCtx.RuleKept := function(const pId: string): Boolean begin Result := pId <> 'default-off-rule'; end;
  Check('W7 probe: a rule OFF by default and not enabled is not wanted', not VCtx.Wants('default-off-rule'));
  Check('W8 positive control: probe keeps the others', VCtx.Wants('on-rule'));
  VCtx.NarrowRule := 'on-rule';
  Check('W9 probe plus --rule: only the named rule', VCtx.Wants('on-rule') and not VCtx.Wants('x-rule'));
{$ENDIF}
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    Halt(1);
end.