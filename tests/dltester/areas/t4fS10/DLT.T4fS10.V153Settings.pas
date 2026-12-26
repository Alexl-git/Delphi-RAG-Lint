unit DLT.T4fS10.V153Settings;

/// <summary>Twin of run_v153_SETTINGS.ps1 (1.53.0 SETTINGS-CORE): `drag-lint settings list|get|set|unset` over &lt;anchor&gt;\_D-RAG\drag-lint-project.json (+ .local.json). Spec criteria S1-S14 (defaults, set creates the file, local wins, round trip keeps unknown keys / order / ASCII CRLF, unknown key, bad values, malformed target file, --local on a project-only key, not-settable keys, idempotent set, unset removes the empty parent, anchors via --db and --in, no anchor, the ignore note once) plus the usage errors.</summary>
/// <remarks>Twin of run_v153_SETTINGS.ps1. 33 checks, 1:1 with the runner. Fixture (scratch): P\App.dproj (dummy), P\_D-RAG\, P\src\u.pas; Q\ has no _D-RAG. Every engine call is a spawned process with merged output (the runner's 2&gt;&amp;1, without its 'no drag-lint.json found' warning lines) and cwd Q unless named. Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_SETTINGS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V153SettingsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S10SettingsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdS1a = 'S1 get lint.profile default is empty, exit 0';
  IdS1b = 'S1 get backupDir (1.54) default is empty, exit 0';
  IdS1c = 'S1 get taint.envSource default true';
  IdS2a = 'S2 set exit 0';
  IdS2b = 'S2 project file created with lint.profile';
  IdS3a = 'S3 get returns the local value';
  IdS3b = 'S3 list --json source local';
  IdS4a = 'S4 set exit 0';
  IdS4b = 'S4 the three keys survive in order';
  IdS4c = 'S4 file is 7-bit ASCII with CRLF';
  IdS4d = 'S4 slash is not escaped';
  IdS4e = 'S4 list --json unknown[0] is zzUnknown';
  IdS5a = 'S5 set and unset unknown key -> 2';
  IdS5b = 'S5 files byte-identical';
  IdS6a = 'S6 bool maybe / non-ASCII / empty ownRoots -> 2';
  IdS6b = 'S6 nothing written';
  IdS7a = 'S7 list/get/set/unset on a non-object file -> 2';
  IdS7b = 'S7 output names the file';
  IdS7c = 'S7 local file bytes unchanged';
  IdS8 = 'S8 set ownRoots --local -> 2';
  IdS9a = 'S9 set/unset popupForms -> 2';
  IdS9b = 'S9 get popupForms prints the stored JSON';
  IdS9c = 'S9 file unchanged';
  IdS10a = 'S10 second identical set -> 1';
  IdS10b = 'S10 mtime unchanged';
  IdS11a = 'S11 unset exit 0 and .lint gone';
  IdS11b = 'S11 unset of an absent key -> 1';
  IdS12a = 'S12 --db anchor';
  IdS12b = 'S12 --in anchor';
  IdS13 = 'S13 no anchor -> 2 "no project"';
  IdS14a = 'S14 first local set prints the ignore note';
  IdS14b = 'S14 second local set does not';
  IdUsage = 'usage: settings / settings bogus -> 2';
  WarnPat = '^drag-lint: warning: no drag-lint\.json found';
  MtimeGapMs = 1100;

type
  /// <summary>One engine call: merged output and exit code.</summary>
  TRes = record
    Code: Integer;
    Out: string;
  end;

var
  GEng: string;
  GFx: TC4Fx;
  GCwdQ: string;
  GProj: string;
  GLocal: string;
  GDproj: string;
  GUnit: string;
  GQUnit: string;

