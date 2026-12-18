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

  TCache = class
  public
    FText: TLibText;
    procedure Fill;
  end;

  TUser = class
  private
    FCache: TCache;
  public
    procedure Use;
  end;

  TBoxA = class
  private
    FText: TLibText;
  public
    procedure Fill;
  end;

  TBoxB = class
  private
    FText: TLibText;
  public
    procedure Show;
  end;

procedure ReadUnrelated;
procedure ReadSameRoutine;
procedure ReadPassedOn;
procedure ReadSiblings;
procedure FillCache;
procedure ReadCache;
procedure FillOther;
procedure ReadOther;

implementation

uses
  System.IOUtils;

var
  GText: TLibText;
  GCache: TLibText;
  GOther: TLibText;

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

{ A library object held in a unit variable is the SAME object for every routine: FillCache and ReadCache share no
  caller, yet ReadCache reads what FillCache stored. }
procedure FillCache;
var
  S: string;
begin
  ReadLn(S);
  GCache:= TLibText.Create(S);
end;

procedure ReadCache;
begin
  TFile.ReadAllBytes(GCache.Value); { GLOBAL }
end;

{ Negative control: a held object no writer of the password touches. }
procedure FillOther;
begin
  GOther:= TLibText.Create('other.json');
end;

procedure ReadOther;
begin
  TFile.ReadAllBytes(GOther.Value); { OTHERGLOBAL }
end;

{ A library object held in a field of a project class, read through another project object's field. }
procedure TCache.Fill;
var
  S: string;
begin
  ReadLn(S);
  FText:= TLibText.Create(S);
end;

procedure TUser.Use;
begin
  TFile.ReadAllBytes(FCache.FText.Value); { FIELDCHAIN }
end;

{ Negative control: TBoxA and TBoxB are unrelated classes whose fields share a NAME only; the password stored in a
  TBoxA never reaches what a TBoxB holds. }
procedure TBoxA.Fill;
var
  S: string;
begin
  ReadLn(S);
  FText:= TLibText.Create(S);
end;

procedure TBoxB.Show;
begin
  TFile.ReadAllBytes(FText.Value); { SAMENAME }
end;

end.
