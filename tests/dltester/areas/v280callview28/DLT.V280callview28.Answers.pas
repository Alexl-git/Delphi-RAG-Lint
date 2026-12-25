unit DLT.V280callview28.Answers;

/// <summary>What `drag-lint lsp` answers to the four requests of the callers view (draglint/callView, callViewLevel, callViewUses,
/// callViewReach).</summary>
/// <remarks>One small project, indexed once against a library of its own; every case is one scripted session on it.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4f.Common;

type
  /// <summary>The answers of the engine.</summary>
  [TestFixture]
  [Category('v280callview28')]
  TDLTV280CallView28AnswersTest = class
  strict private
    FFx: TC4Fx;
    FAnswer: TT4fRpcResult;
    function Ask(const pMethod, pParams: string): TJSONValue;
    function AskAt(const pFile, pLineText, pWord: string): TJSONValue;
    function AskRow(const pMethod, pName, pMore: string): TJSONValue;
  public
    /// <summary>Indexes the library, then the project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frees the last answer.</summary>
    [TearDown] procedure TearDown;
    /// <summary>In a body: the routine around the cursor, its callers once each with their number of places, its callees in source
    /// order with the place of their body.</summary>
    [Test] procedure Blank_IsTheRoutineAround;
    /// <summary>A called name means the called routine, not the one around it.</summary>
    [Test] procedure Call_IsTheCalledRoutine;
    /// <summary>On an operator, a blank between two names or the dot of a call the position names nothing: the routine around.</summary>
    [Test] procedure BetweenNames_IsTheRoutineAround;
    /// <summary>A local variable and a parameter mean the routine they are in.</summary>
    [Test] procedure Local_IsTheRoutineAround;
    /// <summary>A call through an interface is a caller of the implementing method and says through what.</summary>
    [Test] procedure Interface_CallerSaysVia;
    /// <summary>A form event is a caller of its handler and opens the line of the form file.</summary>
    [Test] procedure FormEvent_IsACaller;
    /// <summary>A variable's callers are its readers and writers, and it calls nothing.</summary>
    [Test] procedure Variable_ReadsAndWrites;
    /// <summary>No caller is an answer with total 0, state found.</summary>
    [Test] procedure Nobody_IsFoundWithNoCaller;
    /// <summary>A file no index holds is "no-index" or "not-indexed", never "no caller".</summary>
    [Test] procedure UnknownFile_IsNotIndexed;
    /// <summary>Outside every routine, on a blank: none.</summary>
    [Test] procedure Outside_IsNone;
    /// <summary>A name two routines carry gives both, and no callers.</summary>
    [Test] procedure Name_TwoSymbolsAreCandidates;
    /// <summary>A name one routine carries is that routine; one nobody carries is none.</summary>
    [Test] procedure Name_OneSymbolOrNone;
    /// <summary>A library routine: the project's callers of it, and the place of its declaration in the library.</summary>
    [Test] procedure Library_ProjectCallers;
    /// <summary>One level up from a caller, and one level down.</summary>
    [Test] procedure Level_BothWays;
    /// <summary>A row the index no longer knows is "gone", not empty.</summary>
    [Test] procedure Level_GoneRow;
    /// <summary>Every place the symbol is named at.</summary>
    [Test] procedure Uses_EveryPlace;
    /// <summary>The event and the test that reach a routine through others, with the calls between.</summary>
    [Test] procedure Reach_EventAndTest;
    /// <summary>A file edited after the index was built says so; one changed file is counted.</summary>
    [Test] procedure Changed_FileIsSaid;
    /// <summary>Text the editor has not saved says so; the same text does not.</summary>
    [Test] procedure Unsaved_TextIsSaid;
    /// <summary>An index of an older drag-lint lacks links: "no caller" there is no proof.</summary>
    [Test] procedure OlderIndex_IsSaid;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4fs1.Common,
  DLT.T4fs1.Sqlite;