function Run(const pArgs: array of string; const pCwd: string = ''): TRes;
begin
  var R: TDLProcResult:= TDLProcess.Run(GEng, pArgs, if pCwd = '' then GCwdQ else pCwd);
  var Kept: TList<string>:= TList<string>.Create;
  try
    for var L: string in R.Both.Replace(#13#10, #10).TrimRight([#10]).Split([#10]) do
      if not TRegEx.IsMatch(L, WarnPat) then Kept.Add(L);
    Result.Out:= string.Join(#10, Kept.ToArray);
  finally
    Kept.Free;
  end;
  Result.Code:= R.ExitCode;
end;

function WithPj(const pArgs: array of string): TArray<string>;
begin
  SetLength(Result, Length(pArgs) + 2);
  for var I: Integer:= 0 to High(pArgs) do Result[I]:= pArgs[I];
  Result[Length(pArgs)]:= '--project';
  Result[Length(pArgs) + 1]:= GDproj;
end;

procedure ResetFiles;
begin
  if TFile.Exists(GProj) then TFile.Delete(GProj);  // dl:ok stat-gated-destructive@f01d -- REVIEWED 2026-12-09 DTEST4F: fixture file in the twin's own scratch folder, as the runner's Reset-Files
  if TFile.Exists(GLocal) then TFile.Delete(GLocal);  // dl:ok stat-gated-destructive@7fdf -- REVIEWED 2026-12-09 DTEST4F: fixture file in the twin's own scratch folder, as the runner's Reset-Files
end;

function BytesOf(const pFile: string): TBytes;
begin
  Result:= nil;
  if TFile.Exists(pFile) then Result:= TFile.ReadAllBytes(pFile);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function IsAsciiCrlf(const pPath: string): Boolean;
begin
  var B: TBytes:= TFile.ReadAllBytes(pPath);
  for var I: Integer:= 0 to High(B) do
  begin
    if B[I] > 127 then Exit(False);  // dl:ok large-magic-number@b8e3, magic-literal@b8e3 -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
    if (B[I] = 10) and ((I = 0) or (B[I - 1] <> 13)) then Exit(False);  // dl:ok magic-literal@87d6 -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
  end;
  Result:= True;
end;

{ The parsed JSON of a file (nil when absent); the caller frees it. }
function JsonOf(const pFile: string): TJSONValue;
begin
  if not TFile.Exists(pFile) then Exit(nil);
  Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pFile));
end;

{ A nested string value 'a.b' of a JSON object ('' when absent). }
function Nested(pV: TJSONValue; const pKey1, pKey2: string): string;
begin
  Result:= '';
  if pV is TJSONObject then
  begin
    var A: TJSONValue:= TJSONObject(pV).GetValue(pKey1);
    if A is TJSONObject then
    begin
      var B: TJSONValue:= TJSONObject(A).GetValue(pKey2);
      if B <> nil then Result:= B.Value;
    end;
  end;
end;

function HasKey(pV: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pV is TJSONObject) and (TJSONObject(pV).GetValue(pKey) <> nil);
end;

{ The element of the array pKey of a parsed `settings list --json` whose 'key' is pWhat ('' fields when absent). }
function ListRowSource(const pOut, pKey: string): string;
begin
  Result:= '';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pOut);
  try
    if V is TJSONObject then
    begin
      var A: TJSONValue:= TJSONObject(V).GetValue('settings');
      if A is TJSONArray then
        for var E: TJSONValue in TJSONArray(A) do
          if (E is TJSONObject) and (TJSONObject(E).GetValue('key') <> nil) and (TJSONObject(E).GetValue('key').Value = pKey) then
          begin
            if TJSONObject(E).GetValue('source') <> nil then Result:= TJSONObject(E).GetValue('source').Value;
            Exit;
          end;
    end;
  finally
    V.Free;
  end;
end;

function FirstUnknownKey(const pOut: string): string;
begin
  Result:= '';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pOut);
  try
    if V is TJSONObject then
    begin
      var A: TJSONValue:= TJSONObject(V).GetValue('unknown');
      if (A is TJSONArray) and (TJSONArray(A).Count > 0) and (TJSONArray(A).Items[0] is TJSONObject) then
      begin
        var K: TJSONValue:= TJSONObject(TJSONArray(A).Items[0]).GetValue('key');
        if K <> nil then Result:= K.Value;
      end;
    end;
  finally
    V.Free;
  end;
end;

