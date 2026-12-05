unit DLT.T2d3.ConvertCastRealized;

/// <summary>A cast link in convert-apply is refused per access site (1.27.0) with a message that tells "found, no pas
/// template" from "unknown cast"; a compatible .dfm payload is carried to the target sub-object (never dropped), an
/// incompatible one gets the cast todo and is never re-encoded; --apply writes the payload on a DOTTED path with no
/// classless `object` header, keeps a byte-exact backup, writes strict 7-bit CRLF and leaves the .pas access site
/// untouched.</summary>
/// <remarks>Twin of tests\autotest\run_convert_cast_realized.ps1 (28 checks -> 28 tests). The fixtures (LibA, LibB, the
/// app units, the fixture castlib) are inline; the units are passed by absolute path instead of a pushed cwd.
/// Category t2d3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_convert_cast_realized.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@7a08, high-response@7a08 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror; DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2d3')]
  TDLT2d3ConvertCastRealizedTest = class
  strict private
    FWork, FApp, FAppW, FCastlib, FRulesGood: string;
    FIndexed: Boolean;
    FNoCast, FGood, FNoPas, FUnknown, FTwo, FInfo: TJSONValue;
    FNoCastRaw, FTwoRaw, FWRaw, FMRaw, FWritten, FSrcDfm, FMyBefore, FMyAfter, FMyDfm: string;
    FWExit, FMExit: Integer;
    FBackupBytes: string;
    FNonAscii, FBareLf: Integer;
    function ApplyJson(const pUnit, pRules: string; out pRaw: string): TJSONValue;
    function RulesFile(const pName, pCast: string): string;
    function KindsOf(pJ: TJSONValue): string;
    function TextOfKind(pJ: TJSONValue; const pKind: string): string;
    function Site(pJ: TJSONValue): TJSONValue;
    function Notes2: string;
  public
    /// <summary>Stages the fixtures, indexes them and runs every plan and both applies once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the three fixture indexes were built.</summary>
    [Test] procedure V_IndexesBuilt;
    /// <summary>P1: positive control, the fixture converts without a cast.</summary>
    [Test] procedure P1_FixtureConverts;
    /// <summary>T1: a cast with a pas template is refused at its access site (line 21).</summary>
    [Test] procedure T1_RefusedAtSite;
    /// <summary>T2: the refusal names file, line, instance, cast and says to convert by hand.</summary>
    [Test] procedure T2_RefusalWording;
    /// <summary>T2b: no rendered template reaches the report.</summary>
    [Test] procedure T2b_NoTemplateLeak;
    /// <summary>T3: the retired kind cast-applied is never emitted.</summary>
    [Test] procedure T3_NoCastApplied;
    /// <summary>T4: a cast with no pas template is still refused.</summary>
    [Test] procedure T4_NoPasRefused;
    /// <summary>T4b: the message says the cast was found but has no template.</summary>
    [Test] procedure T4b_FoundNoTemplate;
    /// <summary>T5: an unresolved cast name is refused.</summary>
    [Test] procedure T5_UnknownRefused;
    /// <summary>T5b: the unresolved message is not the no-template message.</summary>
    [Test] procedure T5b_Discrimination;
    /// <summary>T5c: the unresolved message names the cast.</summary>
    [Test] procedure T5c_NamesCast;
    /// <summary>T6: the apply/1 document still parses.</summary>
    [Test] procedure T6_SchemaParses;
    /// <summary>V2: the two-instance fixture converts.</summary>
    [Test] procedure V2_TwoConverts;
    /// <summary>T7: a compatible payload is not reported dropped.</summary>
    [Test] procedure T7_NotDropped;
    /// <summary>T8: the target sub-object path is created for it.</summary>
    [Test] procedure T8_TargetCreated;
    /// <summary>T9: an incompatible payload produces the cast todo.</summary>
    [Test] procedure T9_IncompatibleTodo;
    /// <summary>T9b: the incompatible one is not created at the target.</summary>
    [Test] procedure T9b_NotCreated;
    /// <summary>T9c: the todo leaks no placeholder.</summary>
    [Test] procedure T9c_NoPlaceholder;
    /// <summary>W0: --apply exits 0 and converts both instances.</summary>
    [Test] procedure W0_ApplyConverts;
    /// <summary>W1: the payload is written on a dotted sub-property path.</summary>
    [Test] procedure W1_DottedPath;
    /// <summary>W2: no classless object header is emitted.</summary>
    [Test] procedure W2_NoClasslessObject;
    /// <summary>W2b: the real component headers are still classed.</summary>
    [Test] procedure W2b_ClassedHeaders;
    /// <summary>W3: the incompatible payload is absent from the written file.</summary>
    [Test] procedure W3_IncompatibleAbsent;
    /// <summary>W4: a backup holds the original bytes.</summary>
    [Test] procedure W4_BackupExact;
    /// <summary>W5: the written .dfm is strict 7-bit ASCII with CRLF.</summary>
    [Test] procedure W5_AsciiCrlf;
    /// <summary>W6: --apply with a cast link leaves the .pas access site untouched.</summary>
    [Test] procedure W6_PasUntouched;
    /// <summary>W6b: the .dfm half of the cast still converted.</summary>
    [Test] procedure W6b_DfmHalfConverted;
    /// <summary>K: info --json capabilities.cast_site_refusal is true.</summary>
    [Test] procedure K_CapabilityFlag;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.WorkDir,
  DLT.Engine,
  DLT.T2d1.Common;

