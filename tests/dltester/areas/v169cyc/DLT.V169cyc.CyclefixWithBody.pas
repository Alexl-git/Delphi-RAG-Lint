unit DLT.V169cyc.CyclefixWithBody;

/// <summary>Tests of lane CYC169 (1.69): `cycles --fix --apply` on the R2 member hand-over of the memberwrite pair for the two open CYC-C rows -- C5 (a member typed by a System-unit type that no uses entry names, refused `type-unresolved` up to 1.68.3) and C8 (an event property assigned inside the `with ... as TClass do` body).</summary>
/// <remarks>Every variant is a copy of tests\fixtures\cyclefix\memberwrite without its member write, plus the edits of the test. A cut that must work is written for real (`--apply`, the engine's msbuild compile gate), compiled again here with dcc64 and run: its stdout must equal the untouched copy's byte for byte (a dry run proves the plan, never the bytes). A refusal must leave every source byte-unchanged. The engine reads a COPY of the platform library (TT3s5bLib); without the library or RAD Studio the tests pass vacuously, as the t3s5b twins do. Category v169cyc.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>C5 (System-unit member types, and a dcu-only type that must still refuse) and C8 (event assignment inside a `with` body) on real writes.</summary>
  [TestFixture]
  [Category('v169cyc')]
  TDLV169CyclefixWithBodyTest = class
  strict private
    FFx: TC4Fx;
    FLib: string;
    /// <summary>Copies memberwrite into pTag without its member write and applies the edits (old, new pairs) in order; a pair whose old text is absent fails the test.</summary>
    procedure Variant(const pTag: string; const pEdits: array of string);
    /// <summary>Indexes the variant and runs `cycles --fix` with the library copy (and --apply --no-reindex when pApply).</summary>
    function Fix(const pTag: string; pApply: Boolean; const pExtra: array of string): TC4Res;
    /// <summary>dcc64 build of the variant, then its program's stdout; '&lt;build failed&gt;' plus the compiler output when it does not build.</summary>
    function BuildAndRun(const pTag: string): string;
    /// <summary>The variant as two copies (pTag and pTag-base): applies the fix to pTag and checks exit 0, no refusal, a written leaf, a clean dcc64 build and the untouched copy's stdout.</summary>
    procedure CheckCutBehavesAsBefore(const pTag: string; const pEdits: array of string; const pMustPrint: string);
    /// <summary>Applies the fix to pTag and checks exit 1, the refusal kind and that no source byte changed.</summary>
    function CheckRefusedUnchanged(const pTag: string; const pKind: string): TC4Res;
  public
    /// <summary>Makes the scratch folder and takes the library copy.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>C5: a member typed `TArray&lt;Integer&gt;` (System, generic) is cut, written, builds and behaves as before.</summary>
    [Test] procedure C5_SystemGenericArray;
    /// <summary>C5: a member typed `UInt32` (a System alias outside the built-in list) is cut and behaves as before.</summary>
    [Test] procedure C5_SystemAliasUInt32;
    /// <summary>C5: a member typed `TDate` (a System type outside the built-in list) is cut and behaves as before.</summary>
    [Test] procedure C5_SystemTDate;
    /// <summary>C5 positive control: a member typed by a unit that exists only as a .dcu (no index can read it) still refuses `type-unresolved`, nothing is written, and the reason does not ask for the --library-db that was given.</summary>
    [Test] procedure C5_DcuOnlyTypeStillRefused;
    /// <summary>C8: `OnGage := GageSeen` inside `with Sender as TDemoGagePort do`, GageSeen a method of the consumer: the event property is carried with a setter, the handler still binds to Self, the program prints the same (handler output included).</summary>
    [Test] procedure C8_EventAssignedConsumerMethod;
    /// <summary>C8: `OnGage := nil` inside the `with` body is carried and behaves as before.</summary>
    [Test] procedure C8_EventAssignedNil;
    /// <summary>C8: `OnGage := Ping`, Ping a method of the `with` target itself (a method pointer the interface cannot carry), refuses `class-method` and writes nothing.</summary>
    [Test] procedure C8_EventAssignedTargetMethodRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s5b.Common;