procedure TDLT4fS10V153SettingsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GFx:= TC4Fx.Create('t4fS10-settings');
  try
    GEng:= TT3.Exe;
    TDirectory.CreateDirectory(GFx.P('P\_D-RAG'));
    TDirectory.CreateDirectory(GFx.P('P\src'));
    TDirectory.CreateDirectory(GFx.P('Q'));
    GCwdQ:= GFx.P('Q');
    GDproj:= GFx.P('P\App.dproj');
    GUnit:= GFx.P('P\src\u.pas');
    GQUnit:= GFx.P('Q\a.pas');
    GProj:= GFx.P('P\_D-RAG\drag-lint-project.json');
    GLocal:= GFx.P('P\_D-RAG\drag-lint-project.local.json');
    GFx.Put('P\App.dproj', '<Project/>'#10);
    GFx.Put('P\src\u.pas', 'unit u;'#10'interface'#10'implementation'#10'end.'#10);
    GFx.Put('Q\a.pas', 'unit a;'#10'interface'#10'implementation'#10'end.'#10);

    // S1 defaults
    ResetFiles;
    var R: TRes:= Run(WithPj(['settings', 'get', 'lint.profile']));
    FRec.Add(IdS1a, (R.Code = 0) and (R.Out.Trim = ''), 'code=' + IntToStr(R.Code) + ' out=[' + R.Out + ']');
    R:= Run(WithPj(['settings', 'get', 'taint.envSource']));
    var Rb: TRes:= Run(WithPj(['settings', 'get', 'backupDir']));
    FRec.Add(IdS1b, (Rb.Code = 0) and (Rb.Out.Trim = ''), 'code=' + IntToStr(Rb.Code) + ' out=[' + Rb.Out + ']');
    FRec.Add(IdS1c, (R.Code = 0) and (R.Out.Trim = 'true'), 'code=' + IntToStr(R.Code) + ' out=[' + R.Out + ']');

    // S2 set creates the file
    R:= Run(WithPj(['settings', 'set', 'lint.profile', 'strict']));
    FRec.Add(IdS2a, R.Code = 0, 'code=' + IntToStr(R.Code) + ' out=[' + R.Out + ']');
    var J: TJSONValue:= JsonOf(GProj);
    try
      FRec.Add(IdS2b, TFile.Exists(GProj) and (Nested(J, 'lint', 'profile') = 'strict'));
    finally
      J.Free;
    end;

    // S3 local wins
    Run(WithPj(['settings', 'set', 'lint.profile', 'fast', '--local']));
    var G: TRes:= Run(WithPj(['settings', 'get', 'lint.profile']));
    FRec.Add(IdS3a, (G.Code = 0) and (G.Out.Trim = 'fast'), 'out=[' + G.Out + ']');
    var L: TRes:= Run(WithPj(['settings', 'list', '--json']));
    FRec.Add(IdS3b, ListRowSource(L.Out, 'lint.profile') = 'local', 'out=[' + L.Out + ']');

    // S4 round trip keeps unknown keys, order, ASCII CRLF
    ResetFiles;
    GFx.Put('P\_D-RAG\drag-lint-project.json', '{'#10'  "_comment": ["a/b", "c"],'#10'  "ownRoots": ["..\\.."],'#10'  "zzUnknown": 1'#10'}'#10);
    R:= Run(WithPj(['settings', 'set', 'taint.envSource', 'false']));
    var Txt: string:= TFile.ReadAllText(GProj);
    var I1: Integer:= Txt.IndexOf('"_comment"');
    var I2: Integer:= Txt.IndexOf('"ownRoots"');
    var I3: Integer:= Txt.IndexOf('"zzUnknown"');
    FRec.Add(IdS4a, R.Code = 0, 'code=' + IntToStr(R.Code) + ' out=[' + R.Out + ']');
    FRec.Add(IdS4b, (I1 >= 0) and (I2 > I1) and (I3 > I2));
    FRec.Add(IdS4c, IsAsciiCrlf(GProj));
    FRec.Add(IdS4d, not Txt.Contains('\/'));
    L:= Run(WithPj(['settings', 'list', '--json']));
    FRec.Add(IdS4e, FirstUnknownKey(L.Out) = 'zzUnknown', 'out=[' + L.Out + ']');

    // S5 unknown key
    ResetFiles;
    GFx.Put('P\_D-RAG\drag-lint-project.json', '{'#10'  "ownRoots": ["src"]'#10'}'#10);
    var Bp: TBytes:= BytesOf(GProj);
    var Bl: TBytes:= BytesOf(GLocal);
    var R1: TRes:= Run(WithPj(['settings', 'set', 'no.such.key', '1']));
    var R2: TRes:= Run(WithPj(['settings', 'unset', 'no.such.key']));
    FRec.Add(IdS5a, (R1.Code = 2) and (R2.Code = 2), 'codes=' + IntToStr(R1.Code) + ',' + IntToStr(R2.Code));
    FRec.Add(IdS5b, SameBytes(Bp, BytesOf(GProj)) and SameBytes(Bl, BytesOf(GLocal)));

    // S6 bad values
    R1:= Run(WithPj(['settings', 'set', 'taint.envSource', 'maybe']));
    R2:= Run(WithPj(['settings', 'set', 'lint.profile', string(Char($E9))]));  // dl:ok magic-literal@c61d -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)
    var R3: TRes:= Run(WithPj(['settings', 'set', 'ownRoots', '[]']));
    FRec.Add(IdS6a, (R1.Code = 2) and (R2.Code = 2) and (R3.Code = 2), 'codes=' + IntToStr(R1.Code) + ',' + IntToStr(R2.Code) + ',' + IntToStr(R3.Code));
    FRec.Add(IdS6b, SameBytes(Bp, BytesOf(GProj)) and not TFile.Exists(GLocal));

    // S7 malformed target file
    ResetFiles;
    GFx.Put('P\_D-RAG\drag-lint-project.local.json', '[1,2]'#10);
    Bl:= BytesOf(GLocal);
    var Rs: TArray<TRes>:= [
      Run(WithPj(['settings', 'list'])),
      Run(WithPj(['settings', 'get', 'lint.profile'])),
      Run(WithPj(['settings', 'set', 'lint.profile', 'x', '--local'])),
      Run(WithPj(['settings', 'unset', 'lint.profile', '--local']))];
    var AllTwo: Boolean:= True;
    var Named: Boolean:= True;
    var Codes: string:= '';
    for var X: TRes in Rs do
    begin
      if X.Code <> 2 then AllTwo:= False;
      if not X.Out.Contains('drag-lint-project.local.json') then Named:= False;
      Codes:= Codes + IntToStr(X.Code) + ',';
    end;
    FRec.Add(IdS7a, AllTwo, 'codes=' + Codes);
    FRec.Add(IdS7b, Named);
    FRec.Add(IdS7c, SameBytes(Bl, BytesOf(GLocal)));

    // S8 --local on a project-only key
    ResetFiles;
    R:= Run(WithPj(['settings', 'set', 'ownRoots', '["src"]', '--local']));
    FRec.Add(IdS8, (R.Code = 2) and not TFile.Exists(GLocal), 'code=' + IntToStr(R.Code));

    // S9 not settable
    GFx.Put('P\_D-RAG\drag-lint-project.json', '{'#10'  "popupForms": [{"form": "TF", "note": "n"}]'#10'}'#10);
    Bp:= BytesOf(GProj);
    R1:= Run(WithPj(['settings', 'set', 'popupForms', 'x']));
    R2:= Run(WithPj(['settings', 'unset', 'popupForms']));
    G:= Run(WithPj(['settings', 'get', 'popupForms']));
    FRec.Add(IdS9a, (R1.Code = 2) and (R2.Code = 2), 'codes=' + IntToStr(R1.Code) + ',' + IntToStr(R2.Code));
    FRec.Add(IdS9b, (G.Code = 0) and G.Out.Contains('"TF"'), 'out=[' + G.Out + ']');
    FRec.Add(IdS9c, SameBytes(Bp, BytesOf(GProj)));

    // S10 idempotent set
    ResetFiles;
    R1:= Run(WithPj(['settings', 'set', 'lint.profile', 'strict']));
    var T1: TDateTime:= 0;
    if TFile.Exists(GProj) then T1:= TFile.GetLastWriteTimeUtc(GProj);
    Sleep(MtimeGapMs);
    R2:= Run(WithPj(['settings', 'set', 'lint.profile', 'strict']));
    FRec.Add(IdS10a, (R1.Code = 0) and (R2.Code = 1), 'codes=' + IntToStr(R1.Code) + ',' + IntToStr(R2.Code));
    FRec.Add(IdS10b, TFile.Exists(GProj) and (CompareDateTime(TFile.GetLastWriteTimeUtc(GProj), T1) = 0));

    // S11 unset removes the empty parent
    R:= Run(WithPj(['settings', 'unset', 'lint.profile']));
    J:= JsonOf(GProj);
    try
      FRec.Add(IdS11a, (R.Code = 0) and not HasKey(J, 'lint'), 'code=' + IntToStr(R.Code));
    finally
      J.Free;
    end;
    R:= Run(WithPj(['settings', 'unset', 'lint.profile']));
    FRec.Add(IdS11b, R.Code = 1, 'code=' + IntToStr(R.Code));

    // S12 anchors via --db and --in
    ResetFiles;
    Run(WithPj(['settings', 'set', 'lint.profile', 'viaProject']));
    var Anchor: string:= TT4fDb.Guard(GFx.P('P\_D-RAG\x.sqlite'));
    { 2.8: a --db that is not there gets a line on stderr, so the anchor is a file }
    TDirectory.CreateDirectory(ExtractFileDir(Anchor));
    TFile.WriteAllText(Anchor, '');
    var G1: TRes:= Run(['settings', 'get', 'lint.profile', '--db', Anchor]);
    var G2: TRes:= Run(['settings', 'get', 'lint.profile', '--in', GUnit]);
    FRec.Add(IdS12a, (G1.Code = 0) and (G1.Out.Trim = 'viaProject'), 'out=[' + G1.Out + ']');
    FRec.Add(IdS12b, (G2.Code = 0) and (G2.Out.Trim = 'viaProject'), 'out=[' + G2.Out + ']');

    // S13 no anchor
    G:= Run(['settings', 'get', 'lint.profile', '--in', GQUnit], GCwdQ);
    FRec.Add(IdS13, (G.Code = 2) and TRegEx.IsMatch(G.Out, 'no project', [roIgnoreCase]), 'code=' + IntToStr(G.Code) + ' out=[' + G.Out + ']');

    // S14 ignore note once
    ResetFiles;
    R1:= Run(WithPj(['settings', 'set', 'lint.profile', 'a', '--local']));
    R2:= Run(WithPj(['settings', 'set', 'lint.profile', 'b', '--local']));
    FRec.Add(IdS14a, (R1.Code = 0) and TRegEx.IsMatch(R1.Out, 'ignore', [roIgnoreCase]), 'out=[' + R1.Out + ']');
    FRec.Add(IdS14b, (R2.Code = 0) and not TRegEx.IsMatch(R2.Out, 'ignore', [roIgnoreCase]), 'out=[' + R2.Out + ']');

    // usage
    R1:= Run(['settings']);
    R2:= Run(['settings', 'bogus']);
    FRec.Add(IdUsage, (R1.Code = 2) and (R2.Code = 2), 'codes=' + IntToStr(R1.Code) + ',' + IntToStr(R2.Code));
  finally
    FreeAndNil(GFx);
  end;
end;

procedure TDLT4fS10V153SettingsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V153SettingsTest.T1S10SettingsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S10SettingsCheck', [IdS1a, IdS1b, IdS1c, IdS2a, IdS2b, IdS3a, IdS3b, IdS4a, IdS4b, IdS4c, IdS4d, IdS4e, IdS5a, IdS5b, IdS6a, IdS6b,
    IdS7a, IdS7b, IdS7c, IdS8, IdS9a, IdS9b, IdS9c, IdS10a, IdS10b, IdS11a, IdS11b, IdS12a, IdS12b, IdS13, IdS14a, IdS14b, IdUsage]);
  TDUnitX.RegisterTestFixture(TDLT4fS10V153SettingsTest);

end.
