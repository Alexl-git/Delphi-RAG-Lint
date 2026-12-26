unit DLT.V169renamefix.Target;

/// <summary>1.69 RENAME-FIX: Rename acts on the symbol under the caret, or refuses. Covers typeat's `resolved` for a
/// member declared by several classes of one unit, typeat's `rename_target` / `rename_refusal`, the LSP rename on an
/// unbound token, the plugin's pre-fill of the Symbol field, and the --library-db the plugin passes.</summary>
/// <remarks>Fixture tests\fixtures\v169\rename_fix: TRfA and TRfB of RfMain share FLink, FCount, DoIt and Count. RfX.pas
/// is left out of the index on purpose: typeat answers a parameter there with its TYPE (hover wants that), which is
/// what the Rename dialog used to pre-fill. Category v169renamefix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The symbol Rename gets for a position.</summary>
  [TestFixture]
  [Category('v169renamefix')]
  TDLV169RenameFixTargetTest = class
  strict private
    FFx: TC4Fx;
    FIndexExit: Integer;
    function Ask(const pFile, pLineText, pToken, pField: string; pNth: Integer = 1; pAfterToken: Boolean = False): string;
    function Resolved(const pLineText, pToken: string; pNth: Integer = 1): string;
    function Target(const pLineText, pToken: string; pNth: Integer = 1): string;
    function RunLine(const pCmdLine: string): string;
  public
    /// <summary>Indexes RfMain + RfOther (and a one-unit library index), once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Finding 1: a member's own declaration resolves to the class that declares it, not to the first class of the unit.</summary>
    [Test] procedure T1_DeclarationResolvesToItsOwnClass;
    /// <summary>Finding 1: `FLink.DoIt` inside TRfB uses TRfB.FLink's type, not TRfA.FLink's.</summary>
    [Test] procedure T2_ReceiverFieldOfTheEnclosingClass;
    /// <summary>rename_target at declarations, implementation headers and use sites, the caret after the last letter included.</summary>
    [Test] procedure T3_TargetIsTheSymbolUnderTheCaret;
    /// <summary>Finding 1: a parameter in the interface, in the implementation header and in the body is the parameter.</summary>
    [Test] procedure T4_ParameterIsItself;
    /// <summary>A file that is not indexed: `resolved` stays the parameter's type (hover), rename_target is empty with a reason.</summary>
    [Test] procedure T5_UnindexedParameterIsNeverItsType;
    /// <summary>A parameter whose qualified name an overload's parameter shares is refused; the overloaded method itself is not.</summary>
    [Test] procedure T6_OverloadParameterIsRefused;
    /// <summary>An unbound receiver, a library type and a blank are refused with a reason.</summary>
    [Test] procedure T7_UnboundIsRefused;
    /// <summary>LSP rename and prepareRename on an unbound `Missing.DoIt` refuse; on TRfB's DoIt they edit TRfB's only.</summary>
    [Test] procedure T8_LspNeverRenamesAGuess;
    /// <summary>prepareRename answers the range of the name for a caret on it and also for one right behind its last letter.</summary>
    [Test] procedure T8b_CaretBehindTheName;
    /// <summary>One column further, behind the semicolon at the end of the line, the caret names nothing: typeat, prepareRename and rename agree.</summary>
    [Test] procedure T8c_CaretBehindTheSemicolon;
    /// <summary>The bare name the dialog falls back to changes nothing: the rename verb finds no symbol and lists candidates.</summary>
    [Test] procedure T9_BareNameRenamesNothing;
    /// <summary>Finding 2: the dialog's own Apply command line, run as built, is refused [no-library] without a library
    /// and gets past the proof (to the missing project) with one.</summary>
    [Test] procedure L1_ApplyCommandCarriesTheLibrary;
    /// <summary>Finding 2: the dialog hands the library it was given to the dry run and the apply, and InvokeRename hands it DLLibraryDb.</summary>
    [Test] procedure L2_DialogIsGivenTheLibrary;
    /// <summary>The pre-fill: a certain target, no target, another token on disk, no answer.</summary>
    [Test] procedure P1_PrefillIsCertainOrBare;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DragLint.Plugin.RefactorForm;

