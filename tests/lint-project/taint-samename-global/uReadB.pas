unit uReadB;

{ Reads uGlobB.GShared -- not the holder FillShared wrote. Both units declare GShared; neither is this file. }

interface

procedure ReadSharedB;

implementation

uses
  System.IOUtils, LibText, uGlobB;

procedure ReadSharedB;
begin
  TFile.ReadAllBytes(GShared.Value); { OTHERUNIT }
end;

end.