const
  /// <summary>Highest 7-bit ASCII code; a byte above it makes the .dfm non-ASCII.</summary>
  ASCII_MAX = 127;
  /// <summary>Line feed byte.</summary>
  BYTE_LF = 10;
  /// <summary>Carriage return byte.</summary>
  BYTE_CR = 13;
  /// <summary>Opening of the .dfm picture payload, up to and including the brace.</summary>
  PICTURE_TAG = 'Picture.Data = {';

const
  LIB_A = 'unit LibA;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TSrcPic = class(TPersistent)'#10'  private'#10 +
    '    FData: string;'#10'  published'#10'    property Data: string read FData write FData;'#10'  end;'#10#10 +
    '  TSrcBtn = class(TPersistent)'#10'  private'#10'    FPicture: TSrcPic;'#10'    FCaption: string;'#10'  published'#10 +
    '    property Picture: TSrcPic read FPicture write FPicture;'#10'    property Caption: string read FCaption write FCaption;'#10 +
    '  end;'#10#10'implementation'#10#10'end.'#10;
  LIB_B = 'unit LibB;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TDstGlyph = class(TPersistent)'#10'  private'#10 +
    '    FData: string;'#10'  published'#10'    property Data: string read FData write FData;'#10'  end;'#10#10 +
    '  TDstOpts = class(TPersistent)'#10'  private'#10'    FGlyph: TDstGlyph;'#10'  published'#10 +
    '    property Glyph: TDstGlyph read FGlyph write FGlyph;'#10'  end;'#10#10'  TDstBtn = class(TPersistent)'#10'  private'#10 +
    '    FOptionsImage: TDstOpts;'#10'    FCaption: string;'#10'  published'#10 +
    '    property OptionsImage: TDstOpts read FOptionsImage write FOptionsImage;'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  MY_PAS = 'unit MyForm;'#10#10'interface'#10#10'uses'#10'  Classes, LibA;'#10#10'type'#10'  TMyForm = class(TForm)'#10'    btn1: TSrcBtn;'#10 +
    '    procedure Setup;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'procedure TMyForm.Setup;'#10'begin'#10 +
    '  btn1.Caption := ''hello'';'#10'  btn1.Picture.Data := ''seed'';'#10'end;'#10#10'end.'#10;
  MY_DFM = 'object MyForm: TMyForm'#10'  object btn1: TSrcBtn'#10'    Caption = ''Hi'''#10'    Picture.Data = ''PNGBYTES'''#10'  end'#10'end'#10;
  CASTLIB = '# fixture cast library -- strict 7-bit ASCII, CRLF'#10'# dfmdata graphic: TDstGlyph is a fixture class the engine has no filer framing'#10 +
    '# for, so the cast DECLARES it (1.26.2) -- its Data is the bare image file.'#10#10'cast AssignGraphic'#10'  accepts TSrcPic'#10 +
    '  yields  TDstGlyph'#10'  dfm     keep-bytes-if-compatible'#10'  dfmdata graphic'#10'  compat  png, bmp'#10 +
    '  pas     ''{dst}.Assign({src});'''#10'  todo    ''transfer the image from {src} by hand'''#10'end'#10#10 +
    'cast NoPasTemplate'#10'  accepts TSrcPic'#10'  yields  TDstGlyph'#10'  todo    ''this cast deliberately has no pas template'''#10'end'#10;
  TWO_PAS = 'unit TwoPic;'#10#10'interface'#10#10'uses'#10'  Classes, LibA;'#10#10'type'#10'  TTwoForm = class(TForm)'#10'    btnPng: TSrcBtn;'#10 +
    '    btnOdd: TSrcBtn;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
  TWO_DFM = 'object TwoForm: TTwoForm'#10'  object btnPng: TSrcBtn'#10'    Caption = ''png'''#10'    Picture.Data = {89504E470D0A1A0A0000000D49484452}'#10 +
    '  end'#10'  object btnOdd: TSrcBtn'#10'    Caption = ''odd'''#10'    Picture.Data = {DEADBEEFDEADBEEFDEADBEEFDEADBEEF}'#10'  end'#10'end'#10;

