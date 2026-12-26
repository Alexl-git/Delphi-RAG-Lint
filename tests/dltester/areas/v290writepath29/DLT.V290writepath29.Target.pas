unit DLT.V290writepath29.Target;

/// <summary>2.9 WRITEPATH29: which file a writing verb edits. A given path is that file; a name that two indexed files bear is
/// refused, naming both, exit code 2, nothing written.</summary>
/// <remarks>Category v290writepath29. Every path test runs for the namesake before and after the unit in the index order.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V290writepath29.Common;

type
  /// <summary>Two units of one name in two folders of one index.</summary>
  [TestFixture]
  [Category('v290writepath29')]
  TDLV290WritePathTargetTest = class
  private
    FFx: TWpFx;
    procedure IsRefused(const pRun: TC4Res);
  public
    [TearDown] procedure TearDown;
    /// <summary>uses-fix edits the unit it was given, never its namesake.</summary>
    /// <param name="pDir">The folder asked for.</param>
    /// <param name="pOther">The namesake's folder.</param>
    [Test]
    [TestCase('namesake sorts after', 'aa,zz')]
    [TestCase('namesake sorts before', 'zz,aa')]
    procedure UsesFix_GivenPathWins(const pDir, pOther: string);
    /// <summary>A file name that exists in the current folder is a path too.</summary>
    /// <param name="pDir">The current folder.</param>
    /// <param name="pOther">The namesake's folder.</param>
    [Test]
    [TestCase('namesake sorts after', 'aa,zz')]
    [TestCase('namesake sorts before', 'zz,aa')]
    procedure UsesFix_FileOfTheCurrentFolderWins(const pDir, pOther: string);
    /// <summary>A bare name that fits two files is refused.</summary>
    [Test] procedure UsesFix_BareNameOfTwoFiles_IsRefused;
    /// <summary>Control: a bare name that fits one file is edited.</summary>
    [Test] procedure UsesFix_BareNameOfOneFile_IsEdited;
    /// <summary>The given file is not in the index, its namesake is: neither is written.</summary>
    /// <param name="pVerb">The verb.</param>
    /// <param name="pIndexed">The folder that is indexed.</param>
    /// <param name="pGiven">The folder asked for.</param>
    [Test]
    [TestCase('uses-fix, namesake first', 'uses-fix,aa,zz')]
    [TestCase('uses-fix, namesake last', 'uses-fix,zz,aa')]
    [TestCase('document, namesake first', 'document,aa,zz')]
    [TestCase('document, namesake last', 'document,zz,aa')]
    [TestCase('lazy-init, namesake first', 'lazy-init,aa,zz')]
    [TestCase('lazy-init, namesake last', 'lazy-init,zz,aa')]
    procedure OnlyTheNamesakeIsIndexed_IsRefused(const pVerb, pIndexed, pGiven: string);
    /// <summary>document --unit edits the unit it was given.</summary>
    /// <param name="pDir">The folder asked for.</param>
    /// <param name="pOther">The namesake's folder.</param>
    [Test]
    [TestCase('namesake sorts after', 'aa,zz')]
    [TestCase('namesake sorts before', 'zz,aa')]
    procedure DocumentUnit_GivenPathWins(const pDir, pOther: string);
    /// <summary>lazy-init takes a path and plans that file.</summary>
    /// <param name="pDir">The folder asked for.</param>
    /// <param name="pOther">The namesake's folder.</param>
    [Test]
    [TestCase('namesake sorts after', 'aa,zz')]
    [TestCase('namesake sorts before', 'zz,aa')]
    procedure LazyInit_GivenPathWins(const pDir, pOther: string);
    /// <summary>A name that two files declare is refused by every verb that takes a name.</summary>
    /// <param name="pCase">The verb with its form.</param>
    [Test]
    [TestCase('document --qname', 'document')]
    [TestCase('document --unit', 'document-unit')]
    [TestCase('safe-delete', 'safe-delete')]
    [TestCase('create-enum-helper', 'create-enum-helper')]
    [TestCase('create-enum-helper, short name', 'create-enum-helper-short')]
    [TestCase('lazy-init', 'lazy-init')]
    [TestCase('narrow-param', 'narrow-param')]
    [TestCase('rename', 'rename')]
    procedure NameOfTwoFiles_IsRefused(const pCase: string);
    /// <summary>Control: with one file of that name in the index the same call edits it.</summary>
    /// <param name="pCase">The verb with its form.</param>
    [Test]
    [TestCase('document --qname', 'document')]
    [TestCase('document --unit', 'document-unit')]
    [TestCase('safe-delete', 'safe-delete')]
    [TestCase('create-enum-helper', 'create-enum-helper')]
    [TestCase('create-enum-helper, short name', 'create-enum-helper-short')]
    procedure NameOfOneFile_IsEdited(const pCase: string);
    /// <summary>exceptions-sync does not choose between two exceptions units.</summary>
    [Test] procedure ExceptionsSync_TwoUnits_IsRefused;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  UNGATED = '--no-compile-gate';
  EXIT_REFUSED = 2;

