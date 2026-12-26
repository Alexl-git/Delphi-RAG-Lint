unit DLT.V290w41.CallerCounts;

/// <summary>`draglint/callerCounts` counts the callers of the very symbol: for every routine the number is the one that
/// `query find-callers --qname` prints. Also: overloads apart, callers through an interface, places that are bound to nothing
/// and form events beside the 0, one count for two stores.</summary>
/// <remarks>One scripted `lsp` session and one CLI run per routine on a scratch index. Category v290w41.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The note of one declaration line, as the server sends it.</summary>
  TLineNote = record
    /// <summary>Bound callers; -1 = the line is not in the reply.</summary>
    Count: Integer;
    /// <summary>Places that may call the routine.</summary>
    Possible: Integer;
    /// <summary>Events of the form.</summary>
    Events: Integer;
  end;

  /// <summary>The counts of one file against the CLI.</summary>
  [TestFixture]
  [Category('v290w41')]
  TDLV290W41CallerCountsTest = class
  strict private
    FFx: TC4Fx;
    FDb: string;
    { file name, declaration text -> note }
    function NoteOf(const pFile, pDeclaration: string; const pDbs: TArray<string>): TLineNote;
    { the total `query find-callers --qname` prints }
    function CliTotal(const pQName: string): Integer;
  public
    /// <summary>Writes and indexes the sources.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes them.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>POSITIVE CONTROL: the name Run has calls of two classes, so a count by name is wrong for both.</summary>
    [Test] procedure TheNameIsSharedByTwoClasses;
    /// <summary>The note equals the CLI's number for the qualified name, and the number the source shows.</summary>
    [Test]
    [TestCase('first Run', 'procedure Run; //1,uCalls.TFirst.Run,2')]
    [TestCase('second Run', 'procedure Run; //2,uCalls.TSecond.Run,1')]
    [TestCase('through the interface', 'procedure Go; //2,uCalls.TSecond.Go,1')]
    [TestCase('not called', 'procedure Unused;,uCalls.TFirst.Unused,0')]
    [TestCase('bound to nothing', 'function Half: Integer;,uCalls.TFirst.Half,0')]
    procedure NoteEqualsTheCli(const pDeclaration, pQName: string; pExpected: Integer);
    /// <summary>Overloads have one qualified name: each note has its own calls, together they are the CLI's number.</summary>
    [Test] procedure OverloadsAreCountedApart;
    /// <summary>A place that is bound to nothing is named beside the 0, and only there.</summary>
    [Test] procedure UnboundPlacesStandApart;
    /// <summary>A handler that only its form runs says so.</summary>
    [Test] procedure FormEventStandsApart;
    /// <summary>A routine two stores know is not counted twice.</summary>
    [Test] procedure TwoStoresCountOnce;
  end;

implementation

uses
  System.JSON,
  System.RegularExpressions,
  System.SysUtils,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  CALLS = '''
    unit uCalls;
    interface
    uses System.Generics.Collections;
    type
      IRunner = interface
        procedure Go; //1
      end;
      TFirst = class
        procedure Run; //1
        procedure Twin(p: Integer); overload; //1
        procedure Twin(const p: string); overload; //2
        function Half: Integer;
        procedure Unused;
      end;
      TSecond = class(TInterfacedObject, IRunner)
        procedure Run; //2
        procedure Go; //2
      end;
      TFirstList = class(TObjectList<TFirst>)
      end;
    procedure Driver;
    implementation
    procedure TFirst.Run;
    begin
    end;
    procedure TFirst.Twin(p: Integer);
    begin
    end;
    procedure TFirst.Twin(const p: string);
    begin
    end;
    function TFirst.Half: Integer;
    begin
      Result := 1;
    end;
    procedure TFirst.Unused;
    begin
    end;
    procedure TSecond.Run;
    begin
    end;
    procedure TSecond.Go;
    begin
    end;
    procedure Driver;
    var
      F: TFirst;
      S: TSecond;
      R: IRunner;
      L: TFirstList;
      N: Integer;
    begin
      F := TFirst.Create;
      S := TSecond.Create;
      L := TFirstList.Create;
      F.Run;
      F.Run;
      S.Run;
      F.Twin(1);
      F.Twin('a');
      F.Twin('b');
      R := S;
      R.Go;
      N := L.Items[0].Half;
    end;
    end.
    ''';
  FORM_PAS = '''
    unit uForm;
    interface
    uses Vcl.Forms, Vcl.StdCtrls;
    type
      TShopForm = class(TForm)
        OkButton: TButton;
        procedure OkButtonClick(Sender: TObject);
      end;
    implementation
    {$R *.dfm}
    procedure TShopForm.OkButtonClick(Sender: TObject);
    begin
    end;
    end.
    ''';
  FORM_DFM = '''
    object ShopForm: TShopForm
      Caption = 'Shop'
      object OkButton: TButton
        Caption = 'OK'
        OnClick = OkButtonClick
      end
    end
    ''';
  CALLS_FILE = 'src\uCalls.pas';
  FORM_FILE = 'src\uForm.pas';
  ID_COUNTS = 2;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';