const
  FIXTURE  = 'tests\fixtures\cyclefix\memberwrite';
  DPROJ    = 'MemberWrite.dproj';
  DPR      = 'MemberWrite.dpr';
  PORT     = 'DemoGagePort.pas';
  CONN     = 'DemoUIConnect.pas';
  LEAF     = 'DemoGagePort.Untangle.pas';
  WRITE_LN = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it'#13#10;
  { anchors of the memberwrite sources the edits hang on }
  A_FIELD  = '    FLastGage: Integer;'#13#10;
  A_PROP   = '    property LastGage: Integer read FLastGage write FLastGage;'#13#10;
  A_READ   = '    Log.Add(Format(''gage now %d'', [LastGage]));'#13#10;
  A_ONDATA = '    procedure OnData(Sender: TObject);'#13#10;
  A_FIRE   = '  GDemoUIConnect.OnData(Self);'#13#10;
  A_END    = #13#10'end.';
  A_PUSES  = '  System.Classes;'#13#10#13#10'type';
  A_DCUOUT = '<DCC_DcuOutput>.\$(Platform)\$(Config)</DCC_DcuOutput>';
  BUILD_OK = 'BUILD_EXITCODE=0';
  EDIT_ARITY = 3;  { an edit is three strings: file, old text, new text }
  RSVARS   = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-12 CYC169: the RAD Studio 37.0 install path is fixed on every build box (as in DLT.T2c4.Common, whose constant is implementation-private)