const
  ID = T4F_LSP_ID_FIRST;
  LIB = 'unit uLib;'#10'interface'#10'procedure LibBeep(Count: Integer);'#10'implementation'#10'procedure LibBeep(Count: Integer);'#10'begin'#10'end;'#10
    + 'end.'#10;
  CORE = 'unit uCore;'#10'interface'#10'uses uLib;'#10'type'#10'  IShape = interface'#10'    procedure Draw;'#10'  end;'#10
    + '  TCircle = class(TInterfacedObject, IShape)'#10'    procedure Draw;'#10'  end;'#10
    + '  TLeft = class'#10'    procedure Same;'#10'  end;'#10'  TRight = class'#10'    procedure Same;'#10'  end;'#10
    + 'var Total: Integer;'#10'procedure Low(Factor: Integer);'#10'procedure Middle;'#10'procedure Alone;'#10'procedure Paint(const S: IShape);'#10
    + 'implementation'#10
    + 'procedure TCircle.Draw;'#10'begin'#10'  Low(1); // circle'#10'end;'#10
    + 'procedure TLeft.Same;'#10'begin'#10'end;'#10'procedure TRight.Same;'#10'begin'#10'end;'#10
    + 'procedure Low(Factor: Integer);'#10'var'#10'  Mine: Integer;'#10'begin'#10'  Mine := Factor;'#10'  Total := Mine;'#10'end;'#10
    + 'procedure Middle;'#10'begin'#10'  LibBeep(Total);'#10'  Low(2);'#10'  Low(3);'#10'  Alone;'#10'end;'#10
    + 'procedure Alone;'#10'begin'#10'  // nothing here'#10'end;'#10
    + 'procedure Paint(const S: IShape);'#10'begin'#10'  S.Draw;'#10'end;'#10'end.'#10;
  FORM = 'unit uForm;'#10'interface'#10'type'#10'  TForm = class'#10'  end;'#10'  TMain = class(TForm)'#10'    procedure GoClick(Sender: TObject);'#10
    + '    procedure Nobody;'#10'  end;'#10'implementation'#10'uses uCore;'#10
    + 'procedure TMain.GoClick(Sender: TObject);'#10'begin'#10'  Middle;'#10'end;'#10'procedure TMain.Nobody;'#10'begin'#10'  with Ghost do Nobody;'#10'end;'#10'end.'#10;
  FORM_DFM = 'object Main: TMain'#10'  object btnGo: TButton'#10'    Caption = ''Go'''#10'    OnClick = GoClick'#10'  end'#10'end'#10;
  TESTS = 'unit uTests;'#10'interface'#10'type'#10'  [TestFixture]'#10'  TCoreTest = class'#10'  public'#10'    [Test]'#10
    + '    procedure MiddleWorks;'#10'  end;'#10'implementation'#10'uses uCore;'#10'procedure TCoreTest.MiddleWorks;'#10'begin'#10'  Middle;'#10'end;'#10
    + 'end.'#10;
  APP = 'program App;'#10'uses uCore in ''uCore.pas'', uForm in ''uForm.pas'', uTests in ''uTests.pas'';'#10'begin'#10'end.'#10;
  VIEW = 'draglint/callView';
  LEVEL = 'draglint/callViewLevel';
  USES_OF = 'draglint/callViewUses';
  REACH = 'draglint/callViewReach';

{ 'name how sites;...' of a list }
function RowsOf(const pAnswer: TJSONValue; const pList: string): string;
begin
  var Rows:= pAnswer.FindValue(if pList = '' then 'rows' else pList + '.rows');
  if not Assigned(Rows) then
    Exit('<no list>');
  var Texts: TArray<string>:= nil;
  for var Row in TJSONArray(Rows) do
    Texts:= Texts + [Format('%s %s %s;', [Row.GetValue<string>('name'), Row.GetValue<string>('how'), Row.GetValue<string>('sites')])];
  Result:= string.Join('', Texts);
end;

function TDLTV280CallView28AnswersTest.Ask(const pMethod, pParams: string): TJSONValue;
begin
  FreeAndNil(FAnswer);
  FAnswer:= TT4fRpc.LspSession(TDLPaths.EngineExe, FFx.Work, FFx.Db, [TT4fLspReq.Req(pMethod, pParams)], ['--db', FFx.P('library-Win64-D13.sqlite')]);
  Result:= FAnswer.ResultOf(ID);
  Assert.IsNotNull(Result, pMethod + ' was not answered');
end;

function TDLTV280CallView28AnswersTest.AskAt(const pFile, pLineText, pWord: string): TJSONValue;
begin
  var Text:= FFx.Text(pFile);
  var Line:= TT4s1.Line0(Text, pLineText);
  Assert.IsTrue(Line >= 0, 'fixture line: ' + pLineText);
  var Col:= if pWord = '' then 0 else TT4s1.LineAt(Text, Line).IndexOf(pWord);
  Result:= Ask(VIEW, Format('{"file":%s,"line":%d,"character":%d}', [TT4fRpc.JStr(FFx.P(pFile)), Line, Col]));
end;

