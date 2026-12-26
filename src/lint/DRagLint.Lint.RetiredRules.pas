unit DRagLint.Lint.RetiredRules;

/// <summary>Names rule files that an earlier drag-lint shipped and this one does not, when they are still in the
/// rules folder (a zip unpacked over an older folder keeps them, and the engine loads every rule file there).</summary>
/// <remarks>The list is compiled in: file name plus the SHA-256 of the shipped content with CR bytes removed, so a
/// user's own file of the same name is not named. Nothing is skipped, changed or deleted. The notice goes to stderr
/// only. A rule file that is retired later adds a row here with every content a release shipped (and, for the
/// setup, an [InstallDelete] line).</remarks>

interface

/// <summary>Writes one notice to stderr naming the retired shipped files found directly in pRulesDir.</summary>
/// <param name="pRulesDir">The rules folder being loaded. A missing folder writes nothing.</param>
/// <remarks>At most once per folder per process; safe to call from any thread.</remarks>
procedure NoteRetiredRuleFiles(const pRulesDir: string);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DRagLint.Core.Encoding, { TSourceFile }
  System.SyncObjs,
  System.Generics.Collections;

type
  TRetiredRuleFile = record
    Name: string;
    Sha256: string;
  end;

const
  RETIRED: array[0..13] of TRetiredRuleFile = (
    (Name: 'type-alias-not-distinct.json'; Sha256: 'f572ce913052f93dcc766f73d007962560e351f9d6c1161751a1bb7290726af8'),
    (Name: 'type-alias-not-distinct.scm'; Sha256: 'd6add28e92ad3a3a0009db064e9b2d2869c52ff51439da167d7e31cfbe633e04'),
    (Name: 'type-alias-not-distinct.scm'; Sha256: '71ddcda54c581ef3138102d6f8f36f5609db64fa21d1ad7c2f0c63fa6c4881cb'),
    (Name: 'fresh-instance-as-argument.json'; Sha256: 'c287993edfbb8c063435fd719f6002ef69a1fb6c91d7bca485bf51c707d5bc30'),
    (Name: 'fresh-instance-as-argument.scm'; Sha256: '88225a039e2185564018f73165fc6bccc7d579f72f01712beac5aa3426887697'),
    (Name: 'hardcoded-absolute-path.json'; Sha256: '1d61f777ebe8ba3cc0e63d8a800581cfc7ad424cc9868ba0d9dab8e068f03609'),
    (Name: 'hardcoded-absolute-path.scm'; Sha256: 'fa4dc12592eae12f671f5d865010adf5c24948a8876c736511fc63a628a849f7'),
    (Name: 'length-zero-compare.json'; Sha256: '36f50c8342ab668fc391362c447c2d1dc36a4964d7650be3e73dc1217e3d4326'),
    (Name: 'length-zero-compare.scm'; Sha256: '19a13fb90912ec373bb119244b3c3e1b3c1ffb2d92881a0850b745d4db9bf002'),
    (Name: 'gettickcount-wraparound.json'; Sha256: '1eee1579d9773b5886b0eca533dade81e9ab41dd60a9cef74a0f64dcc7cc5933'),
    (Name: 'gettickcount-wraparound.json'; Sha256: '446b9564544f7d93559e48557f98be8a12b3ec5396ebb5db0eaaa163f1758b2c'),
    (Name: 'gettickcount-wraparound.scm'; Sha256: '86e81e72a53fe721db3a07831d6fe3c088d9dde4370fbbce1be50ba0f599d430'),
    (Name: 'gettickcount-wraparound.scm'; Sha256: 'b3811e1e456b37995e2fb1d1ab2180ca819021f23b2e3863b9aaf34e53515db1'),
    (Name: 'gettickcount-wraparound.scm'; Sha256: 'b33600bc7db17a0b2a58b4e3b1826f0738b5dbe8ca1cf7c051fa716f1047de59'));

var
  GLock: TCriticalSection;
  GNoted: TDictionary<string, Boolean>;

/// <summary>SHA-256 (lower-case hex) of a file's bytes without the CR bytes; '' when it cannot be read.</summary>
function ContentHash(const pFile: string): string;
const
  CR = 13;
var
  Bytes: TBytes;
  OneByte: Byte;
  Kept: Integer;
  Hasher: THashSHA2;
begin
  Result := '';
  try
    Bytes := TSourceFile.ReadAllBytes(pFile);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, Format('drag-lint: note: cannot read rule file %s: %s', [pFile, E.Message]));
      Exit;
    end;
  end;
  Kept := 0;
  for OneByte in Bytes do
    if OneByte <> CR then
    begin
      Bytes[Kept] := OneByte;
      Inc(Kept);
    end;
  Hasher := THashSHA2.Create;
  if Kept > 0 then
    Hasher.Update(Bytes, Kept);
  Result := Hasher.HashAsString;
end;

/// <summary>The names in RETIRED whose file in pRulesDir holds a shipped content, comma separated.</summary>
function FoundIn(const pRulesDir: string): string;
var
  Row: TRetiredRuleFile;
  FileName: string;
  LastName: string;
  Names: TArray<string>;
begin
  Names := [];
  LastName := '';
  for Row in RETIRED do
  begin
    if SameText(Row.Name, LastName) then
      Continue;
    FileName := TPath.Combine(pRulesDir, Row.Name);
    if not TFile.Exists(FileName) then
      Continue;
    if SameText(ContentHash(FileName), Row.Sha256) then
    begin
      LastName := Row.Name;
      Names := Names + [Row.Name];
    end;
  end;
  Result := string.Join(', ', Names);
end;

procedure NoteRetiredRuleFiles(const pRulesDir: string);
var
  Key: string;
  Found: string;
begin
  Key := AnsiLowerCase(pRulesDir);
  GLock.Enter;
  try
    if GNoted.ContainsKey(Key) then
      Exit;
    GNoted.Add(Key, True);
    Found := FoundIn(pRulesDir);
    if Found <> '' then
      Writeln(ErrOutput, Format('drag-lint: note: retired rule file(s) in %s: %s. An older drag-lint shipped them; ' +
        'they are still read and can bring old reports back. Delete them by hand (drag-lint does not).',
        [pRulesDir, Found]));
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock := TCriticalSection.Create;
  GNoted := TDictionary<string, Boolean>.Create;

finalization
  FreeAndNil(GNoted);
  FreeAndNil(GLock);

end.
