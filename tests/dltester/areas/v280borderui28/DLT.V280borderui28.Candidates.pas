unit DLT.V280borderui28.Candidates;

/// <summary>`query border-links --candidates`: which constants look like a protocol.</summary>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.V280border28.Fixture;

type
  /// <summary>The fixture of border-links, asked without its declarations.</summary>
  [TestFixture]
  [Category('v280borderui28')]
  TDLTV280BorderUi28CandidatesTest = class
  strict private
    FFx: TBorderFx;
    FAnswer: TJSONValue;
    FExit: Integer;
    function Ask(const pGroup: string): TJSONValue;
  public
    /// <summary>Builds the programs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes them.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frees the last answer.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The enum first, the constants of one prefix after it; an enum nobody passes over is not there.</summary>
    [Test] procedure Finds_EnumAndPrefix;
    /// <summary>The numbers and the example of the enum.</summary>
    [Test] procedure Evidence_OfTheEnum;
    /// <summary>The proposed manifest line works when it is pasted, and the manifest itself is not touched.</summary>
    [Test] procedure ManifestLine_Works;
    /// <summary>Two programs that talk with WM_COPYDATA: numbers with a common beginning, tested with `if` and through a dictionary. Constants with
    /// another beginning, and the test in the shared unit, are no sign.</summary>
    [Test] procedure Messages_IfAndDictionary;
    /// <summary>What is declared already is marked and has no line to copy.</summary>
    [Test] procedure Declared_IsMarked;
    /// <summary>One program alone has no protocol: exit 1.</summary>
    [Test] procedure OneProgram_None;
    /// <summary>A missing index is named and the answer is not complete.</summary>
    [Test] procedure Gap_IsSaid;
    /// <summary>--candidates looks for constants; together with --qname, --name or --only it is a wrong question.</summary>
    [Test] procedure Wrong_ExitsTwo;
  end;

implementation

uses
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.T4f.Common;

const
  { the second example: a viewer that is told by its caller what to show }
  MSG_SHARED = '''
    unit uMsg;
    interface
    const
      cdHello = 1;
      cdOpenFile = 2;
      cdGoto = 3;
      cdLost = 4;
      kindPlain = 1;
      kindRich = 2;
    procedure SendCopy(Target: THandle; Number: Cardinal; const Text: string);
    procedure Trace(Kind: Integer);
    implementation
    procedure SendCopy(Target: THandle; Number: Cardinal; const Text: string);
    begin
    end;
    procedure Trace(Kind: Integer);
    begin
      if Kind = kindRich then
        Exit;
    end;
    end.
    ''';
  MSG_CALLER = '''
    unit uCaller;
    interface
    procedure Show(Target: THandle);
    implementation
    uses uMsg;
    procedure Show(Target: THandle);
    begin
      SendCopy(Target, cdOpenFile, 'a.txt');
      SendCopy(Target, cdGoto, '12');
      SendCopy(Target, cdLost, '');
      Trace(kindRich);
    end;
    end.
    ''';
  MSG_VIEWER = '''
    unit uViewer;
    interface
    type
      TAction = procedure;
      TActions = class
        procedure Add(Number: Cardinal; Action: TAction);
      end;
    procedure Receive(Number: Cardinal);
    procedure Fill(Actions: TActions);
    implementation
    uses uMsg;
    procedure DoGoto;
    begin
    end;
    procedure TActions.Add(Number: Cardinal; Action: TAction);
    begin
    end;
    procedure Receive(Number: Cardinal);
    begin
      if Number = cdOpenFile then
        DoGoto;
    end;
    procedure Fill(Actions: TActions);
    begin
      Actions.Add(cdGoto, DoGoto);
    end;
    end.
    ''';
  VERB: array[0..2] of string = ('query', 'border-links', '--candidates');

procedure TDLTV280BorderUi28CandidatesTest.SetupFixture;
begin
  FFx:= TBorderFx.Create;
  var Manifest:= FFx.Text('manifest.json');
  FFx.Put('bare.json', Manifest.Replace('"protocols"', '"unread"'));
end;

procedure TDLTV280BorderUi28CandidatesTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLTV280BorderUi28CandidatesTest.TearDown;
begin
  FreeAndNil(FAnswer);
end;

function TDLTV280BorderUi28CandidatesTest.Ask(const pGroup: string): TJSONValue;
begin
  FreeAndNil(FAnswer);
  FFx.OutOnly:= True;
  var Answer:= FFx.Run([VERB[0], VERB[1], VERB[2], '--config', FFx.P('bare.json'), '--group', pGroup, '--json']);
  FFx.OutOnly:= False;
  FExit:= Answer.Code;
  FAnswer:= TJSONObject.ParseJSONValue(Answer.Out);
  Assert.IsNotNull(FAnswer, 'no JSON: ' + Answer.Out);
  Result:= FAnswer;
end;

procedure TDLTV280BorderUi28CandidatesTest.Finds_EnumAndPrefix;
begin
  var A:= Ask('app');
  Assert.AreEqual(0, FExit);
  Assert.AreEqual(2, TJSONArray(A.FindValue('candidates')).Count);
  Assert.AreEqual('uProto.TCommand', A.GetValue<string>('candidates[0].values'));
  Assert.AreEqual('uProto.MSG_*', A.GetValue<string>('candidates[1].values'));
  Assert.IsTrue(A.GetValue<Boolean>('complete'));
end;