function TDLTV280CallView28AnswersTest.AskRow(const pMethod, pName, pMore: string): TJSONValue;
begin
  Result:= Ask(pMethod, Format('{"file":%s,"db":%s,"id":0,"name":"%s"%s}', [TT4fRpc.JStr(FFx.P('src\uCore.pas')), TT4fRpc.JStr(FFx.Db), pName, pMore]));
end;

procedure TDLTV280CallView28AnswersTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v280-callview');
  FFx.Put('lib\uLib.pas', LIB);
  FFx.Put('src\uCore.pas', CORE);
  FFx.Put('src\uForm.pas', FORM);
  FFx.Put('src\uForm.dfm', FORM_DFM);
  FFx.Put('src\uTests.pas', TESTS);
  FFx.Put('src\App.dpr', APP);
  Assert.AreEqual(0, TT4s1.Idx(FFx, FFx.P('lib'), FFx.P('library-Win64-D13.sqlite')), 'library index');
  Assert.AreEqual(0, FFx.Run(['index', '--project', FFx.P('src\App.dpr'), '--db', FFx.Db, '--library-db', FFx.P('library-Win64-D13.sqlite')]).Code, 'project index');
end;

procedure TDLTV280CallView28AnswersTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV280CallView28AnswersTest.TearDown;
begin
  FreeAndNil(FAnswer);
end;

procedure TDLTV280CallView28AnswersTest.Blank_IsTheRoutineAround;
begin
  var A:= AskAt('src\uCore.pas', '  Low(2);', '');
  Assert.AreEqual('found', A.GetValue<string>('state'));
  Assert.AreEqual('uCore.Middle', A.GetValue<string>('subject.name'));
  Assert.AreEqual('uForm.TMain.GoClick call 1;uTests.TCoreTest.MiddleWorks call 1;', RowsOf(A, 'callers'));
  Assert.AreEqual('uLib.LibBeep call 1;uCore.Low call 2;uCore.Alone call 1;', RowsOf(A, 'callees'));
  Assert.AreEqual(TT4s1.Line0(FFx.Text('src\uCore.pas'), '  Mine: Integer') - 1, A.GetValue<Integer>('callees.rows[1].line'), 'the body, not the declaration');
  Assert.IsFalse(A.GetValue<Boolean>('fileChanged'));
  Assert.IsFalse(A.GetValue<Boolean>('unsaved'));
end;

procedure TDLTV280CallView28AnswersTest.Call_IsTheCalledRoutine;
begin
  var A:= AskAt('src\uCore.pas', '  Low(2);', 'Low');
  Assert.AreEqual('uCore.Low', A.GetValue<string>('subject.name'));
  Assert.AreEqual('uCore.Middle call 2;uCore.TCircle.Draw call 1;', RowsOf(A, 'callers'));
  Assert.AreEqual(TT4s1.LineOf(FFx.Text('src\uCore.pas'), '  Low(2);'), A.GetValue<Integer>('callers.rows[0].line'), 'the first call');
end;

procedure TDLTV280CallView28AnswersTest.BetweenNames_IsTheRoutineAround;
begin
  Assert.AreEqual('uCore.Low', AskAt('src\uCore.pas', '  Mine := Factor;', ' :=').GetValue<string>('subject.name', '-'), 'blank');
  Assert.AreEqual('uCore.Low', AskAt('src\uCore.pas', '  Mine := Factor;', ':=').GetValue<string>('subject.name', '-'), 'operator');
  Assert.AreEqual('uCore.Paint', AskAt('src\uCore.pas', '  S.Draw;', '.').GetValue<string>('subject.name', '-'), 'dot');
end;

procedure TDLTV280CallView28AnswersTest.Local_IsTheRoutineAround;
begin
  Assert.AreEqual('uCore.Low', AskAt('src\uCore.pas', '  Total := Mine;', 'Mine').GetValue<string>('subject.name'), 'local variable');
  Assert.AreEqual('uCore.Low', AskAt('src\uCore.pas', '  Mine := Factor;', 'Factor').GetValue<string>('subject.name'), 'parameter');
end;

procedure TDLTV280CallView28AnswersTest.Interface_CallerSaysVia;
begin
  var A:= AskAt('src\uCore.pas', '  Low(1); // circle', '');
  Assert.AreEqual('uCore.TCircle.Draw', A.GetValue<string>('subject.name'));
  Assert.AreEqual('uCore.Paint call 1;', RowsOf(A, 'callers'));
  Assert.Contains(A.GetValue<string>('callers.rows[0].via'), 'IShape');
