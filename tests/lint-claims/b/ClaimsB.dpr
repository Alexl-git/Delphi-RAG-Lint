program ClaimsB;

{ no console program: one may declare its routines itself (dpr-declares-routine, 2.11) }

uses
  System.SysUtils,
  uClaimMore in 'uClaimMore.pas',
  uClaimBlocks in 'uClaimBlocks.pas',
  uClaimClasses in 'uClaimClasses.pas',
  uClaimValues in 'uClaimValues.pas',
  uClaimObjects in 'uClaimObjects.pas',
  uClaimNames in 'uClaimNames.pas',
  uClaimRoutines in 'uClaimRoutines.pas',
  uClaimStyle in 'uClaimStyle.pas',
  uClaimPolicy in 'uClaimPolicy.pas',
  uClaimMarkers in 'uClaimMarkers.pas',
  uClaimWarnOff in 'uClaimWarnOff.pas',
  uClaimWarnSym in 'uClaimWarnSym.pas',
  uClaimWarnBack in 'uClaimWarnBack.pas',
  uClaimEmpty in 'uClaimEmpty.pas',
  uClaimEmptyUses in 'uClaimEmptyUses.pas',
  uClaimEmptyNote in 'uClaimEmptyNote.pas',
  uClaimOldInit in 'uClaimOldInit.pas',
  uClaimOldInitLong in 'uClaimOldInitLong.pas',
  uClaimNewInit in 'uClaimNewInit.pas',
  uClaimSize in 'uClaimSize.pas',
  uClaimLines in 'uClaimLines.pas',
  uClaimUses in 'uClaimUses.pas',
  uClaimTwin in 'uClaimTwin.pas',
  uClaimLayerUi in 'uClaimLayerUi.pas',
  uClaimLayerLogic in 'uClaimLayerLogic.pas',
  uClaimLayerData in 'uClaimLayerData.pas',
  uClaimFormBare in 'uClaimFormBare.pas' {ClaimFormBare},
  uClaimFormOk in 'uClaimFormOk.pas' {ClaimFormOk},
  uClaimFrameBare in 'uClaimFrameBare.pas' {ClaimFrameBare: TFrame},
  uClaimFmxBare in 'uClaimFmxBare.pas' {ClaimFmxBare},
  uClaimFmxOk in 'uClaimFmxOk.pas' {ClaimFmxOk};

procedure RunAll; //~T:program-routine
begin
  Writeln('claims');
end;

function Answer: Integer; //~V:program-routine
begin
  Result:= 42;
end;

begin //~N:program-routine
  RunAll;
  Writeln(Answer);
end.