{ the arguments of one named case, without --db }
function CaseArgs(const pFx: TWpFx; const pCase: string): TArray<string>;
begin
  if pCase = 'document' then Exit(TArray<string>.Create('document', '--qname', 'DupU.TFoo.Sum', '--apply'));
  if pCase = 'document-unit' then Exit(TArray<string>.Create('document', '--unit', 'DupU.pas', '--apply'));
  if pCase = 'safe-delete' then Exit(TArray<string>.Create('safe-delete', '--name', 'DupU.TFoo.Dead', '--apply', UNGATED));
  if pCase = 'create-enum-helper' then Exit(TArray<string>.Create('create-enum-helper', '--qname', 'DupU.TColorKind', '--apply', UNGATED));
  if pCase = 'create-enum-helper-short' then Exit(TArray<string>.Create('create-enum-helper', '--qname', 'TColorKind', '--apply', UNGATED));
  if pCase = 'lazy-init' then Exit(TArray<string>.Create('lazy-init', '--unit', 'DupU', '--library-db', 'none'));
  if pCase = 'narrow-param' then Exit(TArray<string>.Create('narrow-param', '--routine', 'DupU.TakeIt', '--param', 'pList', '--library-db', 'none'));
  Result:= TArray<string>.Create('rename', '--kind', 'symbol', '--name', 'DupU.TFoo.Sum', '--to', 'Total', '--apply', '--library-db', 'none', '--project', pFx.P('src\aa\P.dproj'));
end;

procedure TDLV290WritePathTargetTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290WritePathTargetTest.IsRefused(const pRun: TC4Res);
begin
  Assert.AreEqual(EXIT_REFUSED, pRun.Code, pRun.Out);
  Assert.IsTrue(FFx.Untouched('aa') and FFx.Untouched('zz'), 'no file is written');
end;

