unit uClosure;

{ stat-gated-destructive: a check and a deletion in one anonymous method are no decision; a check that decides about an anonymous method is one. }

interface

procedure Collect(const pOld, pNew: string); // HIT unused-public-symbol
procedure Decide(const pName: string; const pRest: string); // HIT unused-public-symbol

implementation

uses
  System.SysUtils, System.IOUtils, System.Classes, System.Generics.Collections;

var
  GSteps: TList<TProc>;

procedure Collect(const pOld, pNew: string);
begin
  GSteps.Add(
    procedure
    begin
      if TFile.Exists(pNew) then Writeln('there');
      TFile.Delete(pOld);
    end);
  var Step: TProc:=
    procedure
    begin
      if not DirectoryExists(pNew) then Writeln('none');
      DeleteFile(pOld);
    end;
  Step();
end;

procedure Decide(const pName: string; const pRest: string);
var
  Text: TextFile;
begin
  if not FileExists(pName) then TThread.Synchronize(nil, procedure begin Rewrite(Text); end); // HIT stat-gated-destructive
  GSteps.Add(
    procedure
    begin
      if not FileExists(pName) then DeleteFile(pRest); // HIT stat-gated-destructive
    end);
end;

end.