end;

procedure TDLTV280CallView28AnswersTest.FormEvent_IsACaller;
begin
  var A:= AskAt('src\uForm.pas', '  Middle;', '');
  Assert.AreEqual('uForm.TMain.GoClick', A.GetValue<string>('subject.name'));
  Assert.AreEqual('Main.btnGo.OnClick event 1;', RowsOf(A, 'callers'));
  Assert.AreEqual(4, A.GetValue<Integer>('callers.rows[0].line'));
  Assert.EndsWith('uForm.dfm', A.GetValue<string>('callers.rows[0].file'));
end;

procedure TDLTV280CallView28AnswersTest.Variable_ReadsAndWrites;
begin
  var A:= AskAt('src\uCore.pas', '  Total := Mine;', 'Total');
  Assert.AreEqual('uCore.Total', A.GetValue<string>('subject.name'));
  Assert.AreEqual('uCore.Low write 1;uCore.Middle read 1;', RowsOf(A, 'callers'));
  Assert.AreEqual('<no list>', RowsOf(A, 'callees'));
end;

procedure TDLTV280CallView28AnswersTest.Nobody_IsFoundWithNoCaller;
begin
  var A:= AskAt('src\uForm.pas', 'procedure TMain.Nobody;', '');
  Assert.AreEqual('found', A.GetValue<string>('state'));
  Assert.AreEqual(0, A.GetValue<Integer>('callers.total'));
  Assert.AreEqual(1, A.GetValue<Integer>('callers.unbound'), 'the call on a value of unknown type is counted');
end;