const
  MAIN = 'src\RfMain.pas';
  LOOSE = 'loose\RfX.pas';
  F_RESOLVED = 'resolved';
  F_TARGET = 'rename_target';
  F_REFUSAL = 'rename_refusal';
  LINE_DECL = 'procedure DoIt;';
  LINE_COUNT = 'property Count: Integer read FCount write FCount;';
  SECOND_CLASS = 2;   // TRfB's is the second line with that text
  ID_FIRST = 11;      // TT4fRpc.LspSession numbers the requests from 11
  ID_SECOND = 12;
  ID_THIRD = 13;

{ TDLV169RenameFixTargetTest }

procedure TDLV169RenameFixTargetTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169renamefix');
  var Src: string:= TDLPaths.Repo('tests\fixtures\v169\rename_fix');
  FFx.Put(MAIN, TFile.ReadAllText(TPath.Combine(Src, 'RfMain.pas')));
  FFx.Put('src\RfOther.pas', TFile.ReadAllText(TPath.Combine(Src, 'RfOther.pas')));
  FFx.Put(LOOSE, TFile.ReadAllText(TPath.Combine(Src, 'RfX.pas')));
  FFx.Put('lib\RfLib.pas', 'unit RfLib;'#13#10'interface'#13#10'type'#13#10'  TRfLibThing = class'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10);
  FIndexExit:= TT3.Go(FFx, ['index', FFx.P('lib'), '--db', FFx.P('lib.sqlite'), '--library-db', 'none']).ExitCode;
  FIndexExit:= FIndexExit + TT3.Go(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none']).ExitCode;
end;

procedure TDLV169RenameFixTargetTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

/// <summary>One field of typeat's JSON for the pNth line holding pLineText, at the last pToken of it.</summary>
function TDLV169RenameFixTargetTest.Ask(const pFile, pLineText, pToken, pField: string; pNth: Integer; pAfterToken: Boolean): string;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(FFx.P(pFile));
  var Seen: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
  begin
    if not Lines[I].Contains(pLineText) then Continue;
    Inc(Seen);
    if Seen < pNth then Continue;
    var Hits: TMatchCollection:= TRegEx.Matches(Lines[I], '\b' + pToken + '\b');
    if Hits.Count = 0 then Break;
    var Col: Integer:= Hits[Hits.Count - 1].Index;
    if pAfterToken then Inc(Col, pToken.Length);
    var Ran: string:= TT3.Go(FFx, ['typeat', Format('%s:%d:%d', [FFx.P(pFile), I + 1, Col]), '--db', FFx.Db, '--format', 'json']).Both;
    var Obj: TJSONValue:= TJSONObject.ParseJSONValue(Ran.Substring(Ran.IndexOf('{'), Ran.LastIndexOf('}') - Ran.IndexOf('{') + 1));
    try
      if Obj is not TJSONObject then Exit('<not JSON> ' + Ran);
      Exit(Obj.GetValue<string>(pField, '<no field ' + pField + '>'));
    finally
      Obj.Free;
    end;
  end;
  Result:= '<no such place> ' + pLineText;
end;

function TDLV169RenameFixTargetTest.Resolved(const pLineText, pToken: string; pNth: Integer): string;
begin
  Result:= Ask(MAIN, pLineText, pToken, F_RESOLVED, pNth);
end;

function TDLV169RenameFixTargetTest.Target(const pLineText, pToken: string; pNth: Integer): string;
begin
  Result:= Ask(MAIN, pLineText, pToken, F_TARGET, pNth);
end;

/// <summary>Runs a command line of the plugin (exe first, every value quoted) and returns stdout + stderr.</summary>
function TDLV169RenameFixTargetTest.RunLine(const pCmdLine: string): string;
begin
  var Words: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(pCmdLine, '"([^"]*)"|(\S+)') do
    Words:= Words + [M.Value.Trim(['"'])];
  Result:= TDLProcess.Run(Words[0], Copy(Words, 1), FFx.Work).Both;
end;

procedure TDLV169RenameFixTargetTest.T1_DeclarationResolvesToItsOwnClass;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit codes');
  Assert.AreEqual('RfMain.TRfA.DoIt', Resolved(LINE_DECL, 'DoIt'), 'control: the first class');
  Assert.AreEqual('RfMain.TRfB.DoIt', Resolved(LINE_DECL, 'DoIt', SECOND_CLASS), 'method');
  Assert.AreEqual('RfMain.TRfB.FLink', Resolved('FLink: TRfA;', 'FLink'), 'field');
  Assert.AreEqual('RfMain.TRfB.FCount', Resolved('FCount: Integer;', 'FCount', SECOND_CLASS), 'second field');
  Assert.AreEqual('RfMain.TRfB.Count', Resolved(LINE_COUNT, 'Count', SECOND_CLASS), 'property');
end;

procedure TDLV169RenameFixTargetTest.T2_ReceiverFieldOfTheEnclosingClass;
begin
  Assert.AreEqual('RfMain.TRfA.DoIt', Resolved('  FLink.DoIt;', 'DoIt'), 'TRfB.FLink is a TRfA');
  Assert.AreEqual('RfMain.TRfA.DoIt', Resolved('  Local.DoIt;', 'DoIt'), 'control: a local receiver');
  Assert.AreEqual('RfMain.TRfB.DoIt', Resolved('  B.DoIt;', 'DoIt'), 'control: a parameter receiver');
end;

procedure TDLV169RenameFixTargetTest.T3_TargetIsTheSymbolUnderTheCaret;
begin
  Assert.AreEqual('RfMain.TRfA.DoIt', Target(LINE_DECL, 'DoIt'), 'first declaration');
  Assert.AreEqual('RfMain.TRfB.DoIt', Target(LINE_DECL, 'DoIt', SECOND_CLASS), 'second declaration');
  Assert.AreEqual('RfMain.TRfB.DoIt', Ask(MAIN, LINE_DECL, 'DoIt', F_TARGET, SECOND_CLASS, True), 'the caret after the last letter');
  Assert.AreEqual('RfMain.TRfB.FCount', Target('FCount: Integer;', 'FCount', SECOND_CLASS), 'field');
  Assert.AreEqual('RfMain.TRfB.DoIt', Target('procedure TRfB.DoIt;', 'DoIt'), 'implementation header: the method');
  Assert.AreEqual('RfMain.TRfB', Target('procedure TRfB.DoIt;', 'TRfB'), 'implementation header: the class');
  Assert.AreEqual('RfMain.TRfA.DoIt', Target('  FLink.DoIt;', 'DoIt'), 'use through a field');
  Assert.AreEqual('RfMain.TRfB.DoIt', Target('  Self.DoIt;', 'DoIt'), 'use through Self');
  Assert.AreEqual('RfMain.TRfB.FCount', Target(LINE_COUNT, 'FCount', SECOND_CLASS), 'property accessor');
  Assert.AreEqual('RfMain.TRfB.Use.Local', Target('  Local: TRfA;', 'Local'), 'local variable');
end;

procedure TDLV169RenameFixTargetTest.T4_ParameterIsItself;
begin
  Assert.AreEqual('RfMain.Take.A', Target('procedure Take(const A: IRfB);', 'A'), 'interface');
  Assert.AreEqual('RfMain.Take.A', Target('procedure Take(const A: IRfB);', 'A', SECOND_CLASS), 'implementation header');
  Assert.AreEqual('RfMain.Take.A', Target('  A.Ping;', 'A'), 'body');
  Assert.AreEqual('RfMain.Take2.B', Target('procedure Take2(const A: IRfB; B: TRfB);', 'B', SECOND_CLASS), 'second group');
end;

procedure TDLV169RenameFixTargetTest.T5_UnindexedParameterIsNeverItsType;
begin
  Assert.AreEqual('RfMain.IRfB', Ask(LOOSE, 'const Second: IRfB;', 'Second', F_RESOLVED), 'control: hover still gets the type');
  Assert.AreEqual('', Ask(LOOSE, 'const Second: IRfB;', 'Second', F_TARGET), 'no target');
  Assert.Contains(Ask(LOOSE, 'const Second: IRfB;', 'Second', F_REFUSAL), 'not in the project index');
end;

procedure TDLV169RenameFixTargetTest.T6_OverloadParameterIsRefused;
begin
  Assert.AreEqual('', Target('procedure Over(X: string); overload;', 'X'), 'the declaration');
  Assert.AreEqual('', Target('  FCount := Length(X);', 'X'), 'the body');
  Assert.Contains(Ask(MAIN, '  FCount := Length(X);', 'X', F_REFUSAL), 'names 2 different parameters');
  Assert.AreEqual('RfMain.TRfA.Over', Target('procedure Over(X: string); overload;', 'Over'), 'the method: its overloads rename together');
end;

procedure TDLV169RenameFixTargetTest.T7_UnboundIsRefused;
begin
  Assert.AreEqual('', Target('  Missing.DoIt;', 'DoIt'), 'unbound receiver');
  Assert.Contains(Ask(MAIN, '  Missing.DoIt;', 'DoIt', F_REFUSAL), 'does not say which "DoIt"');
  Assert.AreEqual('', Target('FCount: Integer;', 'Integer'), 'library type');
  Assert.AreEqual('', Target('procedure TRfB.Use;', 'procedure'), 'keyword');
end;

procedure TDLV169RenameFixTargetTest.T8_LspNeverRenamesAGuess;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(FFx.P(MAIN));
  var Uri: string:= 'file:///' + FFx.P(MAIN).Replace('\', '/');
  var Missing: Integer:= -1;
  var Own: Integer:= -1;
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains('Missing.DoIt') then Missing:= I
    else if Lines[I].Contains('Self.DoIt') then Own:= I;
  var At: string:= TT4fRpc.PosParams(Uri, Missing, Lines[Missing].IndexOf('DoIt') + 1);
  var AtOwn: string:= TT4fRpc.PosParams(Uri, Own, Lines[Own].IndexOf('DoIt') + 1);
  const NEW_NAME = ',"newName":"RunIt"}';
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, FFx.Work, TT4fDb.Guard(FFx.Db),
    [TT4fLspReq.Req('textDocument/prepareRename', At),
     TT4fLspReq.Req('textDocument/rename', At.Substring(0, At.Length - 1) + NEW_NAME),
     TT4fLspReq.Req('textDocument/prepareRename', AtOwn)], []);
  try
    Assert.IsTrue(R.IsNullResult(ID_FIRST), 'prepareRename on an unbound token answers null');
    Assert.IsNotNull(R.ErrorOf(ID_SECOND), 'rename on an unbound token is an error');
    Assert.Contains(R.ErrorOf(ID_SECOND).ToJSON, 'does not say which');
    Assert.IsFalse(R.IsNullResult(ID_THIRD), 'control: a bound token can be renamed');
  finally
    R.Free;
  end;
end;

procedure TDLV169RenameFixTargetTest.T8b_CaretBehindTheName;
const
  NAME = 'DoIt';
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(FFx.P(MAIN));
  var Uri: string:= 'file:///' + FFx.P(MAIN).Replace('\', '/');
  var Own: Integer:= 0;
  while not Lines[Own].Contains('Self.' + NAME) do
    Inc(Own);
  var At: Integer:= Lines[Own].IndexOf(NAME);
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, FFx.Work, TT4fDb.Guard(FFx.Db),
    [TT4fLspReq.Req('textDocument/prepareRename', TT4fRpc.PosParams(Uri, Own, At)),
     TT4fLspReq.Req('textDocument/prepareRename', TT4fRpc.PosParams(Uri, Own, At + NAME.Length))], []);
  try
    for var Id: Integer in [ID_FIRST, ID_SECOND] do
    begin
      Assert.AreEqual(At, R.ResultOf(Id).GetValue<Integer>('range.start.character'), Format('start, request %d', [Id]));
      Assert.AreEqual(At + NAME.Length, R.ResultOf(Id).GetValue<Integer>('range.end.character'), Format('end, request %d', [Id]));
    end;
  finally
    R.Free;
  end;
end;

procedure TDLV169RenameFixTargetTest.T8c_CaretBehindTheSemicolon;
const
  CALL = 'Self.DoIt;';
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(FFx.P(MAIN));
  var Own: Integer:= 0;
  while not Lines[Own].EndsWith(CALL) do
    Inc(Own);
  var Behind: Integer:= Lines[Own].Length;
  var At: string:= TT4fRpc.PosParams('file:///' + FFx.P(MAIN).Replace('\', '/'), Own, Behind);
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TS2.Exe, FFx.Work, TT4fDb.Guard(FFx.Db),
    [TT4fLspReq.Req('textDocument/prepareRename', At),
     TT4fLspReq.Req('textDocument/rename', At.Substring(0, At.Length - 1) + ',"newName":"RunIt"}')], []);
  try
    Assert.IsTrue(R.IsNullResult(ID_FIRST), 'prepareRename');
    Assert.IsNotNull(R.ErrorOf(ID_SECOND), 'rename');
    Assert.Contains(R.ErrorOf(ID_SECOND).ToJSON, 'no identifier at this position');
  finally
    R.Free;
  end;
  var Ran: string:= TT3.Go(FFx, ['typeat', Format('%s:%d:%d', [FFx.P(MAIN), Own + 1, Behind + 1]), '--db', FFx.Db, '--format', 'json']).Both;
  Assert.Contains(Ran, 'no identifier at this position', 'typeat');
end;

procedure TDLV169RenameFixTargetTest.T9_BareNameRenamesNothing;
begin
  var Ran: string:= RunLine(DLRenameCmdLine(TT3.Exe, 'DoIt', 'RunIt', FFx.Db, FFx.P(MAIN), True, True));
  Assert.Contains(Ran, 'No edits computed for DoIt');
  Assert.Contains(Ran, 'RfMain.TRfB.DoIt');
end;

procedure TDLV169RenameFixTargetTest.L1_ApplyCommandCarriesTheLibrary;
begin
  var Ran: string:= RunLine(DLRenameCmdLine(TT3.Exe, 'RfMain.TRfB.Use', 'UseRenamed', FFx.Db, FFx.P(MAIN), False, True));
  Assert.Contains(Ran, 'refused [no-library]', 'control: a write without the library is refused');
  Ran:= RunLine(DLRenameCmdLine(TT3.Exe, 'RfMain.TRfB.Use', 'UseRenamed', FFx.Db, FFx.P(MAIN), False, True, FFx.P('lib.sqlite')));
  Assert.DoesNotContain(Ran, 'no-library');
  Assert.Contains(Ran, 'refused [no-project]', 'the proof passed; only the compile gate''s project is missing here');
end;

procedure TDLV169RenameFixTargetTest.L2_DialogIsGivenTheLibrary;
begin
  var Plugin: string:= TDLPaths.Repo('src\delphi-plugin');
  var FormSrc: string:= TFile.ReadAllText(TPath.Combine(Plugin, 'DragLint.Plugin.RefactorForm.pas'));
  var EditorSrc: string:= TFile.ReadAllText(TPath.Combine(Plugin, 'DragLint.Plugin.Editor.pas'));
  { 2.1 F05: the dialog is the shared one; the library reaches the preview (and the apply_cmd built from it) as --library-db }
  Assert.Contains(FormSrc, 'BuildRenameSpec(AExePath, ASuggestedQName, ASuggestedNewName, AProjectDb, AFromFile, ALibraryDb)');
  Assert.Contains(FormSrc, '[''--library-db'', pLibraryDb]');
  Assert.IsTrue(TRegEx.IsMatch(EditorSrc, '(?s)procedure RenameAtCaret;.{0,900}LibraryDb:= DLLibraryDb;.{0,2200}RenameDialog\(QName, ProjDb, ExePath, Bare, FileName, LibraryDb, Notice\)')
    and EditorSrc.Contains('ShowRefactorDialog(pQName, pDb, pExe, pBare, pFile, pLibraryDb, pNotice, BufferIsModified)'),
    'RenameAtCaret resolves the library as the other commands do and passes it on');
  { 2.9: the menu handler waits for an open index job, then runs that routine }
  Assert.IsTrue(TRegEx.IsMatch(EditorSrc, '(?s)procedure InvokeRename\(Sender: TObject\);.{0,600}\bRenameAtCaret;'), 'the menu handler runs RenameAtCaret');
end;

procedure TDLV169RenameFixTargetTest.P1_PrefillIsCertainOrBare;
begin
  var Notice: string;
  Assert.AreEqual('U.TB.DoIt', DLRenamePrefill('{"token":"DoIt","resolved":"U.TA.DoIt","rename_target":"U.TB.DoIt","rename_refusal":""}', 'DoIt', Notice), 'rename_target, not resolved');
  Assert.AreEqual('', Notice, 'nothing to say about a certain target');
  Assert.AreEqual('A', DLRenamePrefill('{"token":"A","resolved":"U.IRfB","rename_target":"","rename_refusal":"because"}', 'A', Notice), 'the bare name, never the type');
  Assert.Contains(Notice, 'because');
  Assert.AreEqual('Foo', DLRenamePrefill('{"token":"Bar","rename_target":"U.Bar","rename_refusal":""}', 'Foo', Notice), 'the saved file holds another word here');
  Assert.Contains(Notice, 'save the file');
  Assert.AreEqual('Foo', DLRenamePrefill('', 'Foo', Notice), 'no answer');
  Assert.AreNotEqual('', Notice, 'and the dialog says so');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169RenameFixTargetTest);

end.
