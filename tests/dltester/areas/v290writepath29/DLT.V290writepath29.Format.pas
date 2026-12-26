unit DLT.V290writepath29.Format;

/// <summary>2.9 WRITEPATH29: what a writing verb leaves alone. Encoding, BOM, the line end of every line it does not edit and a
/// missing line end after the last line stay byte for byte.</summary>
/// <remarks>Category v290writepath29. The unit has CRLF and LF lines mixed, a character outside the ANSI code page and no last line end.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V290writepath29.Common;

type
  /// <summary>The bytes outside the edited part.</summary>
  [TestFixture]
  [Category('v290writepath29')]
  TDLV290WritePathFormatTest = class
  private
    FFx: TWpFx;
    FProj: TC4Fx;
  public
    [TearDown] procedure TearDown;
    /// <summary>uses-fix: the moved entry is the one line that changes.</summary>
    /// <param name="pEnc">Encoding of the unit.</param>
    [Test]
    [TestCase('UTF-8 with BOM', 'weUtf8Bom')]
    [TestCase('UTF-8 without BOM', 'weUtf8NoBom')]
    [TestCase('ANSI', 'weAnsi')]
    [TestCase('UTF-16', 'weUtf16')]
    procedure UsesFix_KeepsTheRest(pEnc: TWpEncoding);
    /// <summary>shared-unit: the marker line only.</summary>
    /// <param name="pEnc">Encoding of the unit.</param>
    [Test]
    [TestCase('UTF-8 with BOM', 'weUtf8Bom')]
    [TestCase('UTF-8 without BOM', 'weUtf8NoBom')]
    [TestCase('ANSI', 'weAnsi')]
    [TestCase('UTF-16', 'weUtf16')]
    procedure SharedUnit_KeepsTheRest(pEnc: TWpEncoding);
    /// <summary>The verbs that share the text applier: an added block changes no other line.</summary>
    /// <param name="pVerb">The verb.</param>
    /// <param name="pLost">The lines the edit itself takes.</param>
    [Test]
    [TestCase('document', 'document:', ':')]
    [TestCase('create-enum-helper', 'create-enum-helper:', ':')]
    [TestCase('find-unit', 'find-unit:System.Classes;<CRLF>', ':')]
    [TestCase('safe-delete', 'safe-delete:procedure Dead;<CRLF>|procedure TFoo.Dead;<CRLF>|begin<CRLF>|end;<CRLF>', ':')]
    procedure Applier_KeepsTheRest(const pVerb, pLost: string);
    /// <summary>reconcile-project --apply: the .dpr and the .dproj keep everything but the new entries.</summary>
    /// <param name="pEnc">Encoding of the two project files.</param>
    /// <param name="pBreak">CRLF, LF or MIXED.</param>
    [Test]
    [TestCase('UTF-8 with BOM', 'weUtf8Bom,CRLF')]
    [TestCase('UTF-8 with BOM, LF', 'weUtf8Bom,LF')]
    [TestCase('UTF-8 with BOM, mixed', 'weUtf8Bom,MIXED')]
    [TestCase('UTF-8 without BOM', 'weUtf8NoBom,CRLF')]
    [TestCase('ANSI', 'weAnsi,CRLF')]
    [TestCase('ANSI, LF', 'weAnsi,LF')]
    procedure Reconcile_KeepsTheRest(pEnc: TWpEncoding; const pBreak: string);
    /// <summary>exceptions-sync rewrites its own block only.</summary>
    [Test] procedure ExceptionsSync_KeepsTheRest;
    /// <summary>register-project keeps the manifest's BOM state.</summary>
    /// <param name="pBom">Has the manifest a BOM?</param>
    [Test]
    [TestCase('without BOM', 'False')]
    [TestCase('with BOM', 'True')]
    procedure RegisterProject_KeepsTheBomState(pBom: Boolean);
    /// <summary>A whole-text rewrite gives untouched lines their line ends back; a text that did not change is the same text.</summary>
    [Test] procedure KeepLineBreaks_RestoresUntouchedLines;
    /// <summary>The note of an unfinished index run never names a total below the files that were done.</summary>
    [Test] procedure RunNote_HasNoTotalBelowTheDone;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DRagLint.Core.IndexRunState,
  DRagLint.Index.ManifestWrite,
  DRagLint.Refactor.TextEdit;

const
  UNGATED = '--no-compile-gate';

procedure TDLV290WritePathFormatTest.TearDown;
begin
  FreeAndNil(FFx);
  FreeAndNil(FProj);
end;

