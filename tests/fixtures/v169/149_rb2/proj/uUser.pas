unit uUser;

interface

uses
  uVals, LibEnum;

procedure Run;

implementation

procedure Run;
var
  C: TCmd;
  N: Integer;
  K: TAlignK;
begin
  C := cmdLoad; // P1
  C := TCmd.cmdSave; // Q1
  C := uVals.TCmd.cmdLoad; // Q2
  N := uVals.MAX_N; // Q3
  N := TBox.Limit; // Q4
  N := uVals.TBox.Limit; // Q5
  if C = cmdSave then // P2
    N := MAX_N; // P3
  K := akTop; // L1
  K := TAlignK.akTop; // L2
  K := LibEnum.TAlignK.akNone; // L3
  N := LibEnum.LIB_MAX + N; // L4
  N := LIB_MAX + Ord(K); // L5
  N := TBox.Count; // Q6
  N := TRec.R_MAX; // Q7
  N := TBox.Make; // P4
end;

end.
