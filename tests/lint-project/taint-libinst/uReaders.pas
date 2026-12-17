unit uReaders;

{ Every reader takes its path from a TLibText. The marked sinks are judged by LibraryInstance tests. }

interface

uses
  LibText;

type
  THolder = class
  private
    FText: TLibText;
  public
    procedure Fill;
    procedure Consume;
  end;

procedure ReadUnrelated;
procedure ReadSameRoutine;
procedure ReadPassedOn;
procedure ReadSiblings;

implementation

uses
  System.IOUtils;

var
  GText: TLibText;

function ManifestText: TLibText;
begin
  Result:= TLibText.Create('app.json');
end;

procedure OpenManifest(T: TLibText);
begin
  TFile.ReadAllBytes(T.Value); { UNRELATED }
end;

procedure ReadUnrelated;
begin
  OpenManifest(ManifestText);
end;

procedure ReadSameRoutine;
var
  S: string;
begin
  ReadLn(S);
  GText:= TLibText.Create(S);
  TFile.ReadAllBytes(GText.Value); { SAME }
end;

procedure OpenPassed(T: TLibText);
begin
  TFile.ReadAllBytes(T.Value); { PASSED }
end;

procedure ReadPassedOn;
var
  S: string;
  T: TLibText;
begin
  ReadLn(S);
  T:= TLibText.Create(S);
  OpenPassed(T);
end;

function BuildText: TLibText;
var
  S: string;
begin
  ReadLn(S);
  Result:= TLibText.Create(S);
end;

procedure OpenBuilt(T: TLibText);
begin
  TFile.ReadAllBytes(T.Value); { SIBLING }
end;

procedure ReadSiblings;
begin
  OpenBuilt(BuildText);
end;

procedure THolder.Fill;
var
  S: string;
begin
  ReadLn(S);
  FText:= TLibText.Create(S);
end;

procedure THolder.Consume;
begin
  TFile.ReadAllBytes(FText.Value); { HOLDER }
end;

end.