procedure TDLV290W41CallerCountsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290w41');
  FFx.Put(CALLS_FILE, CALLS);
  FFx.Put(FORM_FILE, FORM_PAS);
  FFx.Put('src\uForm.dfm', FORM_DFM);
  FDb:= FFx.P('calls.sqlite');
  TS2.Index(FFx, FFx.P('src'), FDb);
end;

procedure TDLV290W41CallerCountsTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV290W41CallerCountsTest.NoteOf(const pFile, pDeclaration: string; const pDbs: TArray<string>): TLineNote;
begin
  Result.Count:= -1;
  Result.Possible:= 0;
  Result.Events:= 0;
  var Line: Integer:= -1;
  var Lines: TArray<string>:= FFx.Text(pFile).Replace(#13, '').Split([#10]);
  for var I: Integer:= High(Lines) downto 0 do
    if Lines[I].Trim = pDeclaration then Line:= I;
  Assert.IsTrue(Line >= 0, 'not in the source: ' + pDeclaration);
  var StdIn: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))
    + TT4fRpc.Frame(TT4fRpc.Msg(ID_COUNTS, 'draglint/callerCounts', '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(FFx.P(pFile))) + '}}'))
    + TT4fRpc.Frame(TT4fRpc.Msg(ID_COUNTS + 1, 'shutdown', '{}'));
  var Args: TArray<string>:= ['lsp'];
  for var Db: string in pDbs do Args:= Args + ['--db', TT4fDb.Guard(Db)];
  var Reply: TT4fRpcResult:= TT4fRpc.Script(TS2.Exe, Args, StdIn, FFx.Work, True);
  try
    var Answer: TJSONValue:= Reply.ResultOf(ID_COUNTS);
    Assert.IsTrue(Answer is TJSONObject, 'no answer');
    for var Item: TJSONValue in Answer.GetValue<TJSONArray>('counts') do
      if Item.GetValue<Integer>('line', -1) = Line then
      begin
        Result.Count:= Item.GetValue<Integer>('count', -1);
        Result.Possible:= Item.GetValue<Integer>('possible', 0);
        Result.Events:= Item.GetValue<Integer>('events', 0);
      end;
  finally
    Reply.Free;
  end;
end;

function TDLV290W41CallerCountsTest.CliTotal(const pQName: string): Integer;
begin
  var Text: string:= TS2.Txt(FFx, ['query', 'find-callers', '--qname', pQName, '--db', FDb]);
  var Total: TMatch:= TRegEx.Match(Text, '(?m)^(\d+) caller');
  Assert.IsTrue(Total.Success, 'no total in: ' + Text);
  Result:= Total.Groups[1].Value.ToInteger;
end;

procedure TDLV290W41CallerCountsTest.TheNameIsSharedByTwoClasses;
begin
  var Text: string:= TS2.Txt(FFx, ['query', 'find-callers', '--name', 'Run', '--db', FDb]);
  Assert.IsTrue(TS2.Cnt(Text, 'uCalls\.pas') >= 3, Text);
end;

procedure TDLV290W41CallerCountsTest.NoteEqualsTheCli(const pDeclaration, pQName: string; pExpected: Integer);
begin
  Assert.AreEqual(pExpected, CliTotal(pQName), 'the CLI');
  Assert.AreEqual(pExpected, NoteOf(CALLS_FILE, pDeclaration, [FDb]).Count, 'the note');
end;

procedure TDLV290W41CallerCountsTest.OverloadsAreCountedApart;
begin
  var OfInteger: Integer:= NoteOf(CALLS_FILE, 'procedure Twin(p: Integer); overload; //1', [FDb]).Count;
  var OfString: Integer:= NoteOf(CALLS_FILE, 'procedure Twin(const p: string); overload; //2', [FDb]).Count;
  Assert.AreEqual(1, OfInteger, 'Twin(Integer)');
  Assert.AreEqual(2, OfString, 'Twin(string)');
  Assert.AreEqual(CliTotal('uCalls.TFirst.Twin'), OfInteger + OfString, 'the CLI');
end;

procedure TDLV290W41CallerCountsTest.UnboundPlacesStandApart;
begin
  Assert.AreEqual(1, NoteOf(CALLS_FILE, 'function Half: Integer;', [FDb]).Possible, 'Half');
  Assert.AreEqual(0, NoteOf(CALLS_FILE, 'procedure Unused;', [FDb]).Possible, 'Unused');
  Assert.AreEqual(0, NoteOf(CALLS_FILE, 'procedure Run; //1', [FDb]).Possible, 'Run');
end;

procedure TDLV290W41CallerCountsTest.FormEventStandsApart;
begin
  var Note: TLineNote:= NoteOf(FORM_FILE, 'procedure OkButtonClick(Sender: TObject);', [FDb]);
  Assert.AreEqual(0, Note.Count, 'callers');
  Assert.AreEqual(1, Note.Events, 'events');
end;

procedure TDLV290W41CallerCountsTest.TwoStoresCountOnce;
begin
  var Second: string:= FFx.P('second.sqlite');
  TS2.Index(FFx, FFx.P('src'), Second);
  Assert.AreEqual(2, NoteOf(CALLS_FILE, 'procedure Run; //1', [FDb, Second]).Count);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290W41CallerCountsTest);

end.
