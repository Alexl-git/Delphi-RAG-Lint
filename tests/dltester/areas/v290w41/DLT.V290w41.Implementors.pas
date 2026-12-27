unit DLT.V290w41.Implementors;

/// <summary>`draglint/callerCounts` counts implementors as before it became fast, and stops when nobody waits for the answer.</summary>
/// <remarks>The expected numbers are those of the engine before the change (2.8.0) on the same sources. One scripted `lsp` session
/// per test on a scratch index. Category v290w41.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Implementor numbers, and the end of a request that is not wanted any more.</summary>
  [TestFixture]
  [Category('v290w41')]
  TDLV290W41ImplementorsTest = class
  strict private
    FFx: TC4Fx;
    FDb: string;
    { sends initialize, pFirst and pThen in one go and returns the answer of request 2 as text; pError: of its error }
    function Answer(const pFirst, pThen: string; pError: Boolean = False): string;
    { textDocument parameters of the source file }
    function DocParams: string;
    { 'declaration=count' of every line of the reply's implementors, in source order }
    function Numbers(const pReply: string): string;
  public
    /// <summary>Writes and indexes the sources.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes them.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Listed, derived, inherited, overridden, delegated, through an alias, through a name that two units declare, and
    /// a class that implements the interface of the same name in the other unit. Draw is 5 since 2.10: the override of the class
    /// behind the alias counts too.</summary>
    [Test] procedure NumbersAreThoseOfTheOldCount;
    /// <summary>The verb lists as many classes for the interface.</summary>
    [Test] procedure InterfaceEqualsTheVerb;
    /// <summary>The same question once more gets the same answer, and after a write to the index the new one.</summary>
    [Test] procedure AnswerFollowsTheIndex;
    /// <summary>A cancelled request ends with "request cancelled".</summary>
    [Test] procedure CancelEndsTheCount;
    /// <summary>A request for a file that is closed meanwhile does so too; the closing of another file does not end it.</summary>
    [Test] procedure ClosingTheFileEndsTheCount;
    /// <summary>The lens of VS Code names the places that may call the routine, in the words of the note in RAD Studio.</summary>
    [Test] procedure LensNamesPossiblePlaces;
  end;

implementation

uses
  System.JSON,
  System.RegularExpressions,
  System.SysUtils,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  SHAPES = '''
    unit uShapes;
    interface
    type
      IShape = interface
        procedure Draw;
        function Area: Integer;
      end;
      IRound = interface(IShape)
        function Radius: Integer;
      end;
      ILonely = interface
        procedure Nobody;
      end;
      TBase = class(TInterfacedObject, IShape)
        procedure Draw; virtual;
        function Area: Integer; virtual;
      end;
      TChild = class(TBase)
        function Area: Integer; override;
      end;
      TGrandChild = class(TChild)
        procedure Draw; override;
      end;
      TPlain = class(TBase)
      end;
      TRing = class(TInterfacedObject, IRound)
        procedure Draw;
        function Area: Integer;
        function Radius: Integer;
      end;
      TWrap = class(TInterfacedObject, IShape)
      private
        FInner: IShape;
      public
        property Inner: IShape read FInner implements IShape;
      end;
      TOtherName = TBase;
      TViaAlias = class(TOtherName)
        procedure Draw; override;
      end;
      TCaller = class
        function Half: Integer;
        procedure Work(pShape: IShape);
      end;
    implementation
    procedure TBase.Draw;
    begin
    end;
    function TBase.Area: Integer;
    begin
      Result := 1;
    end;
    function TChild.Area: Integer;
    begin
      Result := 2;
    end;
    procedure TGrandChild.Draw;
    begin
    end;
    procedure TRing.Draw;
    begin
    end;
    function TRing.Area: Integer;
    begin
      Result := 3;
    end;
    function TRing.Radius: Integer;
    begin
      Result := 4;
    end;
    procedure TViaAlias.Draw;
    begin
    end;
    function TCaller.Half: Integer;
    begin
      Result := 1;
    end;
    procedure TCaller.Work(pShape: IShape);
    begin
      if Unknown.Half > 0 then pShape.Draw;
    end;
    end.
    ''';
  OTHERS = '''
    unit uOthers;
    interface
    type
      IShape = interface
        procedure Draw;
      end;
      TBase = class(TInterfacedObject, IShape)
        procedure Draw;
      end;
    implementation
    procedure TBase.Draw;
    begin
    end;
    end.
    ''';
  USERS = '''
    unit uUsers;
    interface
    uses uShapes, uOthers;
    type
      TNear = class(TBase)
      end;
      TFar = class(uShapes.TBase)
        procedure Draw; override;
      end;
    implementation
    procedure TFar.Draw;
    begin
    end;
    end.
    ''';
  SHAPES_FILE = 'src\uShapes.pas';
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  COUNTS = 'draglint/callerCounts';
  CANCEL = '$/cancelRequest';
  CLOSE = 'textDocument/didClose';
  ID_FIRST = 2;
  CANCELLED = '-32800';

procedure TDLV290W41ImplementorsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290w41i');
  FFx.Put(SHAPES_FILE, SHAPES);
  FFx.Put('src\uOthers.pas', OTHERS);
  FFx.Put('src\uUsers.pas', USERS);
  FDb:= FFx.P('shapes.sqlite');
  TS2.Index(FFx, FFx.P('src'), FDb);
end;

procedure TDLV290W41ImplementorsTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV290W41ImplementorsTest.DocParams: string;
begin
  Result:= '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(FFx.P(SHAPES_FILE))) + '}}';