procedure TDLV290WritePathFormatTest.UsesFix_KeepsTheRest(pEnc: TWpEncoding);
begin
  FFx:= TWpFx.Create('wpfuf', pEnc, 'aa');
  var R: TC4Res:= FFx.Run(['uses-fix', FFx.DupU('aa'), '--project', FFx.P('src\aa\P.dproj'), '--platform', 'win64', '--library-db', 'none', '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('HelpU,<CRLF>', FFx.LostLines('aa'));
  FFx.CheckNoLineEndAdded('aa');
end;

procedure TDLV290WritePathFormatTest.SharedUnit_KeepsTheRest(pEnc: TWpEncoding);
begin
  FFx:= TWpFx.Create('wpfsh', pEnc, 'aa');
  var R: TC4Res:= FFx.Run(['shared-unit', '--in', FFx.DupU('aa'), '--add-project', 'Billing', '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  var First: string:= WpRaw(WpEncode('unit DupU;', pEnc), pEnc);
  Assert.AreEqual(First + '<CRLF>', FFx.LostLines('aa'), 'the marked line');
  Assert.IsTrue(StartsStr(First + '   // dl:shared Billing'#13#10, WpRaw(TFile.ReadAllBytes(FFx.DupU('aa')), pEnc)), 'same BOM, marker added');
  FFx.CheckNoLineEndAdded('aa');
end;

procedure TDLV290WritePathFormatTest.Applier_KeepsTheRest(const pVerb, pLost: string);
begin
  FFx:= TWpFx.Create('wpfap', weUtf8Bom, 'aa');
  var Args: TArray<string>;
  if pVerb = 'document' then Args:= TArray<string>.Create('document', '--qname', 'DupU.TFoo.Sum', '--apply')
  else if pVerb = 'create-enum-helper' then Args:= TArray<string>.Create('create-enum-helper', '--qname', 'DupU.TColorKind', '--apply', UNGATED)
  else if pVerb = 'find-unit' then Args:= TArray<string>.Create('find-unit', '--name', 'TOther', '--in', FFx.DupU('aa'), '--apply', UNGATED)
  else Args:= TArray<string>.Create('safe-delete', '--name', 'DupU.TFoo.Dead', '--apply', UNGATED);
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsFalse(FFx.Untouched('aa'), 'the edit was made: ' + R.Out);
  Assert.AreEqual(pLost, FFx.LostLines('aa'));
  FFx.CheckNoLineEndAdded('aa');
end;

procedure TDLV290WritePathFormatTest.Reconcile_KeepsTheRest(pEnc: TWpEncoding; const pBreak: string);

  function Shape(const pText: string): TBytes;
  begin
    var T: string:= pText;
    if pBreak = 'LF' then T:= T.Replace(#13#10, #10);
    if pBreak = 'MIXED' then T:= T.Replace('{mark}'#13#10, '{mark}'#10);
    Result:= WpEncode(T, pEnc);
  end;

  procedure Check(const pName: string; const pBefore: TBytes; const pLost, pAdded: string);
  begin
    var Now: string:= WpRaw(TFile.ReadAllBytes(FProj.P(pName)), pEnc);
    Assert.AreEqual(pLost, WpLost(WpRaw(pBefore, pEnc), Now), pName);
    Assert.Contains(Now, pAdded, pName + ' has the new entry, in its own line end');
    if pBreak = 'LF' then Assert.DoesNotContain(Now, #13, pName + ' stays an LF file');
  end;

begin
  FProj:= TC4Fx.Create('wprec');
  var Foreign: string:= if pEnc = weAnsi then #$00FC else #$0416#$4E2D;
  var EndOf: string:= if pBreak = 'LF' then #10 else #13#10;
  var Dpr: TBytes:= Shape('program App;'#13#10'{ ' + Foreign + ' } {mark}'#13#10'uses'#13#10'  uFirst in ''uFirst.pas'','#13#10'  uMain in ''uMain.pas'';'#13#10#13#10'begin'#13#10'end.');
  var Dproj: TBytes:= Shape('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <!-- ' + Foreign + ' {mark}'#13#10'-->'#13#10 +
    '  <PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup>'#13#10'  <ItemGroup>'#13#10'    <DCCReference Include="uFirst.pas"/>'#13#10 +
    '    <DCCReference Include="uMain.pas"/>'#13#10'  </ItemGroup>'#13#10'</Project>');
  WpWrite(FProj.P('App.dpr'), Dpr);
  WpWrite(FProj.P('App.dproj'), Dproj);
  FProj.Put('uFirst.pas', 'unit uFirst;'#10'interface'#10'implementation'#10'end.'#10);
  FProj.Put('uGone.pas', 'unit uGone;'#10'interface'#10'implementation'#10'end.'#10);
  FProj.Put('uMain.pas', 'unit uMain;'#10'interface'#10'uses uGone;'#10'implementation'#10'end.'#10);
  var R: TC4Res:= FProj.Run(['reconcile-project', FProj.P('App.dproj'), '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Check('App.dpr', Dpr, '', '  uGone in ''uGone.pas'',' + EndOf);
  Check('App.dproj', Dproj, '', '    <DCCReference Include="uGone.pas"/>' + EndOf + '  </ItemGroup>');
end;

procedure TDLV290WritePathFormatTest.ExceptionsSync_KeepsTheRest;
begin
  FProj:= TC4Fx.Create('wpexk');
  var Before: TBytes:= WpEncode('unit uExceptionDefinitions;'#10#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils;'#13#10'{ '#$0416' }'#10'implementation'#13#10#10'end.', weUtf8Bom);
  WpWrite(FProj.P('src\uExceptionDefinitions.pas'), Before);
  FProj.Put('src\Raiser.pas', 'unit Raiser;'#10'interface'#10'procedure Go;'#10'implementation'#10'uses System.SysUtils;'#10'procedure Go;'#10'begin'#10 +
    '  raise Exception.Create(''Order total is negative'');'#10'end;'#10'end.'#10);
  FProj.Put('drag-lint-lint.json', '{"exceptions":{}}');
  Assert.AreEqual(0, FProj.Run(['index', FProj.P('src'), '--db', FProj.Db, '--library-db', 'none']).Code);
  var R: TC4Res:= FProj.Run(['exceptions-sync', '--apply', '--db', FProj.Db, '--library-db', 'none', '--config', FProj.P('drag-lint-lint.json')]);
  Assert.AreEqual(0, R.Code, R.Out);
  var Now: string:= WpRaw(FProj.Bytes('src\uExceptionDefinitions.pas'), weUtf8Bom);
  Assert.Contains(Now, 'BEGIN exceptions', 'the block was added: ' + R.Out);
  Assert.AreEqual('', WpLost(WpRaw(Before, weUtf8Bom), Now), 'every line of the unit is kept');
  Assert.IsTrue(EndsStr('end.', Now), 'no line end was added');
end;

procedure TDLV290WritePathFormatTest.RegisterProject_KeepsTheBomState(pBom: Boolean);
begin
  FProj:= TC4Fx.Create('wpreg');
  var Manifest: string:= FProj.P('engine\drag-lint.json');
  WpWrite(Manifest, WpEncode('{"isolated":true,"indexes":{"outDir":"dbs","sections":[]}}', if pBom then weUtf8Bom else weUtf8NoBom));
  FProj.Put('proj\App.dpr', 'program App;'#10'begin'#10'end.'#10);
  FProj.Put('proj\App.dproj', '<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup></Project>'#10);
  { the dry run says where it would write: never outside the scratch folder }
  var Plan: TRegisterResult:= RegisterProjectSection(FProj.P('engine'), FProj.P('proj\App.dproj'), 'App', False);
  Assert.AreEqual(1, Integer(Length(Plan.Written)), Plan.Message);
  Assert.AreEqual(Manifest.ToLower, Plan.Written[0].ToLower);
  Assert.AreEqual(Ord(roAdded), Ord(RegisterProjectSection(FProj.P('engine'), FProj.P('proj\App.dproj'), 'App', True).Outcome));
  var Now: TBytes:= TFile.ReadAllBytes(Manifest);
  Assert.Contains(TEncoding.UTF8.GetString(Now), 'App.dproj', 'the section was added');
  Assert.AreEqual(pBom, Now[0] = TEncoding.UTF8.GetPreamble[0]);
end;

procedure TDLV290WritePathFormatTest.KeepLineBreaks_RestoresUntouchedLines;
const
  OLD_TEXT = 'a'#10'end;'#13#10'b'#10'c';
begin
  Assert.AreEqual(OLD_TEXT, KeepLineBreaks(OLD_TEXT, 'a'#13#10'end;'#13#10'b'#13#10'c'), 'nothing changed');
  Assert.AreEqual('a'#10'new'#13#10'end;'#13#10'end;'#13#10'b'#10'c', KeepLineBreaks(OLD_TEXT, 'a'#13#10'new'#13#10'end;'#13#10'end;'#13#10'b'#13#10'c'), 'two lines added');
  Assert.AreEqual('a'#10'b'#10'c', KeepLineBreaks(OLD_TEXT, 'a'#13#10'b'#13#10'c'#13#10), 'one line removed, no last line end');
  Assert.AreEqual('a'#10'b'#10, KeepLineBreaks('a'#10, 'a'#13#10'b'), 'an LF file gets LF');
end;

procedure TDLV290WritePathFormatTest.RunNote_HasNoTotalBelowTheDone;
begin
  var M: TIndexRunMark:= Default(TIndexRunMark);
  M.FilesDone := 4616;
  M.FilesTotal:= 134;
  M.TotalIsMin:= True;
  Assert.Contains(IndexRunReason([M]), 'at least 4616 file(s) were done');
  Assert.DoesNotContain(IndexRunReason([M]), '134');
  M.FilesDone:= 100;
  Assert.Contains(IndexRunReason([M]), 'at least 100 of more than 134 file(s) were done');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290WritePathFormatTest);

end.
