unit DeepLib;

{ Fixture of tests\autotest\run_v166_SBOM_VEX.ps1: the "vulnerable" library. Every Vuln* routine is referenced
  by name in the closure; the call graph decides whether project code reaches it.
  NOT reachable (not_affected/code_not_reachable): VulnDead (only DeadHelper calls it, nothing calls DeadHelper),
  VulnDeep (Dead2 -> Dead1 -> VulnDeep), VulnCyc (CycA <-> CycB, nothing outside the cycle calls either).
  REACHABLE (in_triage): VulnLive (AppMain -> LiveEntry -> Mid -> VulnLive), VulnPub (a published caller),
  VulnVirt (a virtual caller), VulnInit (called by the initialization section), VulnPtr (named in a unit-level
  const table), VulnExp (named in an exports clause). }

interface

type
  TVulnProc = procedure;

  TWidget = class
  public
    procedure Draw; virtual;
  published
    procedure OnClick(Sender: TObject);
  end;

procedure LiveEntry;
procedure DeadHelper;
procedure Dead2;
procedure CycA;

implementation

procedure VulnDead;
begin
end;

procedure VulnDeep;
begin
end;

procedure VulnCyc;
begin
end;

procedure VulnLive;
begin
end;

procedure VulnPub;
begin
end;

procedure VulnVirt;
begin
end;

procedure VulnInit;
begin
end;

procedure VulnPtr;
begin
end;

procedure VulnExp;
begin
end;

const
  HANDLERS: array[0..0] of TVulnProc = (VulnPtr);

exports
  VulnExp;

procedure Mid;
begin
  VulnLive;
end;

procedure LiveEntry;
begin
  Mid;
end;

procedure DeadHelper;
begin
  VulnDead;
end;

procedure Dead1;
begin
  VulnDeep;
end;

procedure Dead2;
begin
  Dead1;
end;

procedure CycB;
begin
  CycA;
end;

procedure CycA;
begin
  VulnCyc;
  CycB;
end;

procedure TWidget.Draw;
begin
  VulnVirt;
end;

procedure TWidget.OnClick(Sender: TObject);
begin
  VulnPub;
end;

initialization
  VulnInit;

end.