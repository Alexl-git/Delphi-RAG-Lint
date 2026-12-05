unit DefaultEncodingIoExplicit;

interface

implementation

uses System.Classes, System.SysUtils, System.IOUtils;

function DetectFileEncoding(const AFile: string): TEncoding;
begin
  Result := nil;
end;

function ReadAllText(const AFile: string): string;
begin
  Result := AFile;
end;

procedure TFileDefaultsToUtf8(const P: string);
var
  S: string;
  A: TArray<string>;
begin
  S := TFile.ReadAllText(P);
  A := TFile.ReadAllLines(P);
  TFile.WriteAllText(P, S);
  TFile.AppendAllText(P, S);
  S := System.IOUtils.TFile.ReadAllText(P);
end;

procedure EncodingAsCallOrVariable(L: TStrings; Enc: TEncoding; const P: string);
begin
  L.LoadFromFile(P, DetectFileEncoding(P));
  L.SaveToFile(P, Enc);
end;

procedure LocalHelperNamedLikeRtl(const P: string);
var
  S: string;
begin
  S := ReadAllText(P);
end;

procedure StreamCreateArgs(const P: string; Enc: TEncoding);
var
  R: TStreamReader;
  W: TStreamWriter;
begin
  R := TStreamReader.Create(P, Enc);
  W := TStreamWriter.Create(P, False, Enc);
  R.Free;
  W.Free;
end;

procedure TypeNameReceiver(const P: string);
var
  Cfg: TObject;
begin
  Cfg := TConfigIO.LoadFromFile(P);
end;

procedure StillDefault(L: TStrings; const P: string);
var
  R: TStreamReader;
  W: TStreamWriter;
begin
  L.LoadFromFile(P);
  R := TStreamReader.Create(P, True);
  W := TStreamWriter.Create(P, False);
  R.Free;
  W.Free;
end;

end.