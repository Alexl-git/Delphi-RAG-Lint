unit uReadA;

{ Positive control: reads uGlobA.GShared, the holder FillShared wrote. }

interface

procedure ReadSharedA;

implementation

uses
  System.IOUtils, LibText, uGlobA;

procedure ReadSharedA;
begin
  TFile.ReadAllBytes(GShared.Value); { SAMEUNIT }
end;

end.