function TDLT2d3ConvertCastRealizedTest.RulesFile(const pName, pCast: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  var Link: string:= if pCast = '' then '#link OptionsImage.Glyph <- Picture' else '#link OptionsImage.Glyph <- Picture : ' + pCast;
  TDA.Write(Result, '#convert TSrcBtn -> TDstBtn, LibB'#10'#link Caption <- Caption'#10 + Link + #10);
end;

function TDLT2d3ConvertCastRealizedTest.ApplyJson(const pUnit, pRules: string; out pRaw: string): TJSONValue;
begin
  var R: TDLRunResult:= TDA.Run(['convert-apply', '--unit', TPath.Combine(FApp, pUnit), '--rules', pRules, '--castlib', FCastlib,
    '--db', TPath.Combine(FWork, 'dbApp.sqlite'), '--db', TPath.Combine(FWork, 'dbA.sqlite'), '--db', TPath.Combine(FWork, 'dbB.sqlite'),
    '--format', 'json'], FApp);
  pRaw:= R.Both;
  Result:= nil;
  for var L: string in pRaw.Replace(#13#10, #10).Split([#10]) do
    if L.TrimLeft.StartsWith('{') then
    begin
      try
        Result:= TJSONObject.ParseJSONValue(L);
      except
        on EJSONException do
          Result:= nil;
      end;
      Break;
    end;
end;

function TDLT2d3ConvertCastRealizedTest.KindsOf(pJ: TJSONValue): string;
begin
  Result:= TDA.Join(TDA.Pluck(pJ, 'items', 'kind'), ', ');
end;

function TDLT2d3ConvertCastRealizedTest.TextOfKind(pJ: TJSONValue; const pKind: string): string;
begin
  Result:= '';
  var Arr: TJSONValue:= TDA.Node(pJ, 'items');
  if Arr is TJSONArray then
    for var E: TJSONValue in TJSONArray(Arr) do
      if TDA.Str(E, 'kind') = pKind then
        Result:= Result + (if Result = '' then '' else ' || ') + TDA.Str(E, 'text');
end;

function TDLT2d3ConvertCastRealizedTest.Site(pJ: TJSONValue): TJSONValue;
begin
  Result:= nil;
  var Arr: TJSONValue:= TDA.Node(pJ, 'items');
  if Arr is TJSONArray then
    for var E: TJSONValue in TJSONArray(Arr) do
      if (TDA.Str(E, 'kind') = 'cast-not-applied') and (TDA.Str(E, 'instance') = 'btn1') then
        Exit(E);
end;

function TDLT2d3ConvertCastRealizedTest.Notes2: string;
begin
  Result:= TDA.Join(TDA.Pluck(FTwo, 'reemit_notes', '') + TDA.Pluck(FTwo, 'warnings', '') + TDA.Pluck(FTwo, 'todos', ''), ' || ');
end;

procedure TDLT2d3ConvertCastRealizedTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d3-castreal');
  var LibA: string:= TPath.Combine(FWork, 'libA');
  var LibB: string:= TPath.Combine(FWork, 'libB');
  FApp:= TPath.Combine(FWork, 'app');
  TDirectory.CreateDirectory(LibA);
  TDirectory.CreateDirectory(LibB);
  TDirectory.CreateDirectory(FApp);
  TDA.Write(TPath.Combine(LibA, 'LibA.pas'), LIB_A);
  TDA.Write(TPath.Combine(LibB, 'LibB.pas'), LIB_B);
  TDA.Write(TPath.Combine(FApp, 'MyForm.pas'), MY_PAS);
  TDA.Write(TPath.Combine(FApp, 'MyForm.dfm'), MY_DFM);
  FCastlib:= TPath.Combine(FWork, 'fixture.castlib');
  TDA.Write(FCastlib, CASTLIB);
  FRulesGood:= RulesFile('r-good.rules', 'AssignGraphic');
  var RulesNoPas: string:= RulesFile('r-nopas.rules', 'NoPasTemplate');
  var RulesUnknown: string:= RulesFile('r-unknown.rules', 'NoSuchCastAtAll');
  var RulesNoCast: string:= RulesFile('r-nocast.rules', '');
  var DbA: string:= TPath.Combine(FWork, 'dbA.sqlite');
  var DbB: string:= TPath.Combine(FWork, 'dbB.sqlite');
  var DbApp: string:= TPath.Combine(FWork, 'dbApp.sqlite');
  TDA.Run(['index', LibA, '--db', DbA], FWork);
  TDA.Run(['index', LibB, '--db', DbB], FWork);
  TDA.Run(['index', FApp, '--db', DbApp], FWork);
  FIndexed:= TFile.Exists(DbA) and TFile.Exists(DbB) and TFile.Exists(DbApp);
  FNoCast:= ApplyJson('MyForm.pas', RulesNoCast, FNoCastRaw);
  var Raw: string;
  FGood:= ApplyJson('MyForm.pas', FRulesGood, Raw);
  FNoPas:= ApplyJson('MyForm.pas', RulesNoPas, Raw);
  FUnknown:= ApplyJson('MyForm.pas', RulesUnknown, Raw);
  TDA.Write(TPath.Combine(FApp, 'TwoPic.pas'), TWO_PAS);
  TDA.Write(TPath.Combine(FApp, 'TwoPic.dfm'), TWO_DFM);
  TDA.Run(['index', FApp, '--db', DbApp], FWork);
  FTwo:= ApplyJson('TwoPic.pas', FRulesGood, FTwoRaw);
  // phase W: the write path on a copy
  FAppW:= TPath.Combine(FWork, 'appw');
  TDirectory.CreateDirectory(FAppW);
  for var F: string in ['MyForm.pas', 'MyForm.dfm', 'TwoPic.pas', 'TwoPic.dfm'] do
    TFile.Copy(TPath.Combine(FApp, F), TPath.Combine(FAppW, F), True);
  FSrcDfm:= TFile.ReadAllText(TPath.Combine(FAppW, 'TwoPic.dfm'));
  var DbW: string:= TPath.Combine(FWork, 'dbW.sqlite');
  TDA.Run(['index', FAppW, '--db', DbW], FWork);
  var R: TDLRunResult:= TDA.Run(['convert-apply', '--unit', TPath.Combine(FAppW, 'TwoPic.pas'), '--rules', FRulesGood, '--castlib', FCastlib,
    '--db', DbW, '--db', DbA, '--db', DbB, '--apply'], FAppW);
  FWExit:= R.ExitCode;
  FWRaw:= R.Both;
  var WDfm: string:= TPath.Combine(FAppW, 'TwoPic.dfm');
  FWritten:= if TFile.Exists(WDfm) then TFile.ReadAllText(WDfm) else '';
  var Bck: string:= TPath.Combine(FAppW, 'TwoPic.dfm.BCK1');
  FBackupBytes:= if TFile.Exists(Bck) then TFile.ReadAllText(Bck) else '<no backup>';
  if TFile.Exists(WDfm) then
  begin
    var Wb: TBytes:= TFile.ReadAllBytes(WDfm);
    for var I: Integer:= 0 to High(Wb) do
    begin
      if Wb[I] > ASCII_MAX then
        Inc(FNonAscii);
      if (Wb[I] = BYTE_LF) and ((I = 0) or (Wb[I - 1] <> BYTE_CR)) then
        Inc(FBareLf);
    end;
  end;
  var MyPas: string:= TPath.Combine(FAppW, 'MyForm.pas');
  FMyBefore:= TFile.ReadAllText(MyPas);
  R:= TDA.Run(['convert-apply', '--unit', MyPas, '--rules', FRulesGood, '--castlib', FCastlib, '--db', DbW, '--db', DbA, '--db', DbB,
    '--apply', '--no-backup'], FAppW);
  FMExit:= R.ExitCode;
  FMRaw:= R.Both;
  FMyAfter:= TFile.ReadAllText(MyPas);
  FMyDfm:= TFile.ReadAllText(TPath.Combine(FAppW, 'MyForm.dfm'));
  FInfo:= TDA.Json(TDA.Run(['info', '--json'], FWork).StdOut);
end;

procedure TDLT2d3ConvertCastRealizedTest.TearDownFixture;
begin
  FNoCast.Free;
  FGood.Free;
  FNoPas.Free;
  FUnknown.Free;
  FTwo.Free;
  FInfo.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3ConvertCastRealizedTest.V_IndexesBuilt;
begin
  Assert.IsTrue(FIndexed, 'a fixture index database was not built');
end;

procedure TDLT2d3ConvertCastRealizedTest.P1_FixtureConverts;
begin
  Assert.IsTrue((FNoCast <> nil) and (TDA.Count(FNoCast, 'converted') >= 1), 'the fixture does not convert, so nothing below proves anything: ' + FNoCastRaw);
end;

procedure TDLT2d3ConvertCastRealizedTest.T1_RefusedAtSite;
begin
  var S: TJSONValue:= Site(FGood);
  Assert.IsNotNull(S, 'no cast-not-applied item for btn1; kinds: ' + KindsOf(FGood));
  Assert.AreEqual('21', TDA.Str(S, 'line'), 'line');
  Assert.AreEqual('warnings', TDA.Str(S, 'field'), 'field');
  Assert.IsTrue(TDA.Str(S, 'file').EndsWith('MyForm.pas', True), 'file ' + TDA.Str(S, 'file'));
end;

procedure TDLT2d3ConvertCastRealizedTest.T2_RefusalWording;
begin
  var S: TJSONValue:= Site(FGood);
  Assert.IsNotNull(S, 'no refusal');
  var T: string:= TDA.Str(S, 'text');
  Assert.IsTrue(TDA.Rx(T, 'MyForm\.pas:21 btn1\.Picture') and TDA.Rx(T, ': AssignGraphic') and TDA.Rx(T, 'convert this access site by hand') and
    (TDA.Str(S, 'value') = 'AssignGraphic') and (TDA.Str(S, 'path') = 'Picture'), 'refusal was: ' + T);
end;

procedure TDLT2d3ConvertCastRealizedTest.T2b_NoTemplateLeak;
begin
  Assert.IsFalse(TDA.Rx(TextOfKind(FGood, 'cast-not-applied'), 'Assign\(|\{dst\}|\{src\}'), 'a template leaked: ' + TextOfKind(FGood, 'cast-not-applied'));
end;

procedure TDLT2d3ConvertCastRealizedTest.T3_NoCastApplied;
begin
  Assert.IsFalse((', ' + KindsOf(FGood) + ',').Contains(', cast-applied,'), 'kinds: ' + KindsOf(FGood));
end;

procedure TDLT2d3ConvertCastRealizedTest.T4_NoPasRefused;
begin
  Assert.IsTrue((', ' + KindsOf(FNoPas) + ',').Contains(', cast-not-applied,'), 'kinds: ' + KindsOf(FNoPas));
end;

procedure TDLT2d3ConvertCastRealizedTest.T4b_FoundNoTemplate;
begin
  Assert.IsTrue(TDA.Rx(TextOfKind(FNoPas, 'cast-not-applied'), 'no pas template|found .*no .*template|carries no'), TextOfKind(FNoPas, 'cast-not-applied'));
end;

procedure TDLT2d3ConvertCastRealizedTest.T5_UnknownRefused;
begin
  Assert.IsTrue((', ' + KindsOf(FUnknown) + ',').Contains(', cast-not-applied,'), 'kinds: ' + KindsOf(FUnknown));
end;

procedure TDLT2d3ConvertCastRealizedTest.T5b_Discrimination;
begin
  Assert.IsFalse(TDA.Rx(TextOfKind(FUnknown, 'cast-not-applied'), 'no pas template|carries no'),
    'outcomes 2 and 3 produce the same sentence: ' + TextOfKind(FUnknown, 'cast-not-applied'));
end;

procedure TDLT2d3ConvertCastRealizedTest.T5c_NamesCast;
begin
  Assert.IsTrue(TDA.Rx(TextOfKind(FUnknown, 'cast-not-applied'), 'NoSuchCastAtAll'), TextOfKind(FUnknown, 'cast-not-applied'));
end;

procedure TDLT2d3ConvertCastRealizedTest.T6_SchemaParses;
begin
  Assert.AreEqual('apply/1', TDA.Str(FGood, 'schema'), 'schema');
end;

procedure TDLT2d3ConvertCastRealizedTest.V2_TwoConverts;
begin
  Assert.AreEqual(2, TDA.Count(FTwo, 'converted'), 'converted: ' + FTwoRaw);
end;

procedure TDLT2d3ConvertCastRealizedTest.T7_NotDropped;
begin
  Assert.IsFalse(TDA.Rx(Notes2, 'btnPng.*dropped\s+Picture\.Data'), 'the PNG payload is still dropped: ' + Notes2);
end;

procedure TDLT2d3ConvertCastRealizedTest.T8_TargetCreated;
begin
  Assert.IsTrue(TDA.Rx(Notes2, 'btnPng[^|]*created OptionsImage\.Glyph') and not TDA.Rx(Notes2, 'btnPng[^|]*mismatched Picture\.Data'),
    'the PNG payload did not take the carry path: ' + Notes2);
end;

procedure TDLT2d3ConvertCastRealizedTest.T9_IncompatibleTodo;
begin
  Assert.IsTrue(TDA.Rx(Notes2, 'btnOdd[^|]*mismatched Picture\.Data') and TDA.Rx(Notes2, 'transfer the image'), Notes2);
end;

procedure TDLT2d3ConvertCastRealizedTest.T9b_NotCreated;
begin
  Assert.IsFalse(TDA.Rx(Notes2, 'btnOdd[^|]*created OptionsImage\.Glyph'), 'the incompatible payload was carried anyway: ' + Notes2);
end;

procedure TDLT2d3ConvertCastRealizedTest.T9c_NoPlaceholder;
begin
  Assert.IsFalse(TDA.Rx(Notes2, '\{src\}|\{dst\}'), 'a raw placeholder reached the operator: ' + Notes2);
end;

procedure TDLT2d3ConvertCastRealizedTest.W0_ApplyConverts;
begin
  Assert.IsTrue((FWExit = 0) and TDA.Rx(FWRaw, '2 instance\(s\) converted') and TDA.Rx(FWritten, 'TDstBtn'), 'exit=' + FWExit.ToString + #10 + FWRaw);
end;

procedure TDLT2d3ConvertCastRealizedTest.W1_DottedPath;
begin
  var Payload: string:= '';
  var Pos: Integer:= FSrcDfm.IndexOf(PICTURE_TAG);
  if Pos >= 0 then
    Payload:= FSrcDfm.Substring(Pos + Length(PICTURE_TAG), FSrcDfm.IndexOf('}', Pos) - Pos - Length(PICTURE_TAG));
  Assert.IsTrue((Payload <> '') and TDA.Rx(FWritten, 'OptionsImage\.Glyph\.Data = \{' + Payload + '\}'),
    'expected OptionsImage.Glyph.Data = {' + Payload + '} in the written .dfm: ' + FWritten);
end;

procedure TDLT2d3ConvertCastRealizedTest.W2_NoClasslessObject;
begin
  Assert.AreEqual(0, TDA.RxCount(FWritten, '(?m)^[ \t]*object[ \t]+[A-Za-z_]\w*[ \t]*\r?$'), 'classless object header in: ' + FWritten);
end;

procedure TDLT2d3ConvertCastRealizedTest.W2b_ClassedHeaders;
begin
  Assert.IsTrue(TDA.Rx(FWritten, '(?m)^\s*object btnPng: TDstBtn\s*$') and TDA.Rx(FWritten, '(?m)^\s*object btnOdd: TDstBtn\s*$'), FWritten);
end;

procedure TDLT2d3ConvertCastRealizedTest.W3_IncompatibleAbsent;
begin
  Assert.IsFalse(TDA.Rx(FWritten, 'DEADBEEF'), 'an unrecognised payload was carried to disk: ' + FWritten);
end;

procedure TDLT2d3ConvertCastRealizedTest.W4_BackupExact;
begin
  Assert.AreEqual(FSrcDfm, FBackupBytes, 'the pre-apply bytes are not recoverable');
end;

procedure TDLT2d3ConvertCastRealizedTest.W5_AsciiCrlf;
begin
  Assert.IsTrue((FNonAscii = 0) and (FBareLf = 0), 'nonAscii=' + FNonAscii.ToString + ' bareLf=' + FBareLf.ToString);
end;

procedure TDLT2d3ConvertCastRealizedTest.W6_PasUntouched;
begin
  Assert.IsTrue((FMExit = 0) and FMyAfter.Contains('  btn1.Picture.Data := ''seed'';') and not TDA.Rx(FMyAfter, 'Assign\('),
    'exit=' + FMExit.ToString + #10 + FMRaw + #10 + FMyAfter);
end;

procedure TDLT2d3ConvertCastRealizedTest.W6b_DfmHalfConverted;
begin
  Assert.IsTrue(TDA.Rx(FMyDfm, 'object btn1: TDstBtn') and (FMyAfter <> FMyBefore), 'the unit did not convert at all: ' + FMRaw);
end;

procedure TDLT2d3ConvertCastRealizedTest.K_CapabilityFlag;
begin
  Assert.AreEqual('true', TDA.Str(FInfo, 'capabilities.cast_site_refusal'), 'capabilities.cast_site_refusal');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3ConvertCastRealizedTest);

end.