procedure TDLTV280CallView28AnswersTest.UnknownFile_IsNotIndexed;
begin
  FFx.Put('other\uOther.pas', 'unit uOther;'#10'interface'#10'procedure Lost;'#10'implementation'#10'procedure Lost;'#10'begin'#10'end;'#10'end.'#10);
  var State:= AskAt('other\uOther.pas', 'begin', '').GetValue<string>('state');
  Assert.IsTrue((State = 'not-indexed') or (State = 'no-index'), State);
end;

procedure TDLTV280CallView28AnswersTest.Outside_IsNone;
begin
  Assert.AreEqual('none', AskAt('src\uCore.pas', 'implementation', '').GetValue<string>('state'));
end;

procedure TDLTV280CallView28AnswersTest.Name_TwoSymbolsAreCandidates;
begin
  var A:= Ask(VIEW, Format('{"file":%s,"name":"Same"}', [TT4fRpc.JStr(FFx.P('src\uCore.pas'))]));
  Assert.AreEqual('ambiguous', A.GetValue<string>('state'));
  Assert.AreEqual(2, A.GetValue<Integer>('candidateTotal'));
  Assert.AreEqual('uCore.TLeft.Same', A.GetValue<string>('candidates[0].name'));
  Assert.AreEqual('uCore.TRight.Same', A.GetValue<string>('candidates[1].name'));
  Assert.IsNull(A.FindValue('callers'), 'no guess');
end;

procedure TDLTV280CallView28AnswersTest.Name_OneSymbolOrNone;
begin
  var ByName:= '{"file":' + TT4fRpc.JStr(FFx.P('src\uCore.pas')) + ',"name":"%s"}';
  Assert.AreEqual('uCore.Middle', Ask(VIEW, Format(ByName, ['middle'])).GetValue<string>('subject.name'), 'any case');
  Assert.AreEqual('none', Ask(VIEW, Format(ByName, ['NoSuchName'])).GetValue<string>('state'));
end;

procedure TDLTV280CallView28AnswersTest.Library_ProjectCallers;
begin
  var A:= AskAt('src\uCore.pas', '  LibBeep(Total);', 'LibBeep');
  Assert.AreEqual('uLib.LibBeep', A.GetValue<string>('subject.name'));
  Assert.EndsWith('uLib.pas', A.GetValue<string>('subject.file'));
  Assert.AreEqual('uCore.Middle call 1;', RowsOf(A, 'callers'));
end;

procedure TDLTV280CallView28AnswersTest.Level_BothWays;
begin
  Assert.AreEqual('uForm.TMain.GoClick call 1;uTests.TCoreTest.MiddleWorks call 1;', RowsOf(AskRow(LEVEL, 'uCore.Middle', ',"direction":"callers"'), ''));
  Assert.AreEqual('uCore.Low call 1;', RowsOf(AskRow(LEVEL, 'uCore.TCircle.Draw', ',"direction":"callees"'), ''));
end;

procedure TDLTV280CallView28AnswersTest.Level_GoneRow;
begin
  Assert.IsTrue(AskRow(LEVEL, 'uCore.WasHere', ',"direction":"callers"').GetValue<Boolean>('gone'));
end;

procedure TDLTV280CallView28AnswersTest.Uses_EveryPlace;
begin
  var A:= AskRow(USES_OF, 'uCore.Low', '');
  Assert.AreEqual(3, A.GetValue<Integer>('total'));
  Assert.AreEqual(TT4s1.LineOf(FFx.Text('src\uCore.pas'), '  Low(1);'), A.GetValue<Integer>('rows[0].line'));
end;

procedure TDLTV280CallView28AnswersTest.Reach_EventAndTest;
begin
  var A:= AskRow(REACH, 'uCore.Low', '');
  Assert.AreEqual('Main.btnGo.OnClick event 1;', RowsOf(A, 'events'));
  Assert.AreEqual('2', A.GetValue<string>('events.rows[0].via'), 'Low <- Middle <- GoClick');
  Assert.AreEqual('uTests.TCoreTest.MiddleWorks test 1;', RowsOf(A, 'tests'));
  Assert.IsTrue(A.GetValue<Boolean>('testsKnown'));
  Assert.IsTrue(A.GetValue<Boolean>('complete'));
  Assert.AreEqual(0, AskRow(REACH, 'uCore.TLeft.Same', '').GetValue<Integer>('tests.total'), 'control: nothing reaches it');
end;

procedure TDLTV280CallView28AnswersTest.Changed_FileIsSaid;
begin
  var Path:= FFx.P('src\uCore.pas');
  var Before:= TFile.GetLastWriteTimeUtc(Path);
  TFile.SetLastWriteTimeUtc(Path, Before + 1);
  try
    Assert.IsTrue(AskAt('src\uCore.pas', '  Low(2);', '').GetValue<Boolean>('fileChanged'));
    Assert.AreEqual(1, AskRow(REACH, 'uCore.Low', '').GetValue<Integer>('filesChanged'));
  finally
    TFile.SetLastWriteTimeUtc(Path, Before);
  end;
  Assert.AreEqual(0, AskRow(REACH, 'uCore.Low', '').GetValue<Integer>('filesChanged'), 'control');
end;

procedure TDLTV280CallView28AnswersTest.Unsaved_TextIsSaid;
begin
  var Path:= FFx.P('src\uCore.pas');
  for var Edited in [False, True] do
  begin
    FreeAndNil(FAnswer);
    FAnswer:= TT4fRpc.LspSession(TDLPaths.EngineExe, FFx.Work, FFx.Db, [TT4fLspReq.Note('textDocument/didOpen',
      Format('{"textDocument":{"uri":%s,"languageId":"pascal","version":1,"text":%s}}', [TT4fRpc.JStr(TT4fRpc.FileUri(Path)),
      TT4fRpc.JStr(FFx.Text('src\uCore.pas') + (if Edited then '// more' else ''))])), TT4fLspReq.Req(VIEW,
      Format('{"file":%s,"name":"Middle"}', [TT4fRpc.JStr(Path)]))], []);
    var A:= FAnswer.ResultOf(ID);
    if not Assigned(A) then
      A:= FAnswer.ResultOf(ID + 1);
    Assert.IsNotNull(A, 'not answered');
    Assert.AreEqual(Edited, A.GetValue<Boolean>('unsaved'));
  end;
end;

procedure TDLTV280CallView28AnswersTest.OlderIndex_IsSaid;
const
  SET_FINGERPRINT = 'UPDATE schema_meta SET value = ''%s'' WHERE key = ''indexer_fingerprint''';
begin
  Assert.IsFalse(AskAt('src\uCore.pas', '  Low(2);', '').GetValue<Boolean>('olderIndex'), 'control: this engine built it');
  var Current:= TT4fSqlite.Scalar(FFx.Db, 'SELECT value FROM schema_meta WHERE key = ''indexer_fingerprint''');
  TT4fSqlite.Exec(FFx.Db, Format(SET_FINGERPRINT, ['v=1.17.0-alpha;schema=23;pp=1']));
  try
    Assert.IsTrue(AskAt('src\uCore.pas', '  Low(2);', '').GetValue<Boolean>('olderIndex'));
  finally
    TT4fSqlite.Exec(FFx.Db, Format(SET_FINGERPRINT, [Current]));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280CallView28AnswersTest);

end.