procedure TDLTV280BorderUi28CandidatesTest.Evidence_OfTheEnum;
begin
  var Row:= TJSONArray(Ask('app').FindValue('candidates')).Items[0];
  Assert.AreEqual(15, Row.GetValue<Integer>('constants'));
  { all that are passed and handled; cmdSave is stored, cmdLost has no handler }
  Assert.AreEqual(9, Row.GetValue<Integer>('crossing'));
  Assert.AreEqual(1, Row.GetValue<Integer>('noHandler'));
  Assert.AreEqual('uProto.TChannel.Send', Row.GetValue<string>('through'));
  Assert.AreEqual(9, Row.GetValue<Integer>('throughCount'));
  Assert.AreEqual(10, Row.GetValue<Integer>('passedCount'));
  Assert.AreEqual('cmdLoad', Row.GetValue<string>('example.name'));
  Assert.AreEqual('uClient.Load', Row.GetValue<string>('example.sent[0].routine'));
  Assert.AreEqual('uServer.TServer.Handle', Row.GetValue<string>('example.handled[0].routine'));
end;

procedure TDLTV280BorderUi28CandidatesTest.ManifestLine_Works;
begin
  var Before:= FFx.Text('bare.json');
  var Line:= Ask('app').FindValue('candidates[0].manifest').ToJSON;
  var Text:= FFx.Run([VERB[0], VERB[1], VERB[2], '--config', FFx.P('bare.json'), '--group', 'app']).Out;
  Assert.Contains(Text, 'manifest line  ' + Line);
  Assert.Contains(Text, 'drag-lint does not write it');
  Assert.AreEqual(Before, FFx.Text('bare.json'), 'the manifest is not touched');
  FFx.Put('pasted.json', Before.Replace('"groups"', '"protocols": [' + Line + '], "groups"'));
  Assert.Contains(FFx.Run([VERB[0], VERB[1], '--config', FFx.P('pasted.json'), '--group', 'app', '--qname', 'TCommand']).Out, 'TCommand = uProto.TCommand');
end;

procedure TDLTV280BorderUi28CandidatesTest.Messages_IfAndDictionary;
begin
  var Fx:= TC4Fx.Create('v280-messages');
  try
    Fx.Put('shared\uMsg.pas', MSG_SHARED);
    Fx.Put('caller\uCaller.pas', MSG_CALLER);
    Fx.Put('viewer\uViewer.pas', MSG_VIEWER);
    Fx.Put('caller\Caller.dpr', 'program Caller;'#10'uses uMsg in ''..\shared\uMsg.pas'', uCaller in ''uCaller.pas'';'#10'begin'#10'  Show(0);'#10'end.'#10);
    Fx.Put('viewer\Viewer.dpr', 'program Viewer;'#10'uses uMsg in ''..\shared\uMsg.pas'', uViewer in ''uViewer.pas'';'#10'begin'#10'end.'#10);
    var Sections:= '';
    for var Name in ['Caller', 'Viewer'] do
    begin
      Assert.AreEqual(0, Fx.Run(['index', '--project', Fx.P(Name + '\' + Name + '.dpr'), '--db', Fx.P(Name + '.sqlite')]).Code, 'index of ' + Name);
      Sections:= Sections + (if Sections = '' then '' else ',') + Format('{"name":"%s","include":[%s],"db":%s}', [Name,
        TT4fRpc.JStr(Fx.P(Name + '\' + Name + '.dpr')), TT4fRpc.JStr(Fx.P(Name + '.sqlite'))]);
    end;
    Fx.Put('manifest.json', '{"settings":{"defaultPlatform":"Win64"},"indexes":{"sections":[' + Sections + '],"groups":{"pair":["Caller","Viewer"]}}}');
    Fx.OutOnly:= True;
    var Text:= Fx.Run([VERB[0], VERB[1], VERB[2], '--config', Fx.P('manifest.json'), '--group', 'pair']).Out;
    Assert.Contains(Text, 'Likely protocols in group pair: 1');
    Assert.Contains(Text, 'uMsg.cd*');
    Assert.Contains(Text, '2 of 4 constants are passed to a call in one program and tested in another');
    Assert.Contains(Text, 'manifest line  {"name":"cd","values":"uMsg.cd*"}');
    var Links:= Fx.Run([VERB[0], VERB[1], '--config', Fx.P('manifest.json'), '--group', 'pair', '--qname', 'uMsg.cd*']).Out;
    Assert.Contains(Links, 'registered: uViewer.DoGoto');
    Assert.Contains(Links, '1 sent, no handler in the group:');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV280BorderUi28CandidatesTest.Declared_IsMarked;
begin
  var Text:= FFx.Run([VERB[0], VERB[1], VERB[2], '--config', FFx.Config, '--group', 'app']).Out;
  Assert.Contains(Text, 'declared as commands');
  Assert.DoesNotContain(Text, 'manifest line');
end;

procedure TDLTV280BorderUi28CandidatesTest.OneProgram_None;
begin
  Assert.AreEqual(0, TJSONArray(Ask('client').FindValue('candidates')).Count);
  Assert.AreEqual(1, FExit);
end;

procedure TDLTV280BorderUi28CandidatesTest.Gap_IsSaid;
begin
  Assert.IsFalse(Ask('gap').GetValue<Boolean>('complete'));
  Assert.Contains(FAnswer.GetValue<string>('indexes[1].gap'), 'NOT INDEXED');
end;

procedure TDLTV280BorderUi28CandidatesTest.Wrong_ExitsTwo;
begin
  Assert.AreEqual(2, FFx.Run([VERB[0], VERB[1], VERB[2], '--config', FFx.Config, '--group', 'app', '--qname', 'commands']).Code);
  Assert.AreEqual(2, FFx.Run([VERB[0], VERB[1], VERB[2], '--config', FFx.Config]).Code, 'no --group');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280BorderUi28CandidatesTest);

end.