{ the edits that add one member pDecl / pProp to TDemoGagePort and one read pUse to the `with` body }
function MemberEdits(const pDecl, pProp, pUse: string): TArray<string>;
begin
  Result:= [PORT, A_FIELD, A_FIELD + '    ' + pDecl + #13#10,
            PORT, A_PROP, A_PROP + '    /// <summary>C5 member.</summary>'#13#10'    ' + pProp + #13#10,
            CONN, A_READ, A_READ + '    ' + pUse + #13#10];
end;

{ the edits that give TDemoGagePort an event OnGage it fires after each reading, and put pStmt in the `with` body }
function EventEdits(const pStmt: string): TArray<string>;
begin
  Result:= [PORT, A_FIELD, A_FIELD + '    FOnGage: TNotifyEvent;'#13#10,
            PORT, A_PROP, A_PROP + '    /// <summary>Raised after each reading.</summary>'#13#10 +
              '    property OnGage: TNotifyEvent read FOnGage write FOnGage;'#13#10,
            PORT, A_FIRE, A_FIRE + '  if Assigned(FOnGage) then'#13#10'    FOnGage(Self);'#13#10,
            CONN, A_READ, A_READ + '    ' + pStmt + #13#10];
end;

procedure TDLV169CyclefixWithBodyTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169cyc');
  FLib:= '';
  if TT3s5bLib.Available and TFile.Exists(RSVARS) then
    FLib:= TT3s5bLib.Path;
end;

procedure TDLV169CyclefixWithBodyTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV169CyclefixWithBodyTest.Variant(const pTag: string; const pEdits: array of string);
begin
  FFx.CopyFixture(FIXTURE, pTag);
  var Edits: TArray<string>:= [CONN, WRITE_LN, ''];
  for var S in pEdits do
    Edits:= Edits + [S];
  var I: Integer:= 0;
  while I + EDIT_ARITY <= Length(Edits) do
  begin
    var Name: string:= TPath.Combine(pTag, Edits[I]);
    var Text: string:= FFx.Text(Name);
    Assert.IsTrue(Text.Contains(Edits[I + 1]), Format('%s: edit anchor not found in %s: %s', [pTag, Edits[I], Edits[I + 1]]));
    FFx.Put(Name, Text.Replace(Edits[I + 1], Edits[I + 2]));
    Inc(I, EDIT_ARITY);
  end;
end;

function TDLV169CyclefixWithBodyTest.Fix(const pTag: string; pApply: Boolean; const pExtra: array of string): TC4Res;
begin
  var Db: string:= FFx.P(pTag + '.sqlite');
  var ProjFile: string:= FFx.P(TPath.Combine(pTag, DPROJ));
  FFx.IndexProject(ProjFile, Db);
  var Args: TArray<string>:= ['cycles', '--db', Db, '--fix', '--project', ProjFile, '--library-db', FLib];
  { --no-reindex: in-process the fix would re-index by spawning ParamStr(0), the tester itself; the compile gate still runs }
  if pApply then
    Args:= Args + ['--apply', '--no-reindex'];
  for var S in pExtra do
    Args:= Args + [S];
  Result:= FFx.Run(Args);
end;

function TDLV169CyclefixWithBodyTest.BuildAndRun(const pTag: string): string;
begin
  var Dir: string:= FFx.P(pTag);
  var Build: string:= FFx.CompileProject(Dir, DPR);
  if not Build.Contains(BUILD_OK) then
    Exit('<build failed> ' + Build);
  Result:= TDLProcess.Run(TPath.Combine(Dir, 'bin\MemberWrite.exe'), [], Dir).StdOut;
end;

procedure TDLV169CyclefixWithBodyTest.CheckCutBehavesAsBefore(const pTag: string; const pEdits: array of string;
  const pMustPrint: string);
begin
  if FLib = '' then
    Exit;
  Variant(pTag + '-base', pEdits);
  Variant(pTag, pEdits);
  var Before: string:= BuildAndRun(pTag + '-base');
  Assert.IsFalse(Before.StartsWith('<build failed>'), pTag + ': the untouched copy must build: ' + Before);
  Assert.IsTrue(Before.Contains(pMustPrint), pTag + ': the untouched program must print ' + pMustPrint + ': ' + Before);
  var R: TC4Res:= Fix(pTag, True, []);
  Assert.AreEqual(0, R.Code, pTag + ': cycles --fix --apply exit: ' + R.Out);
  Assert.IsFalse(R.Out.Contains('refused:'), pTag + ': no refusal: ' + R.Out);
  Assert.IsTrue(TFile.Exists(FFx.P(TPath.Combine(pTag, LEAF))), pTag + ': the leaf unit was written: ' + R.Out);
  var After: string:= BuildAndRun(pTag);
  Assert.AreEqual(Before, After, pTag + ': the cut program prints exactly what the untouched one did');
end;

function TDLV169CyclefixWithBodyTest.CheckRefusedUnchanged(const pTag: string; const pKind: string): TC4Res;
begin
  var Port0: TBytes:= FFx.Bytes(TPath.Combine(pTag, PORT));
  var Conn0: TBytes:= FFx.Bytes(TPath.Combine(pTag, CONN));
  Result:= Fix(pTag, True, []);
  Assert.AreEqual(1, Result.Code, pTag + ': refused, exit 1: ' + Result.Out);
  Assert.IsTrue(Result.Out.Contains('refused: ' + pKind), pTag + ': refusal kind ' + pKind + ': ' + Result.Out);
  Assert.IsTrue(C4SameBytes(Port0, FFx.Bytes(TPath.Combine(pTag, PORT))), pTag + ': ' + PORT + ' unchanged');
  Assert.IsTrue(C4SameBytes(Conn0, FFx.Bytes(TPath.Combine(pTag, CONN))), pTag + ': ' + CONN + ' unchanged');
  Assert.IsFalse(TFile.Exists(FFx.P(TPath.Combine(pTag, LEAF))), pTag + ': no leaf written');
end;

procedure TDLV169CyclefixWithBodyTest.C5_SystemGenericArray;
begin
  CheckCutBehavesAsBefore('c5arr', MemberEdits('FCodes: TArray<Integer>;', 'property Codes: TArray<Integer> read FCodes;',
    'Log.Add(''codes '' + IntToStr(Length(Codes)));'), 'codes 0');
end;

procedure TDLV169CyclefixWithBodyTest.C5_SystemAliasUInt32;
begin
  CheckCutBehavesAsBefore('c5u32', MemberEdits('FTick: UInt32;', 'property Tick: UInt32 read FTick;',
    'Log.Add(''tick '' + IntToStr(Tick));'), 'tick 0');
end;

procedure TDLV169CyclefixWithBodyTest.C5_SystemTDate;
begin
  CheckCutBehavesAsBefore('c5date', MemberEdits('FStamp: TDate;', 'property Stamp: TDate read FStamp;',
    'Log.Add(''stamp '' + IntToStr(Trunc(Stamp)));'), 'stamp 0');
end;

procedure TDLV169CyclefixWithBodyTest.C5_DcuOnlyTypeStillRefused;
begin
  if FLib = '' then
    Exit;
  const Tag = 'c5dcu';
  Variant(Tag, MemberEdits('FCode: TExtCode;', 'property Code: TExtCode read FCode;', 'Log.Add(''code '' + IntToStr(Code));') +
    [PORT, A_PUSES, '  System.Classes,'#13#10'  ExtTypes;'#13#10#13#10'type',
     DPROJ, A_DCUOUT, A_DCUOUT + '<DCC_UnitSearchPath>ext\dcu;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>']);
  { ExtTypes exists only as a .dcu: the compiler finds it, no index can read it }
  FFx.Put(TPath.Combine(Tag, 'ext\ExtTypes.pas'), 'unit ExtTypes;'#13#10#13#10'interface'#13#10#13#10'type'#13#10 +
    '  TExtCode = Integer;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  var Build: string:= FFx.CompileProject(FFx.P(TPath.Combine(Tag, 'ext')), 'ExtTypes.pas');
  Assert.IsTrue(Build.Contains(BUILD_OK), 'c5dcu: ExtTypes.dcu builds: ' + Build);
  TFile.Delete(FFx.P(TPath.Combine(Tag, 'ext\ExtTypes.pas')));
  var R: TC4Res:= CheckRefusedUnchanged(Tag, 'type-unresolved');
  Assert.IsTrue(R.Out.Contains('`TExtCode`'), 'c5dcu: the reason names TExtCode: ' + R.Out);
  Assert.IsFalse(R.Out.Contains('declares `TExtCode`, the type of `TDemoGagePort.Code` (pass --library-db)'),
    'c5dcu: a library was given, so the reason must not ask for --library-db: ' + R.Out);
end;

procedure TDLV169CyclefixWithBodyTest.C8_EventAssignedConsumerMethod;
begin
  CheckCutBehavesAsBefore('c8self', EventEdits('OnGage := GageSeen;') +
    [CONN, A_ONDATA, A_ONDATA + '    /// <summary>Echoes a reading event.</summary>'#13#10 +
       '    /// <param name="Sender">The port.</param>'#13#10'    procedure GageSeen(Sender: TObject);'#13#10,
     CONN, A_END, #13#10'procedure TDemoUIConnect.GageSeen(Sender: TObject);'#13#10'begin'#13#10 +
       '  Writeln(''[seen]'');'#13#10'end;'#13#10#13#10'end.'], '[seen]');
end;

procedure TDLV169CyclefixWithBodyTest.C8_EventAssignedNil;
begin
  CheckCutBehavesAsBefore('c8nil', EventEdits('OnGage := nil;'), 'gage now 43');
end;

procedure TDLV169CyclefixWithBodyTest.C8_EventAssignedTargetMethodRefused;
begin
  if FLib = '' then
    Exit;
  const Tag = 'c8tgt';
  Variant(Tag, EventEdits('OnGage := Ping;') +
    [PORT, '    procedure ReadGage(const pValue: Integer);'#13#10, '    procedure ReadGage(const pValue: Integer);'#13#10 +
       '    /// <summary>A handler of the port itself.</summary>'#13#10'    /// <param name="Sender">Ignored.</param>'#13#10 +
       '    procedure Ping(Sender: TObject);'#13#10,
     PORT, A_END, #13#10'procedure TDemoGagePort.Ping(Sender: TObject);'#13#10'begin'#13#10'  Writeln(''[ping]'');'#13#10 +
       'end;'#13#10#13#10'end.']);
  var R: TC4Res:= CheckRefusedUnchanged(Tag, 'class-method');
  Assert.IsTrue(R.Out.Contains('`OnGage := Ping;`'), 'c8tgt: the reason quotes the line: ' + R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169CyclefixWithBodyTest);

end.