end;

function TDLV290W41ImplementorsTest.Answer(const pFirst, pThen: string; pError: Boolean): string;
begin
  var StdIn: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}'))
    + TT4fRpc.Frame(pFirst) + pThen + TT4fRpc.Frame(TT4fRpc.Msg(ID_FIRST + 1, 'shutdown', '{}'));
  var Reply: TT4fRpcResult:= TT4fRpc.Script(TS2.Exe, ['lsp', '--db', TT4fDb.Guard(FDb)], StdIn, FFx.Work, True);
  try
    Result:= '';
    if pError then
    begin
      if Reply.ErrorOf(ID_FIRST) <> nil then Result:= Reply.ErrorOf(ID_FIRST).ToJSON;
    end
    else if Reply.ResultOf(ID_FIRST) <> nil then Result:= Reply.ResultOf(ID_FIRST).ToJSON;
  finally
    Reply.Free;
  end;
end;

function TDLV290W41ImplementorsTest.Numbers(const pReply: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= FFx.Text(SHAPES_FILE).Replace(#13, '').Split([#10]);
  var Reply: TJSONValue:= TJSONObject.ParseJSONValue(pReply);
  try
    Assert.IsTrue(Reply is TJSONObject, 'no answer');
    for var Item: TJSONValue in Reply.GetValue<TJSONArray>('implementors') do
      Result:= Result + Format('%s=%d ', [TRegEx.Match(Lines[Item.GetValue<Integer>('line')], '\w+(?=;| =|: )').Value, Item.GetValue<Integer>('count')]);
  finally
    Reply.Free;
  end;
  Result:= Result.TrimRight;
end;

procedure TDLV290W41ImplementorsTest.NumbersAreThoseOfTheOldCount;
begin
  Assert.AreEqual('IShape=8 Draw=5 Area=3 IRound=1 Radius=1', Numbers(Answer(TT4fRpc.Msg(ID_FIRST, COUNTS, DocParams), '')));
end;

procedure TDLV290W41ImplementorsTest.InterfaceEqualsTheVerb;
begin
  var Text: string:= TS2.Txt(FFx, ['implementors', '--qname', 'uShapes.IShape', '--db', FDb]);
  var Listed: TMatch:= TRegEx.Match(Text, 'implementors \((\d+)\)');
  Assert.IsTrue(Listed.Success, Text);
  Assert.StartsWith('IShape=' + Listed.Groups[1].Value + ' ', Numbers(Answer(TT4fRpc.Msg(ID_FIRST, COUNTS, DocParams), '')));
end;

procedure TDLV290W41ImplementorsTest.AnswerFollowsTheIndex;
begin
  var Pipe: TT4fPipe:= TT4fPipe.Create(TS2.Exe, ['lsp', '--db', TT4fDb.Guard(FDb)], FFx.Work);
  try
    var Ask: TFunc<Integer, string>:=
      function(pId: Integer): string
      begin
        Result:= '';
        Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(pId, COUNTS, DocParams)));
        repeat
          var Frame: TJSONObject:= Pipe.ReadFrame(60000);
          if Frame = nil then Exit;
          try
            if Frame.GetValue<Integer>('id', 0) = pId then Exit(Frame.GetValue('result').ToJSON);
          finally
            Frame.Free;
          end;
        until False;
      end;
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')));
    var Before: string:= Ask(ID_FIRST);
    Assert.AreEqual(Before, Ask(ID_FIRST + 1), 'the second answer');
    FFx.Put('src\uMore.pas', 'unit uMore;'#13#10'interface'#13#10'uses uShapes;'#13#10'type'#13#10'  TMore = class(uShapes.TBase)'#13#10'  end;'#13#10
      + 'implementation'#13#10'end.'#13#10);
    TS2.Index(FFx, FFx.P('src'), FDb);
    Assert.StartsWith('IShape=9 ', Numbers(Ask(ID_FIRST + 2)), 'after the index run');
  finally
    Pipe.Free;
    System.SysUtils.DeleteFile(FFx.P('src\uMore.pas'));
    TS2.Index(FFx, FFx.P('src'), FDb);
  end;
end;

procedure TDLV290W41ImplementorsTest.CancelEndsTheCount;
begin
  Assert.Contains(Answer(TT4fRpc.Msg(ID_FIRST, COUNTS, DocParams), TT4fRpc.Frame(TT4fRpc.Msg(0, CANCEL, Format('{"id":%d}', [ID_FIRST]))), True), CANCELLED);
end;

procedure TDLV290W41ImplementorsTest.ClosingTheFileEndsTheCount;
begin
  Assert.Contains(Answer(TT4fRpc.Msg(ID_FIRST, COUNTS, DocParams), TT4fRpc.Frame(TT4fRpc.Msg(0, CLOSE, DocParams)), True), CANCELLED);
  var Other: string:= DocParams.Replace('uShapes', 'uOthers');
  Assert.AreEqual('', Answer(TT4fRpc.Msg(ID_FIRST, COUNTS, DocParams), TT4fRpc.Frame(TT4fRpc.Msg(0, CLOSE, Other)), True), 'another file');
end;

procedure TDLV290W41ImplementorsTest.LensNamesPossiblePlaces;
begin
  var Lenses: string:= Answer(TT4fRpc.Msg(ID_FIRST, 'textDocument/codeLens', DocParams), '');
  Assert.Contains(Lenses, '"0 callers, 1 possible"');
  Assert.Contains(Lenses, '"8 implementors"');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290W41ImplementorsTest);

end.