procedure TDLV290WritePathTargetTest.UsesFix_GivenPathWins(const pDir, pOther: string);
begin
  FFx:= TWpFx.Create('wpuf', weUtf8Bom, 'aa,zz');
  var R: TC4Res:= FFx.Run(['uses-fix', FFx.DupU(pDir), '--project', FFx.P('src\' + pDir + '\P.dproj'), '--platform', 'win64', '--library-db', 'none', '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(FFx.Untouched(pOther), 'the namesake is not written: ' + R.Out);
  Assert.AreEqual('HelpU,<CRLF>', FFx.LostLines(pDir), 'the entry that moves is the one lost line');
end;

procedure TDLV290WritePathTargetTest.UsesFix_FileOfTheCurrentFolderWins(const pDir, pOther: string);
begin
  FFx:= TWpFx.Create('wpufcwd', weAnsi, 'aa,zz');
  var R: TC4Res:= FFx.RunFrom(pDir, ['uses-fix', 'DupU.pas', '--project', FFx.P('src\' + pDir + '\P.dproj'), '--platform', 'win64', '--library-db', 'none', '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(FFx.Untouched(pOther), 'the namesake is not written: ' + R.Out);
  Assert.IsFalse(FFx.Untouched(pDir), 'the given file is: ' + R.Out);
end;

procedure TDLV290WritePathTargetTest.UsesFix_BareNameOfTwoFiles_IsRefused;
begin
  FFx:= TWpFx.Create('wpufbare', weUtf8Bom, 'aa,zz');
  var R: TC4Res:= FFx.Run(['uses-fix', 'DupU', '--project', FFx.P('src\aa\P.dproj'), '--platform', 'win64', '--library-db', 'none', '--apply']);
  IsRefused(R);
  Assert.IsTrue(ContainsText(R.Out, FFx.DupU('aa')) and ContainsText(R.Out, FFx.DupU('zz')), 'both files are named: ' + R.Out);
end;

procedure TDLV290WritePathTargetTest.UsesFix_BareNameOfOneFile_IsEdited;
begin
  FFx:= TWpFx.Create('wpufone', weUtf8Bom, 'zz');
  var R: TC4Res:= FFx.Run(['uses-fix', 'DupU', '--project', FFx.P('src\zz\P.dproj'), '--platform', 'win64', '--library-db', 'none', '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('HelpU,<CRLF>', FFx.LostLines('zz'));
end;

procedure TDLV290WritePathTargetTest.OnlyTheNamesakeIsIndexed_IsRefused(const pVerb, pIndexed, pGiven: string);
begin
  FFx:= TWpFx.Create('wpone', weUtf8Bom, pIndexed, True);
  var Args: TArray<string>;
  if pVerb = 'uses-fix' then Args:= TArray<string>.Create('uses-fix', FFx.DupU(pGiven), '--project', FFx.P('src\' + pGiven + '\P.dproj'), '--platform', 'win64', '--library-db', 'none', '--apply')
  else if pVerb = 'document' then Args:= TArray<string>.Create('document', '--unit', FFx.DupU(pGiven), '--apply')
  else Args:= TArray<string>.Create('lazy-init', '--unit', FFx.DupU(pGiven), '--library-db', 'none');
  var R: TC4Res:= FFx.Run(Args);
  IsRefused(R);
  Assert.IsTrue(ContainsText(R.Out, FFx.DupU(pIndexed)), 'the namesake is named: ' + R.Out);
end;

procedure TDLV290WritePathTargetTest.DocumentUnit_GivenPathWins(const pDir, pOther: string);
begin
  FFx:= TWpFx.Create('wpdoc', weUtf8Bom, 'aa,zz', True);
  var R: TC4Res:= FFx.Run(['document', '--unit', FFx.DupU(pDir), '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(FFx.Untouched(pOther), 'the namesake is not written: ' + R.Out);
  Assert.IsFalse(FFx.Untouched(pDir), 'the given file is: ' + R.Out);
end;

procedure TDLV290WritePathTargetTest.LazyInit_GivenPathWins(const pDir, pOther: string);
begin
  FFx:= TWpFx.Create('wplazy', weUtf8Bom, 'aa,zz');
  var R: TC4Res:= FFx.Run(['lazy-init', '--unit', FFx.DupU(pDir), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, FFx.DupU(pDir));
  Assert.DoesNotContain(R.Out, FFx.DupU(pOther));
end;

procedure TDLV290WritePathTargetTest.NameOfTwoFiles_IsRefused(const pCase: string);
begin
  FFx:= TWpFx.Create('wpname', weUtf8Bom, 'aa,zz');
  var R: TC4Res:= FFx.Run(CaseArgs(FFx, pCase));
  IsRefused(R);
  Assert.IsTrue(ContainsText(R.Out, 'src\aa\DupU.pas') and ContainsText(R.Out, 'src\zz\DupU.pas'), 'both files are named: ' + R.Out);
end;

procedure TDLV290WritePathTargetTest.NameOfOneFile_IsEdited(const pCase: string);
begin
  FFx:= TWpFx.Create('wpnameone', weUtf8Bom, 'aa');
  var R: TC4Res:= FFx.Run(CaseArgs(FFx, pCase));
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsFalse(FFx.Untouched('aa'), 'the one file is written: ' + R.Out);
  Assert.IsTrue(FFx.Untouched('zz'), 'the file that is not indexed is not');
end;

procedure TDLV290WritePathTargetTest.ExceptionsSync_TwoUnits_IsRefused;
const
  EXC_UNIT = 'unit uExceptionDefinitions;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
begin
  FFx:= TWpFx.Create('wpexc', weUtf8Bom, 'aa,zz');
  var Text: TBytes:= WpEncode(EXC_UNIT, weAnsi);
  WpWrite(FFx.P('src\aa\uExceptionDefinitions.pas'), Text);
  WpWrite(FFx.P('src\zz\uExceptionDefinitions.pas'), Text);
  WpWrite(FFx.P('src\Raiser.pas'), WpEncode('unit Raiser;'#13#10'interface'#13#10'procedure Go;'#13#10'implementation'#13#10'uses System.SysUtils;'#13#10 +
    'procedure Go;'#13#10'begin'#13#10'  raise Exception.Create(''Order total is negative'');'#13#10'end;'#13#10'end.'#13#10, weAnsi));
  WpWrite(FFx.P('drag-lint-lint.json'), WpEncode('{"exceptions":{}}', weAnsi));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--library-db', 'none']).Code);
  var R: TC4Res:= FFx.Run(['exceptions-sync', '--apply', '--library-db', 'none', '--config', FFx.P('drag-lint-lint.json')]);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.IsTrue(ContainsText(R.Out, 'aa\uExceptionDefinitions.pas') and ContainsText(R.Out, 'zz\uExceptionDefinitions.pas'), 'both units are named: ' + R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290WritePathTargetTest);

end.
